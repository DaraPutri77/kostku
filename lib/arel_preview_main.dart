import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import 'core/services/device_location_service.dart';
import 'core/theme/app_theme.dart';
import 'modules/tenant/explore/explore_filter.dart';
import 'modules/tenant/explore/tenant_explore_view.dart';

void main() {
  if (!kDebugMode) {
    throw StateError('Uji modul hanya tersedia dalam mode debug.');
  }
  runApp(
    MaterialApp(
      title: 'KostKu · Uji Jelajah',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: TenantExploreView(
        locationReader: DeviceLocationService(),
        testCatalog: true,
        loader: () async => const [
          ExploreListing(
            id: 1,
            name: 'Kost Melati Uji',
            area: 'Jombang',
            address: 'Alamat uji',
            monthlyPrice: 1250000,
            type: 'Putri',
            availableRooms: 3,
            facilities: ['Wi-Fi'],
          ),
          ExploreListing(
            id: 2,
            name: 'Kost Anggrek Uji',
            area: 'Diwek, Jombang',
            address: 'Alamat uji',
            monthlyPrice: 1400000,
            type: 'Campur',
            availableRooms: 2,
            facilities: ['Parkir'],
          ),
        ],
      ),
    ),
  );
}
