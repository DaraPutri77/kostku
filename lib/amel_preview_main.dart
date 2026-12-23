import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'core/services/property_draft_repository.dart';
import 'core/theme/app_theme.dart';
import 'modules/owner/properties/owner_properties_view.dart';

void main() {
  if (!kDebugMode) throw StateError('Preview hanya tersedia dalam mode debug.');
  WidgetsFlutterBinding.ensureInitialized();
  final repository = SqlitePropertyDraftRepository(
    ownerId: 'local-device-owner',
  );
  runApp(
    MaterialApp(
      title: 'KostKu · Uji Properti Lokal',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: OwnerPropertiesView(repository: repository),
    ),
  );
}
