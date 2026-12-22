import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';

enum DeviceLocationFailure {
  disabled,
  denied,
  deniedForever,
  timeout,
  unavailable,
}

class DeviceLocationException implements Exception {
  const DeviceLocationException(this.reason);
  final DeviceLocationFailure reason;

  String get message => switch (reason) {
    DeviceLocationFailure.disabled => 'Layanan lokasi tidak aktif. Aktifkan lokasi atau isi area secara manual.',
    DeviceLocationFailure.denied =>
      'Izin lokasi ditolak. Izinkan akses atau isi area secara manual.',
    DeviceLocationFailure.deniedForever =>
      'Izin lokasi diblokir. Ubah izin di pengaturan perangkat atau browser.',
    DeviceLocationFailure.timeout =>
      'Lokasi belum ditemukan. Coba lagi atau isi area secara manual.',
    DeviceLocationFailure.unavailable =>
      'Lokasi tidak tersedia. Isi area secara manual.',
  };
}

class DeviceLocation {
  const DeviceLocation({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    this.address,
    this.area,
  });

  final double latitude;
  final double longitude;
  final double accuracy;
  final String? address;
  final String? area;
}

abstract interface class LocationReader {
  Future<DeviceLocation> locate();
}

/// Foreground, user-initiated location only. Coordinates are not uploaded.
class DeviceLocationService implements LocationReader {
  @override
  Future<DeviceLocation> locate() async {
    try {
      if (!kIsWeb) {
        if (!await Geolocator.isLocationServiceEnabled()) {
          throw const DeviceLocationException(DeviceLocationFailure.disabled);
        }
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.deniedForever) {
          throw const DeviceLocationException(
            DeviceLocationFailure.deniedForever,
          );
        }
        if (permission == LocationPermission.denied) {
          throw const DeviceLocationException(DeviceLocationFailure.denied);
        }
      }
      // On web, the actual position request triggers the browser permission UI.
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      ).timeout(const Duration(seconds: 25));

      String? address;
      String? area;
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS)) {
        try {
          final places = await geo.Geocoding()
              .placemarkFromCoordinates(position.latitude, position.longitude)
              .timeout(const Duration(seconds: 10));
          if (places.isNotEmpty) {
            final p = places.first;
            final parts = <String>{
              for (final part in [
                p.street,
                p.subLocality,
                p.locality,
                p.subAdministrativeArea,
                p.administrativeArea,
              ])
                if (part != null && part.trim().isNotEmpty) part.trim(),
            };
            address = parts.isEmpty ? null : parts.join(', ');
            area = [p.subAdministrativeArea, p.locality, p.subLocality]
                .whereType<String>()
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .map(
                  (s) => s.replaceFirst(
                    RegExp(r'^(Kabupaten|Kota)\s+', caseSensitive: false),
                    '',
                  ),
                )
                .firstOrNull;
          }
        } catch (_) {
          // Coordinates remain usable if the platform geocoder fails.
        }
      }
      return DeviceLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        address: address,
        area: area,
      );
    } on DeviceLocationException {
      rethrow;
    } on PermissionDeniedException {
      throw const DeviceLocationException(DeviceLocationFailure.denied);
    } on LocationServiceDisabledException {
      throw const DeviceLocationException(DeviceLocationFailure.disabled);
    } on TimeoutException {
      throw const DeviceLocationException(DeviceLocationFailure.timeout);
    } catch (_) {
      throw const DeviceLocationException(DeviceLocationFailure.unavailable);
    }
  }
}
