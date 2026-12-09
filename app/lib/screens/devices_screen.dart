import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../app_state.dart';
import '../models.dart';
import 'device_screen.dart';
import 'setup_screen.dart';

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key, required this.app});

  final AppState app;

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  Timer? _poll;
  List<Device> _devices = [];
  String? _error;
  bool _loading = true;
  bool _fetching = false;
  DateTime _fetchedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _fetch();
    _poll =
        Timer.periodic(const Duration(milliseconds: 2500), (_) => _fetch());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _fetch() async {
    final api = widget.app.api;
    if (api == null || _fetching) return;
    _fetching = true;
    try {
      final data = await api.read('devices');
      final list = <Device>[];
      data?.forEach((id, value) {
        if (value is Map) {
          list.add(Device.fromJson(id, value.cast<String, dynamic>()));
        }
      });
      list.sort((a, b) => a.name.compareTo(b.name));
      if (!mounted) return;
      setState(() {
        _devices = list;
        _error = null;
        _loading = false;
        _fetchedAt = DateTime.now();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Bağlantı hatası.';
        _loading = false;
      });
    } finally {
      _fetching = false;
    }
  }

  void _openSettings() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => SetupScreen(app: widget.app)),
    );
  }

  String _fmtRemaining(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String _subtitle(Device device) {
    final st = device.status;
    if (!st.online) return 'Çevrimdışı';
    if (st.running) {
      final elapsed = DateTime.now().difference(_fetchedAt).inSeconds;
      var rem = st.remainingSec - elapsed;
      if (rem < 0) rem = 0;
      return 'Çalışıyor • kalan ${_fmtRemaining(rem)}';
    }
    return 'Beklemede';
  }

  Color _statusColor(Device device, ThemeData theme) {
    final st = device.status;
    if (!st.online) return Colors.grey;
    return st.running ? Colors.greenAccent : theme.colorScheme.outline;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fan Kontrol'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: _fetch,
          ),
          IconButton(
            tooltip: 'Bağlantı ayarları',
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetch,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null)
              Card(
                color: theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(_error!,
                      style:
                          TextStyle(color: theme.colorScheme.onErrorContainer)),
                ),
              ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_devices.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  children: [
                    Icon(Icons.devices_other,
                        size: 64, color: theme.colorScheme.outline),
                    const SizedBox(height: 12),
                    Text(
                      'Henüz cihaz yok.\nESP32 kartına güç verin; kendini '
                      'otomatik kaydedecek.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              )
            else
              ..._devices.map(
                (d) => Card(
                  child: ListTile(
                    leading: Icon(Icons.power_settings_new,
                        color: _statusColor(d, theme), size: 32),
                    title: Text(d.name),
                    subtitle: Text(_subtitle(d)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => DeviceScreen(
                            app: widget.app,
                            deviceId: d.id,
                            initialName: d.name,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
