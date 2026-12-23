import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:http/http.dart' as http;

bool validPlaceCoordinate(double lat, double lng) =>
    lat.isFinite && lat.abs() <= 85.0511 && lng.isFinite && lng.abs() <= 180;

class PlaceBounds {
  const PlaceBounds(this.south, this.north, this.west, this.east);
  final double south, north, west, east;

  bool get isValid =>
      validPlaceCoordinate(south, west) &&
      validPlaceCoordinate(north, east) &&
      south < north &&
      west < east;

  bool contains(double lat, double lng) =>
      isValid && lat >= south && lat <= north && lng >= west && lng <= east;
}

// A small, explicit local reference for a known coverage gap in Photon.
// Source: https://gedangan-mojowarno.jombangkab.go.id/kontak
// Only enrich when the provider independently returns the matching locality,
// regency, province, country and postcode. Never manufacture a map point.
const _gedanganReference = 'Pemkab Jombang: Desa Gedangan, Mojowarno (61475)';

String _regionName(String value) {
  final lower = value.trim().toLowerCase();
  return switch (lower) {
    'east java' => 'Jawa Timur',
    'central java' => 'Jawa Tengah',
    'west java' => 'Jawa Barat',
    'special region of yogyakarta' => 'DI Yogyakarta',
    _ => value.trim(),
  };
}

String _adminKey(String value) => value
    .toLowerCase()
    .trim()
    .replaceFirst(
      RegExp(
        r'^(desa|kelurahan|kecamatan|kabupaten|kota|provinsi|kab\.|kec\.)\s+',
      ),
      '',
    )
    .replaceFirst(RegExp(r'\s+regency$'), '');

/// A place chosen by the user, never labelled as the device's GPS.
class PlaceSelection {
  const PlaceSelection({
    required this.name,
    required this.label,
    required this.latitude,
    required this.longitude,
    this.bounds,
    this.manualPoint = false,
    this.isArea = true,
    this.matchNote,
    this.administrativeNames = const [],
    this.administrativeReference,
  });

  final String name, label;
  final double latitude, longitude;
  final PlaceBounds? bounds;
  final bool manualPoint, isArea;
  final String? matchNote;

  /// Structured address fields only; street and POI names are not geography.
  final List<String> administrativeNames;
  final String? administrativeReference;

  bool get isValid => validPlaceCoordinate(latitude, longitude);
  String get filterName => manualPoint || !isArea
      ? ''
      : name
            .replaceFirst(
              RegExp(
                r'^(Kecamatan|Kabupaten|Kota|Desa|Kelurahan)\s+',
                caseSensitive: false,
              ),
              '',
            )
            .trim();

  PlaceSelection withMatchNote(String note) => PlaceSelection(
    name: name,
    label: label,
    latitude: latitude,
    longitude: longitude,
    bounds: bounds,
    manualPoint: manualPoint,
    isArea: isArea,
    matchNote: note,
    administrativeNames: administrativeNames,
    administrativeReference: administrativeReference,
  );

  static PlaceSelection? fromPhotonFeature(Map<String, dynamic> feature) {
    final geometry = feature['geometry'];
    final properties = feature['properties'];
    if (geometry is! Map || properties is! Map || geometry['type'] != 'Point') {
      return null;
    }
    final coordinates = geometry['coordinates'];
    if (coordinates is! List || coordinates.length < 2) {
      return null;
    }
    final lng = double.tryParse('${coordinates[0]}');
    final lat = double.tryParse('${coordinates[1]}');
    if (lat == null || lng == null || !validPlaceCoordinate(lat, lng)) {
      return null;
    }
    String part(String key) {
      final value = properties[key];
      return value is String ? value.trim() : '';
    }

    final street = [
      part('street'),
      part('housenumber'),
    ].where((value) => value.isNotEmpty).join(' ');
    final isArea =
        const {
          'locality',
          'district',
          'city',
          'county',
          'state',
          'country',
        }.contains(part('type')) ||
        const {
          'village',
          'hamlet',
          'city',
          'town',
          'suburb',
          'neighbourhood',
          'municipality',
          'district',
          'county',
          'state',
          'administrative',
        }.contains(part('osm_value'));
    final province = _regionName(part('state'));
    final parentNames = [part('city'), part('county')].map(_adminKey);
    final originalDistrict = _adminKey(part('district'));
    final canEnrich =
        isArea &&
        _adminKey(part('name')) == 'gedangan' &&
        parentNames.contains('jombang') &&
        province.toLowerCase() == 'jawa timur' &&
        (part('country').toLowerCase() == 'indonesia' ||
            part('countrycode').toUpperCase() == 'ID') &&
        part('postcode') == '61475' &&
        const {'', 'gedangan', 'jombang'}.contains(originalDistrict);
    final district = canEnrich ? 'Mojowarno' : part('district');
    final adminNames = [
      part('locality'),
      district,
      part('city'),
      part('county'),
      province,
      part('postcode'),
      part('country'),
    ].where((value) => value.isNotEmpty).toList(growable: false);
    final parts = <String>[];
    for (final value in [part('name'), street, ...adminNames]) {
      if (value.isNotEmpty &&
          !parts.any((item) => item.toLowerCase() == value.toLowerCase())) {
        parts.add(value);
      }
    }
    if (parts.isEmpty) {
      return null;
    }
    PlaceBounds? bounds;
    final extent = properties['extent'];
    if (extent is List && extent.length == 4) {
      final values = extent.map((value) => double.tryParse('$value')).toList();
      if (values.every((value) => value != null)) {
        final candidate = PlaceBounds(
          values[3]!,
          values[1]!,
          values[0]!,
          values[2]!,
        );
        if (candidate.contains(lat, lng)) {
          bounds = candidate;
        }
      }
    }
    return PlaceSelection(
      name: parts.first,
      label: parts.join(', '),
      latitude: lat,
      longitude: lng,
      bounds: bounds,
      isArea: isArea,
      administrativeNames: adminNames,
      administrativeReference: canEnrich ? _gedanganReference : null,
    );
  }

  static PlaceSelection? fromJson(Map<String, dynamic> json) {
    final lat = double.tryParse('${json['lat']}');
    final lng = double.tryParse('${json['lon']}');
    final displayName = json['display_name'];
    final label = displayName is String ? displayName.trim() : '';
    if (lat == null ||
        lng == null ||
        !validPlaceCoordinate(lat, lng) ||
        label.isEmpty) {
      return null;
    }
    final nameValue = json['name'];
    final rawName = nameValue is String ? nameValue.trim() : null;
    final name = rawName == null || rawName.isEmpty
        ? label.split(',').first.trim()
        : rawName;
    final rawBounds = json['boundingbox'];
    PlaceBounds? bounds;
    if (rawBounds is List && rawBounds.length == 4) {
      final values = rawBounds
          .map((value) => double.tryParse('$value'))
          .toList();
      if (values.every((value) => value != null)) {
        final candidate = PlaceBounds(
          values[0]!,
          values[1]!,
          values[2]!,
          values[3]!,
        );
        if (candidate.contains(lat, lng)) {
          bounds = candidate;
        }
      }
    }
    final isArea =
        json['category'] == 'boundary' ||
        const {
          'city',
          'town',
          'village',
          'municipality',
          'county',
          'state',
          'suburb',
          'city_district',
          'district',
          'borough',
          'neighbourhood',
        }.contains(json['addresstype']);
    final address = json['address'];
    final adminNames = address is Map
        ? [
            for (final key in const [
              'hamlet',
              'village',
              'suburb',
              'city_district',
              'district',
              'municipality',
              'town',
              'city',
              'county',
              'state',
              'postcode',
              'country',
            ])
              if (address[key] is String) _regionName(address[key] as String),
          ]
        : <String>[];
    return PlaceSelection(
      name: name,
      label: label,
      latitude: lat,
      longitude: lng,
      bounds: bounds,
      isArea: isArea,
      administrativeNames: adminNames,
    );
  }
}

abstract interface class PlaceSearchReader {
  Future<List<PlaceSelection>> search(String query);
}

class PlaceSearchException implements Exception {
  const PlaceSearchException(this.message);
  final String message;
}

/// Explicit, low-volume search; no autocomplete or automatic GPS transmission.
/// The public Photon demo is for development only. Configure your own HTTPS
/// Photon instance or compatible service for a production build.
class PlaceSearchService implements PlaceSearchReader {
  PlaceSearchService({http.Client? client, Uri? endpoint})
    : _client = client ?? http.Client(),
      _endpoint =
          endpoint ??
          Uri.parse(
            const String.fromEnvironment(
              'KOSTKU_GEOCODER_URL',
              defaultValue: kDebugMode ? 'https://photon.komoot.io/api' : '',
            ),
          );

  static final shared = PlaceSearchService();
  final http.Client _client;
  final Uri _endpoint;
  final _cache = <String, List<PlaceSelection>>{};
  DateTime? _lastRequest;
  bool _requestActive = false;

  static Set<String> _words(String text) => text
      .toLowerCase()
      .replaceAll('east java', 'jawa timur')
      .replaceAll('central java', 'jawa tengah')
      .replaceAll('west java', 'jawa barat')
      .split(RegExp(r'[^a-z0-9]+'))
      .where(
        (word) =>
            word.isNotEmpty &&
            !const {
              'desa',
              'kelurahan',
              'kecamatan',
              'kabupaten',
              'kota',
              'provinsi',
            }.contains(word),
      )
      .toSet();

  bool get _legacy => _endpoint.path.endsWith('/search');

  Future<List<PlaceSelection>> _request(String input) async {
    final last = _lastRequest;
    if (last != null) {
      final delay =
          const Duration(milliseconds: 1100) - DateTime.now().difference(last);
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
    }
    _lastRequest = DateTime.now();
    final uri = _endpoint.replace(
      queryParameters: {
        ..._endpoint.queryParameters,
        'q': input,
        'limit': '8',
        if (_legacy) ...{
          'format': 'jsonv2',
          'addressdetails': '1',
          'accept-language': 'id,en',
        } else ...{
          // Bias, not a boundary or fallback coordinate.
          'lat': '-7.545', 'lon': '112.233',
        },
      },
    );
    final response = await _client
        .get(
          uri,
          headers: {
            'Accept': 'application/json',
            if (!kIsWeb) 'User-Agent': 'KostKu/0.1 (student development)',
          },
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw PlaceSearchException(
        'Layanan pencarian tempat tidak tersedia (${response.statusCode}). Pilih titik pada peta.',
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is List) {
      return [
        for (final row in decoded)
          if (row is Map<String, dynamic>) ?PlaceSelection.fromJson(row),
      ];
    }
    if (decoded is Map && decoded['features'] is List) {
      return [
        for (final row in decoded['features'] as List)
          if (row is Map<String, dynamic>)
            ?PlaceSelection.fromPhotonFeature(row),
      ];
    }
    throw const PlaceSearchException('Respons pencarian tempat tidak valid.');
  }

  @override
  Future<List<PlaceSelection>> search(String query) async {
    final input = query.trim().replaceAll(RegExp(r'\s+'), ' ');
    final wanted = _words(input);
    if (input.length < 3 || input.length > 150 || wanted.isEmpty) {
      throw const PlaceSearchException('Masukkan nama tempat 3–150 karakter.');
    }
    final cacheKey = input.toLowerCase();
    final cached = _cache[cacheKey];
    if (cached != null) {
      return cached;
    }
    if (_endpoint.scheme != 'https' || _endpoint.host.isEmpty) {
      throw const PlaceSearchException(
        'Penyedia pencarian belum dikonfigurasi. Pilih titik pada peta.',
      );
    }
    if (_requestActive) {
      throw const PlaceSearchException('Pencarian sedang berlangsung.');
    }
    _requestActive = true;
    try {
      final found = <PlaceSelection>[];
      final knownGedangan =
          wanted.first == 'gedangan' &&
          wanted.containsAll(const {'gedangan', 'mojowarno', 'jombang'});
      bool exact(PlaceSelection place) {
        final name = _words(place.name);
        final admin = _words(place.administrativeNames.join(' '));
        // Require the target name to match AND all remaining qualifiers to
        // come from geographic fields, not a school name or street label.
        if (!name.contains(wanted.first)) {
          return false;
        }
        if (knownGedangan) {
          // Do not accept a road / school / unrelated locality as this village.
          return place.isArea &&
              name.length == 1 &&
              name.contains('gedangan') &&
              admin.containsAll(wanted.difference(name)) &&
              (!admin.any((word) => RegExp(r'^\d{5}$').hasMatch(word)) ||
                  admin.contains('61475'));
        }
        return admin.containsAll(wanted.difference(name));
      }

      // Retrieval may broaden, but acceptance always uses the original query.
      final attempts = <String>[
        input,
        if (knownGedangan) 'Gedangan 61475',
        if (!knownGedangan && wanted.length >= 3)
          '${wanted.first}, ${wanted.last}',
        if (knownGedangan) 'Gedangan Jombang',
        if (!knownGedangan && wanted.length >= 2) wanted.first,
      ];
      for (final attempt in attempts.toSet()) {
        found.addAll(await _request(attempt));
        if (found.any(exact)) {
          break;
        }
      }
      final seen = <String>{};
      final exactMatches = found
          .where(exact)
          .where(
            (place) =>
                seen.add('${place.latitude},${place.longitude},${place.label}'),
          )
          .toList();
      int score(PlaceSelection place) {
        final name = _words(place.name);
        final admin = _words(place.administrativeNames.join(' '));
        return (name.length == 1 && name.contains(wanted.first) ? 10 : 0) +
            (place.isArea ? 2 : 0) +
            (wanted.length == 1 && admin.contains('jombang') ? 4 : 0);
      }

      exactMatches.sort((a, b) => score(b).compareTo(score(a)));
      // Do not offer an unverified district as if it met the query. Users
      // can search a shorter area explicitly or use the manual map picker.
      final results = List<PlaceSelection>.unmodifiable(exactMatches.take(8));
      if (_cache.length >= 80) {
        _cache.remove(_cache.keys.first);
      }
      if (results.isNotEmpty) {
        _cache[cacheKey] = results;
      }
      return results;
    } on PlaceSearchException {
      rethrow;
    } catch (_) {
      throw const PlaceSearchException(
        'Pencarian tempat gagal. Periksa internet atau pilih titik pada peta.',
      );
    } finally {
      _requestActive = false;
    }
  }
}
