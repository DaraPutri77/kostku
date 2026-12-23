import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:http/http.dart' as http;

import 'place_search_service.dart';

class ResolvedAddress {
  const ResolvedAddress(this.address, {this.area, required this.source});
  final String address;
  final String? area;
  final String source;
}

abstract interface class ReverseAddressReader {
  bool get available;
  bool get requiresOnlineConsent;
  Future<ResolvedAddress?> reverse(double latitude, double longitude);
}

class ReverseAddressService implements ReverseAddressReader {
  ReverseAddressService({
    String apiKey = const String.fromEnvironment('KOSTKU_GEOAPIFY_KEY'),
    this._client,
    bool? useOnline,
    String photonUrl = const String.fromEnvironment(
      'KOSTKU_REVERSE_GEOCODER_URL',
      defaultValue: kDebugMode ? 'https://photon.komoot.io/reverse' : '',
    ),
  }) : _apiKey = apiKey.trim(),
       _photon = Uri.tryParse(photonUrl),
       _useOnline = useOnline ?? kIsWeb;

  static final shared = ReverseAddressService();
  final String _apiKey;
  final http.Client? _client;
  final bool _useOnline;
  final Uri? _photon;
  bool get _hasPhoton =>
      _photon?.scheme == 'https' && _photon?.host.isNotEmpty == true;

  @override
  bool get available => _useOnline
      ? (_apiKey.isNotEmpty || _hasPhoton)
      : defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get requiresOnlineConsent => _useOnline;

  static ResolvedAddress? fromPlacemark(geo.Placemark p) {
    final parts = <String>{
      for (final part in [
        p.street,
        p.subLocality,
        p.locality,
        p.subAdministrativeArea,
        p.administrativeArea,
        p.postalCode,
        p.country,
      ])
        if (part != null && part.trim().isNotEmpty) part.trim(),
    };
    if (parts.isEmpty) {
      return null;
    }
    final area = [p.subAdministrativeArea, p.locality, p.subLocality]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .firstOrNull;
    return ResolvedAddress(
      parts.join(', '),
      area: area,
      source: 'Geocoder perangkat',
    );
  }

  @override
  Future<ResolvedAddress?> reverse(double latitude, double longitude) async {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180 ||
        !available) {
      return null;
    }
    if (!_useOnline) {
      final places = await geo.Geocoding()
          .placemarkFromCoordinates(latitude, longitude)
          .timeout(const Duration(seconds: 10));
      return places.isEmpty ? null : fromPlacemark(places.first);
    }
    if (_apiKey.isEmpty) {
      return _reversePhoton(latitude, longitude);
    }
    final uri = Uri.https('api.geoapify.com', '/v1/geocode/reverse', {
      'lat': latitude.toString(),
      'lon': longitude.toString(),
      'format': 'json',
      'lang': 'id',
      'limit': '1',
      'apiKey': _apiKey,
    });
    final response = await (_client?.get(uri) ?? http.get(uri)).timeout(
      const Duration(seconds: 12),
    );
    if ((response.statusCode == 401 || response.statusCode == 403) &&
        _hasPhoton) {
      return _reversePhoton(latitude, longitude);
    }
    if (response.statusCode != 200) {
      throw StateError(
        'Layanan alamat tidak tersedia (${response.statusCode}).',
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    final results = decoded['results'];
    if (results is! List || results.isEmpty || results.first is! Map) {
      return null;
    }
    final row = results.first as Map;
    final address = row['formatted'];
    if (address is! String || address.trim().isEmpty) {
      return null;
    }
    final area = [row['county'], row['city'], row['district']]
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .firstOrNull;
    return ResolvedAddress(
      address.trim(),
      area: area,
      source: 'Geoapify / OpenStreetMap',
    );
  }

  Future<ResolvedAddress?> _reversePhoton(
    double latitude,
    double longitude,
  ) async {
    final endpoint = _photon;
    if (!_hasPhoton || endpoint == null) {
      return null;
    }
    final uri = endpoint.replace(
      queryParameters: {
        ...endpoint.queryParameters,
        'lat': latitude.toString(),
        'lon': longitude.toString(),
        'limit': '1',
        'radius': '1',
      },
    );
    final response = await (_client?.get(uri) ?? http.get(uri)).timeout(
      const Duration(seconds: 12),
    );
    if (response.statusCode != 200) {
      throw StateError(
        'Layanan alamat tidak tersedia (${response.statusCode}).',
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map || decoded['features'] is! List) {
      return null;
    }
    for (final row in decoded['features'] as List) {
      if (row is! Map<String, dynamic>) {
        continue;
      }
      final place = PlaceSelection.fromPhotonFeature(row);
      if (place == null) {
        continue;
      }
      final props = row['properties'] as Map;
      final area = [props['county'], props['city'], props['district']]
          .whereType<String>()
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .firstOrNull;
      // Return an address only. Never overwrite the original GPS coordinates.
      return ResolvedAddress(
        place.label,
        area: area,
        source: [
          'Photon / OpenStreetMap',
          ?place.administrativeReference,
        ].join('; '),
      );
    }
    return null;
  }
}
