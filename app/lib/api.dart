import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class FirebaseApi {
  FirebaseApi({required this.dbUrl});

  final String dbUrl;

  String get _root => dbUrl.trim().replaceAll(RegExp(r'/+$'), '');

  Future<Map<String, dynamic>?> read(String path) async {
    final r = await http
        .get(Uri.parse('$_root/$path.json'))
        .timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) {
      throw ApiException('Veri okunamadı (HTTP ${r.statusCode}).');
    }
    final text = utf8.decode(r.bodyBytes).trim();
    if (text.isEmpty || text == 'null') return null;
    final data = jsonDecode(text);
    return data is Map ? data.cast<String, dynamic>() : null;
  }

  Future<void> write(String path, Object data) async {
    final r = await http
        .put(Uri.parse('$_root/$path.json'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(data))
        .timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) {
      throw ApiException('Yazılamadı (HTTP ${r.statusCode}).');
    }
  }

  Future<void> sendCommand(String deviceId,
      {required bool start, int durationSec = 0}) {
    return write('devices/$deviceId/command', {
      'action': start ? 'start' : 'stop',
      'durationSec': durationSec,
      'ts': {'.sv': 'timestamp'},
    });
  }
}
