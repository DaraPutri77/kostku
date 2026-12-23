import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'reverse_address_service.dart';

/// Preferred accuracy for faster acquisition and the precision label only.
const double preferredAccuracyMetres = 100;
const Duration maxAcceptedFixAge = Duration(seconds: 30);

bool isValidDeviceFix({
  required double latitude,
  required double longitude,
  required double accuracy,
  DateTime? measuredAt,
  DateTime? now,
}) {
  if (!latitude.isFinite ||
      latitude.abs() > 85.0511 ||
      !longitude.isFinite ||
      longitude.abs() > 180 ||
      !accuracy.isFinite ||
      accuracy <= 0) {
    return false;
  }
  return measuredAt == null ||
      (now ?? DateTime.now()).difference(measuredAt).abs() <= maxAcceptedFixAge;
}

/// Quality classification, never used as a maximum acceptance limit.
bool isReliableDeviceFix({
  required double latitude,
  required double longitude,
  required double accuracy,
  DateTime? measuredAt,
  DateTime? now,
}) =>
    isValidDeviceFix(
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      measuredAt: measuredAt,
      now: now,
    ) &&
    accuracy <= preferredAccuracyMetres;

enum DeviceLocationFailure {
  disabled,
  denied,
  deniedForever,
  timeout,
  unavailable,
  inaccurate,
  approximate,
}

class DeviceLocationException implements Exception {
  const DeviceLocationException(this.reason, {this.accuracy});
  final DeviceLocationFailure reason;
  final double? accuracy;

  String get message => switch (reason) {
    DeviceLocationFailure.disabled =>
      'Layanan lokasi mati. Aktifkan lokasi atau cari tempat secara manual.',
    DeviceLocationFailure.denied =>
      'Izin lokasi ditolak. Izinkan akses atau cari tempat secara manual.',
    DeviceLocationFailure.deniedForever =>
      'Izin lokasi diblokir. Ubah izin di pengaturan perangkat atau browser.',
    DeviceLocationFailure.timeout =>
      'Belum mendapatkan lokasi baru yang layak. Coba lagi atau cari tempat.',
    DeviceLocationFailure.unavailable => 'Lokasi perangkat tidak tersedia. Cari tempat atau pilih titik pada peta.',
    DeviceLocationFailure.approximate => 'Perangkat hanya menyediakan lokasi perkiraan. Aktifkan lokasi akurat jika tersedia.',
    DeviceLocationFailure.inaccurate => 'Lokasi perangkat belum dapat diperoleh. Coba lagi atau pilih titik pada peta.',
  };
}

class DeviceLocation {
  const DeviceLocation({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    this.address,
    this.area,
    this.approximatePermission = false,
  });
  final double latitude;
  final double longitude;
  final double accuracy;
  final String? address;
  final String? area;
  final bool approximatePermission;
}

abstract interface class LocationReader {
  Future<DeviceLocation> locate();
}

/// Foreground and user-initiated only: no fabricated coordinates, no IP lookup.
class DeviceLocationService implements LocationReader {
  @override
  Future<DeviceLocation> locate() async {
    try {
      var approximatePermission = false;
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
        if (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS) {
          approximatePermission =
              await Geolocator.getLocationAccuracy() ==
              LocationAccuracyStatus.reduced;
        }
      }

      // The browser requests permission on the real position request.
      // Request high accuracy, but never assume the OS/browser can provide it.
      final position = await _bestAvailablePosition();

      String? address;
      String? area;
      if (!kIsWeb && ReverseAddressService.shared.available) {
        try {
          final resolved = await ReverseAddressService.shared.reverse(
            position.latitude,
            position.longitude,
          );
          address = resolved?.address;
          area = resolved?.area;
        } catch (_) {
          // Keep valid coordinates when the address is unavailable.
        }
      }
      return DeviceLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        address: address,
        area: area,
        approximatePermission: approximatePermission,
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

  Future<Position> _bestAvailablePosition() async {
    final completion = Completer<Position>();
    Position? best;
    StreamSubscription<Position>? subscription;
    Timer? improvementWindow;

    void finish() {
      if (completion.isCompleted) return;
      final position = best;
      if (position != null &&
          isValidDeviceFix(
            latitude: position.latitude,
            longitude: position.longitude,
            accuracy: position.accuracy,
            measuredAt: position.timestamp,
          )) {
        completion.complete(position);
      } else {
        completion.completeError(
          const DeviceLocationException(DeviceLocationFailure.timeout),
        );
      }
    }

    final deadline = Timer(const Duration(seconds: 25), finish);
    try {
      subscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 0,
            ),
          ).listen(
            (position) {
              if (completion.isCompleted ||
                  !isValidDeviceFix(
                    latitude: position.latitude,
                    longitude: position.longitude,
                    accuracy: position.accuracy,
                    measuredAt: position.timestamp,
                  )) {
                return;
              }
              if (best == null || position.accuracy <= best!.accuracy) {
                best = position;
              }
              // A precise estimate can be returned immediately. For every other
              // valid estimate, allow a short improvement window, then return the
              // best real fix available. No maximum accuracy rejection.
              if (position.accuracy <= preferredAccuracyMetres) {
                finish();
              } else {
                improvementWindow ??= Timer(const Duration(seconds: 5), finish);
              }
            },
            onError: (Object error, StackTrace stack) {
              if (!completion.isCompleted) {
                if (best != null) {
                  finish();
                } else {
                  completion.completeError(error, stack);
                }
              }
            },
            onDone: finish,
            cancelOnError: true,
          );
      return await completion.future;
    } finally {
      deadline.cancel();
      improvementWindow?.cancel();
      await subscription?.cancel();
    }
  }
}
