import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../app_state.dart';
import '../models.dart';

class DeviceScreen extends StatefulWidget {
  const DeviceScreen({
    super.key,
    required this.app,
    required this.deviceId,
    required this.initialName,
  });

  final AppState app;
  final String deviceId;
  final String initialName;

  @override
  State<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends State<DeviceScreen> {
  static const _presetMinutes = [1, 5, 10, 15, 30, 60];

  Timer? _poll;
  Timer? _tick;
  Device? _device;
  DateTime _fetchedAt = DateTime.fromMillisecondsSinceEpoch(0);
  String? _error;
  bool _fetching = false;
  bool _busy = false;
  int _selectedSec = 300;
  bool _durationChosen = false;

  @override
  void initState() {
    super.initState();
    _fetch();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _fetch());
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final data =
          await widget.app.api!.read('devices/${widget.deviceId}');
      if (data == null) return;
      final device = Device.fromJson(widget.deviceId, data);
      if (!mounted) return;
      setState(() {
        _device = device;
        _fetchedAt = DateTime.now();
        _error = null;
        if (!_durationChosen) _selectedSec = device.status.durationSec;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() =>
          _error = e is ApiException ? e.message : 'Bağlantı hatası.');
    } finally {
      _fetching = false;
    }
  }

  int get _remainingNow {
    final d = _device;
    if (d == null || !d.status.running) return 0;
    final elapsed = DateTime.now().difference(_fetchedAt).inSeconds;
    final rem = d.status.remainingSec - elapsed;
    return rem < 0 ? 0 : rem;
  }

  String _fmtCountdown(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(bool start) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.app.api!.sendCommand(
        widget.deviceId,
        start: start,
        durationSec: _selectedSec,
      );
      _snack(start
          ? 'Başlatma komutu gönderildi (${_selectedSec ~/ 60} dk)'
          : 'Durdurma komutu gönderildi');
      _fetching = false;
      await _fetch();
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<int?> _askMinutes({required int initial}) async {
    final ctrl = TextEditingController(text: '$initial');
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Süre (dakika)'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: '1 - 720',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              final v = int.tryParse(ctrl.text.trim());
              if (v != null && v >= 1 && v <= 720) {
                Navigator.pop(ctx, v);
              }
            },
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return result;
  }

  Future<void> _pickCustomDuration() async {
    var current = (_selectedSec / 60).round();
    if (current < 1) current = 1;
    if (current > 720) current = 720;
    final minutes = await _askMinutes(initial: current);
    if (minutes == null || !mounted) return;
    setState(() {
      _selectedSec = minutes * 60;
      _durationChosen = true;
    });
  }

  Future<void> _saveSchedule() async {
    final d = _device;
    if (d == null) return;
    final map = <String, dynamic>{};
    d.schedule.forEach((key, value) => map[key] = value.toJson());
    setState(() => _busy = true);
    try {
      await widget.app.api!
          .write('devices/${widget.deviceId}/schedule', map);
      _fetching = false;
      await _fetch();
      _snack('Program kaydedildi');
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addSlot() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
      helpText: 'Başlama saati',
    );
    if (picked == null || !mounted) return;

    final minutes = await _askMinutes(initial: 10);
    if (minutes == null || !mounted) return;

    final d = _device;
    if (d == null) return;
    final id = 'p${DateTime.now().millisecondsSinceEpoch}';
    final time =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    d.schedule[id] = ScheduleSlot(
      id: id,
      time: time,
      durationSec: minutes * 60,
      enabled: true,
    );
    await _saveSchedule();
  }

  Future<void> _toggleSlot(ScheduleSlot slot, bool enabled) async {
    final d = _device;
    if (d == null) return;
    d.schedule[slot.id] = ScheduleSlot(
      id: slot.id,
      time: slot.time,
      durationSec: slot.durationSec,
      enabled: enabled,
    );
    await _saveSchedule();
  }

  Future<void> _deleteSlot(ScheduleSlot slot) async {
    final d = _device;
    if (d == null) return;
    d.schedule.remove(slot.id);
    await _saveSchedule();
  }

  @override
  Widget build(BuildContext context) {
    final d = _device;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(d?.name ?? widget.initialName),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _fetching = false;
              _fetch();
            },
          ),
        ],
      ),
      body: ListView(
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
          _statusCard(theme),
          const SizedBox(height: 12),
          _durationCard(theme),
          const SizedBox(height: 12),
          _actionButtons(),
          const SizedBox(height: 12),
          _scheduleCard(theme),
        ],
      ),
    );
  }

  Widget _statusCard(ThemeData theme) {
    final d = _device;
    final st = d?.status;
    final online = st?.online ?? false;
    final running = st?.running == true;

    String title;
    Color color;
    IconData icon;
    if (d == null) {
      title = 'Yükleniyor...';
      color = theme.colorScheme.outline;
      icon = Icons.hourglass_empty;
    } else if (!online) {
      title = 'Çevrimdışı';
      color = Colors.grey;
      icon = Icons.wifi_off;
    } else if (running) {
      title = 'Çalışıyor';
      color = Colors.greenAccent;
      icon = Icons.air;
    } else {
      title = 'Kapalı';
      color = theme.colorScheme.outline;
      icon = Icons.power_settings_new;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(icon, size: 56, color: color),
            const SizedBox(height: 8),
            Text(
              title,
              style: theme.textTheme.titleLarge
                  ?.copyWith(color: color, fontWeight: FontWeight.bold),
            ),
            if (online && running) ...[
              const SizedBox(height: 4),
              Text(_fmtCountdown(_remainingNow),
                  style: theme.textTheme.displaySmall),
              Text('kalan süre', style: theme.textTheme.bodySmall),
            ],
            if (d != null && !online) ...[
              const SizedBox(height: 4),
              Text('Komutlar cihaz bağlanınca uygulanır.',
                  style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }

  Widget _durationCard(ThemeData theme) {
    final chips = <Widget>[];
    for (final m in _presetMinutes) {
      final sec = m * 60;
      chips.add(ChoiceChip(
        label: Text('$m dk'),
        selected: _selectedSec == sec,
        onSelected: (_) => setState(() {
          _selectedSec = sec;
          _durationChosen = true;
        }),
      ));
    }

    final isPreset =
        _selectedSec % 60 == 0 && _presetMinutes.contains(_selectedSec ~/ 60);
    if (!isPreset) {
      chips.add(ChoiceChip(
        label: Text('${_selectedSec ~/ 60} dk'),
        selected: true,
        onSelected: (_) {},
      ));
    }

    chips.add(ActionChip(
      avatar: const Icon(Icons.edit, size: 18),
      label: const Text('Özel'),
      onPressed: _busy ? null : _pickCustomDuration,
    ));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Çalışma süresi', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: chips),
          ],
        ),
      ),
    );
  }

  Widget _actionButtons() {
    final st = _device?.status;
    final running = st?.running == true && _remainingNow > 0;
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _busy ? null : () => _run(!running),
            icon: Icon(running ? Icons.stop : Icons.play_arrow),
            label: Text(_busy
                ? 'Gönderiliyor...'
                : (running ? 'Durdur' : 'Başlat')),
            style: running
                ? FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700)
                : null,
          ),
        ),
        if (running) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _busy ? null : () => _run(true),
              child: Text(
                  'Seçili süreyle yeniden başlat (${_selectedSec ~/ 60} dk)'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _scheduleCard(ThemeData theme) {
    final d = _device;
    final slots = d?.schedule.values.toList() ?? <ScheduleSlot>[];
    slots.sort((a, b) => a.time.compareTo(b.time));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Zamanlanmış program',
                    style: theme.textTheme.titleMedium),
                const Spacer(),
                IconButton(
                  tooltip: 'Program ekle',
                  onPressed: _busy ? null : _addSlot,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (slots.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Henüz program yok. + ile saat ekleyin.',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else
              ...slots.map(
                (s) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule),
                  title: Text(s.time),
                  subtitle: Text('${s.durationSec ~/ 60} dk'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: s.enabled,
                        onChanged:
                            _busy ? null : (v) => _toggleSlot(s, v),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed:
                            _busy ? null : () => _deleteSlot(s),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
