import 'dart:typed_data';

class PropertyDraft {
  PropertyDraft({
    this.id,
    this.cloudRevision = 0,
    this.syncConflict = false,
    this.latitude,
    this.longitude,
    this.accuracy,
    this.listedLocally = false,
    this.isSynced = false,
    required this.name,
    required this.area,
    required this.address,
    required this.type,
    required this.monthlyPrice,
    required this.totalRooms,
    required this.availableRooms,
    required this.facilities,
    required this.rules,
    required List<Uint8List> photos,
  }) : photos = List.unmodifiable(photos);

  final int? id;
  final int cloudRevision;
  final bool syncConflict;
  final double? latitude;
  final double? longitude;
  final double? accuracy;
  final bool listedLocally;
  final bool isSynced;
  final String name;
  final String area;
  final String address;
  final String type;
  final int monthlyPrice;
  final int totalRooms;
  final int availableRooms;
  final List<String> facilities;
  final String rules;
  final List<Uint8List> photos;

  static const maxPhotos = 8;
  static const maxPhotoBytes = 2 * 1024 * 1024;
  static const types = ['Putra', 'Putri', 'Campur'];
  static const facilityOptions = [
    'Wi-Fi',
    'AC',
    'Kamar mandi dalam',
    'Parkir',
    'Dapur bersama',
    'Lemari',
    'Meja belajar',
  ];

  static String? validate({
    required String name,
    required String area,
    required String address,
    required String type,
    required int? monthlyPrice,
    required int? totalRooms,
    required int? availableRooms,
    required List<Uint8List> photos,
    bool listedLocally = false,
    double? latitude,
    double? longitude,
    double? accuracy,
  }) {
    if (name.trim().isEmpty || area.trim().isEmpty || address.trim().isEmpty) {
      return 'Nama kost, area, dan alamat wajib diisi.';
    }
    if (!types.contains(type)) return 'Pilih tipe kost yang valid.';
    if (monthlyPrice == null ||
        monthlyPrice <= 0 ||
        monthlyPrice > 1000000000) {
      return 'Harga bulanan harus antara Rp1 dan Rp1.000.000.000.';
    }
    if (totalRooms == null || totalRooms < 1 || totalRooms > 10000) {
      return 'Total kamar harus antara 1 dan 10.000.';
    }
    if (availableRooms == null ||
        availableRooms < 0 ||
        availableRooms > totalRooms) {
      return 'Kamar tersedia harus antara 0 dan total kamar.';
    }
    if (photos.length > maxPhotos ||
        photos.any(
          (bytes) => bytes.isEmpty || bytes.lengthInBytes > maxPhotoBytes,
        )) {
      return 'Maksimal 8 foto, masing-masing maksimal 2 MB.';
    }
    if (listedLocally && photos.isEmpty) {
      return 'Tambahkan minimal satu foto untuk menampilkan kost di katalog.';
    }
    if ((latitude == null) != (longitude == null) ||
        (latitude != null && (!latitude.isFinite || latitude.abs() > 90)) ||
        (longitude != null && (!longitude.isFinite || longitude.abs() > 180)) ||
        (accuracy != null &&
            (!accuracy.isFinite || accuracy < 0 || latitude == null))) {
      return 'Koordinat lokasi tidak valid.';
    }
    return null;
  }

  String? get validationError => validate(
    name: name,
    area: area,
    address: address,
    type: type,
    monthlyPrice: monthlyPrice,
    totalRooms: totalRooms,
    availableRooms: availableRooms,
    photos: photos,
    listedLocally: listedLocally,
    latitude: latitude,
    longitude: longitude,
    accuracy: accuracy,
  );
}

String formatDraftPrice(int price) {
  final digits = price.toString();
  final result = StringBuffer('Rp');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) result.write('.');
    result.write(digits[i]);
  }
  return result.toString();
}

/// Device result supplied by the location module through Dara's integration.
class PropertyLocation {
  const PropertyLocation({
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

class PropertyLocationException implements Exception {
  const PropertyLocationException(this.message);
  final String message;
}

typedef PropertyLocationReader = Future<PropertyLocation> Function();
