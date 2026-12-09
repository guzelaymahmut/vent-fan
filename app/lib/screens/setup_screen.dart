import 'package:flutter/material.dart';

import '../app_state.dart';
import 'devices_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.app});

  final AppState app;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late final TextEditingController _dbUrlCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _dbUrlCtrl = TextEditingController(text: widget.app.storedDbUrl ?? '');
  }

  @override
  void dispose() {
    _dbUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    var url = _dbUrlCtrl.text.trim();
    if (url.isEmpty) {
      setState(() => _error = 'Veritabanı URL gerekli.');
      return;
    }
    if (!url.startsWith('http')) {
      setState(() => _error = 'URL "https://" ile başlamalı.');
      return;
    }
    if (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }

    await widget.app.saveConfig(dbUrl: url);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => DevicesScreen(app: widget.app)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Bağlantı Ayarları')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Firebase Realtime Database ekranındaki URL\'yi yazın:\n\n'
                'https://<proje>-default-rtdb.europe-west1.firebasedatabase.app\n\n'
                'Bu adres zaten ESP32 koduna yazıldığı bilgiyle aynı olmalı.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _dbUrlCtrl,
            decoration: const InputDecoration(
              labelText: 'Realtime Database URL',
              hintText:
                  'https://havalandirma-fan-default-rtdb.europe-west1.firebasedatabase.app',
              border: OutlineInputBorder(),
            ),
            autocorrect: false,
            keyboardType: TextInputType.url,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _save,
            child: const Text('Kaydet ve Devam Et'),
          ),
        ],
      ),
    );
  }
}
