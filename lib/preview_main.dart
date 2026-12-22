import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'modules/workspace_preview/workspace_preview_view.dart';

void main() {
  if (!kDebugMode) {
    throw StateError('Preview hanya tersedia dalam mode debug.');
  }

  runApp(
    MaterialApp(
      title: 'KostKu UI Preview',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const WorkspacePreviewView(),
    ),
  );
}
