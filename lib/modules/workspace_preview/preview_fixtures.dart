// Local synthetic preview data. It is NOT live listing, user or booking data.
// Replace this fixture adapter with the relevant module repository when ready.
class PreviewProperty {
  const PreviewProperty({
    required this.name,
    required this.district,
    required this.priceLabel,
    required this.type,
    required this.freeRooms,
    required this.totalRooms,
    required this.image,
    required this.facilities,
  });
  final String name;
  final String district;
  final String priceLabel;
  final String type;
  final int freeRooms;
  final int totalRooms;
  final String image;
  final List<String> facilities;
}

abstract final class PreviewFixtures {
  static const properties = [
    PreviewProperty(
      name: 'Kost Melati Residence',
      district: 'Jombang, Jawa Timur',
      priceLabel: 'Rp1.250.000',
      type: 'Putri',
      freeRooms: 3,
      totalRooms: 12,
      image: 'assets/images/kost_onboarding.png',
      facilities: ['Wi-Fi', 'AC', 'Kamar mandi dalam'],
    ),
    PreviewProperty(
      name: 'Kost Anggrek Asri',
      district: 'Diwek, Jombang',
      priceLabel: 'Rp1.400.000',
      type: 'Campur',
      freeRooms: 2,
      totalRooms: 8,
      image: 'assets/images/kost_preview_exterior.png',
      facilities: ['Wi-Fi', 'Parkir', 'Dapur bersama'],
    ),
  ];
  static const bookingCounts = {
    'Menunggu': 4,
    'Disetujui': 8,
    'Selesai': 5,
    'Ditolak': 2,
    'Dibatalkan': 1,
  };
}
