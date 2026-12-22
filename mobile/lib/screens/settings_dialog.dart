import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart';
import '../theme/app_theme.dart';

Future<AppSettings?> showSettingsDialog(
    BuildContext context, AppSettings current) {
  final s = current.clone();
  return showDialog<AppSettings>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('Köprü ve Ses Ayarları'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<AppTheme>(
                  initialValue: appThemeNotifier.value,
                  decoration: const InputDecoration(labelText: 'Tema'),
                  items: AppTheme.values
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(t.label),
                          ))
                      .toList(),
                  onChanged: (t) async {
                    if (t == null) return;
                    appThemeNotifier.value = t;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString('app_theme', t.name);
                  },
                ),
                const Divider(),
                _slider('Sağlık kontrolü (sn)', s.healthTimeoutSec.toDouble(),
                    1, 15, (v) => setD(() => s.healthTimeoutSec = v.round())),
                _slider('Ses yükleme (sn)', s.uploadTimeoutSec.toDouble(), 10,
                    120, (v) => setD(() => s.uploadTimeoutSec = v.round())),
                _slider('Sessizlik eşiği (ms)', s.silenceMs.toDouble(), 500,
                    3000, (v) => setD(() => s.silenceMs = v.round())),
                _slider('Azami kayıt (sn)', s.maxRecordSec.toDouble(), 5, 60,
                    (v) => setD(() => s.maxRecordSec = v.round())),
                _slider('VAD eşiği (dB)', s.vadThresholdDb, -80, -10,
                    (v) => setD(() => s.vadThresholdDb = v)),
                _slider('TTS ses yüksekliği (%)', s.ttsVolume * 100, 0, 100,
                    (v) => setD(() => s.ttsVolume = v / 100)),
                const Divider(),
                DropdownButtonFormField<int>(
                  initialValue: s.sampleRate,
                  decoration:
                      const InputDecoration(labelText: 'Örnekleme hızı'),
                  items: const [
                    DropdownMenuItem(
                        value: 16000, child: Text('16 kHz (önerilen)')),
                    DropdownMenuItem(value: 44100, child: Text('44.1 kHz')),
                  ],
                  onChanged: (v) =>
                      setD(() => s.sampleRate = v ?? s.sampleRate),
                ),
                DropdownButtonFormField<bool>(
                  initialValue: s.useWav,
                  decoration: const InputDecoration(labelText: 'Format'),
                  items: const [
                    DropdownMenuItem(
                        value: false, child: Text('AAC-LC (.m4a)')),
                    DropdownMenuItem(
                        value: true, child: Text('WAV (kayıpsız)')),
                  ],
                  onChanged: (v) => setD(() => s.useWav = v ?? s.useWav),
                ),
                SwitchListTile(
                  title: const Text('Dönüştürülen metni sesli oku (TTS)'),
                  value: s.ttsEnabled,
                  onChanged: (v) => setD(() => s.ttsEnabled = v),
                ),
                SwitchListTile(
                  title: const Text('Otomatik gönderim (kayıt bitince)'),
                  value: s.autoSend,
                  onChanged: (v) => setD(() => s.autoSend = v),
                ),
                SwitchListTile(
                  title: const Text('Başarılı dönüşte yönü değiştir'),
                  value: s.autoSwitchDirection,
                  onChanged: (v) => setD(() => s.autoSwitchDirection = v),
                ),
                SwitchListTile(
                  title: const Text('timings_ms göster'),
                  value: s.saveTimings,
                  onChanged: (v) => setD(() => s.saveTimings = v),
                ),
                SwitchListTile(
                  title: const Text('Hata durumunda mock moda geç'),
                  value: s.fallbackToMock,
                  onChanged: (v) => setD(() => s.fallbackToMock = v),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, s),
            child: const Text('Kaydet ve Uygula'),
          ),
        ],
      ),
    ),
  );
}

Widget _slider(String label, double value, double min, double max,
    ValueChanged<double> onChanged) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label: ${value.round()}'),
      Slider(
        value: value.clamp(min, max).toDouble(),
        min: min,
        max: max,
        onChanged: onChanged,
      ),
    ],
  );
}
