import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

class AppState {
  AppState(this._prefs);

  final SharedPreferences _prefs;

  static const _kDbUrl = 'fb_db_url';

  FirebaseApi? api;
  String? storedDbUrl;

  bool get hasConfig => api != null;

  Future<void> bootstrap() async {
    storedDbUrl = _prefs.getString(_kDbUrl);
    final url = storedDbUrl;
    if (url == null || url.isEmpty) return;
    api = FirebaseApi(dbUrl: url);
  }

  Future<void> saveConfig({required String dbUrl}) async {
    storedDbUrl = dbUrl.trim();
    await _prefs.setString(_kDbUrl, storedDbUrl!);
    api = FirebaseApi(dbUrl: storedDbUrl!);
  }
}
