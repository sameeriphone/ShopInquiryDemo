import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/today_visits_screen.dart';
import 'services/visit_storage.dart';
import 'services/visit_sync_client.dart';
import 'services/visit_sync_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ShopVisitsApp());
}

/// Root widget for the Shop Visits tracker app.
class ShopVisitsApp extends StatefulWidget {
  const ShopVisitsApp({
    super.key,
    this.controller,
  });

  /// Optional pre-configured controller (useful in tests).
  final VisitController? controller;

  @override
  State<ShopVisitsApp> createState() => _ShopVisitsAppState();
}

class _ShopVisitsAppState extends State<ShopVisitsApp> {
  late final VisitController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        VisitController(
          storage: SharedPreferencesVisitStorage(),
          syncClient: StubVisitSyncClient(),
        );
    unawaited(_controller.initialize());
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shop Visits',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          brightness: Brightness.light,
        ),
      ),
      home: TodayVisitsScreen(controller: _controller),
    );
  }
}
