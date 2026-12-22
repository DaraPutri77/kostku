import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/modules/owner/properties/property_draft.dart';

PropertyDraft draft({
  int? id,
  int available = 2,
  int price = 1200000,
  List<Uint8List> photos = const [],
  bool listed = false,
}) => PropertyDraft(
  id: id,
  name: 'Kost Uji',
  area: 'Jombang',
  address: 'Alamat pengujian',
  type: 'Putri',
  monthlyPrice: price,
  totalRooms: 5,
  availableRooms: available,
  facilities: ['Wi-Fi'],
  rules: '',
  photos: photos,
  listedLocally: listed,
);

void main() {
  test('draft validation accepts valid data and zero available rooms', () {
    expect(draft().validationError, isNull);
    expect(draft(available: 0).validationError, isNull);
  });

  test('quota cannot exceed total rooms and price must be positive', () {
    expect(draft(available: 6).validationError, isNotNull);
    expect(draft(available: -1).validationError, isNotNull);
    expect(draft(price: 0).validationError, isNotNull);
  });

  test('photo count and size limits are validated', () {
    expect(
      draft(photos: List.generate(9, (_) => Uint8List(1))).validationError,
      isNotNull,
    );
    expect(
      draft(photos: [Uint8List(PropertyDraft.maxPhotoBytes + 1)])
          .validationError,
      isNotNull,
    );
    expect(draft(photos: [Uint8List(1)]).validationError, isNull);
  });

  test('listed local property requires a photo', () {
    expect(draft(listed: true).validationError, isNotNull);
    expect(draft(listed: true, photos: [Uint8List(1)]).validationError, isNull);
  });

  test('rupiah amounts format consistently', () {
    expect(formatDraftPrice(1250000), 'Rp1.250.000');
  });
}
