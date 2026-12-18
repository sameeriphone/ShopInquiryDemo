import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/visit.dart';

/// Persistence contract for storing shop visits locally on the device.
abstract class VisitStorage {
  Future<List<Visit>> loadVisits();
  Future<void> saveVisits(List<Visit> visits);
}

/// Persists visits as JSON inside [SharedPreferences] so records survive app restarts.
class SharedPreferencesVisitStorage implements VisitStorage {
  SharedPreferencesVisitStorage({
    this._preferences,
    this.storageKey = 'shop_visits_v1',
  });

  final SharedPreferences? _preferences;
  final String storageKey;

  Future<SharedPreferences> get _prefs async =>
      _preferences ?? await SharedPreferences.getInstance();

  @override
  Future<List<Visit>> loadVisits() async {
    final prefs = await _prefs;
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }

    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((item) {
      final visit = Visit.fromJson(Map<String, dynamic>.from(item as Map));
      // Recover any sync that was interrupted when the app terminated.
      if (visit.syncStatus == SyncStatus.syncing) {
        return visit.copyWith(syncStatus: SyncStatus.pending, clearNextRetryAt: true);
      }
      return visit;
    }).toList();
  }

  @override
  Future<void> saveVisits(List<Visit> visits) async {
    final prefs = await _prefs;
    final encoded = jsonEncode(visits.map((v) => v.toJson()).toList());
    await prefs.setString(storageKey, encoded);
  }
}
