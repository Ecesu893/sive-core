import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_settings.dart';
import '../models/bridge_response.dart';
import '../services/api_service.dart';
import '../services/audio_service.dart';
import 'settings_dialog.dart';

enum UiState { idle, listening, recording, uploading, playing }

class BridgeScreen extends StatefulWidget {
  const BridgeScreen({super.key});

  @override
  State<BridgeScreen> createState() => _BridgeScreenState();
}

class _BridgeScreenState extends State<BridgeScreen> {
  AppSettings _s = AppSettings();
  late ApiService _api = ApiService(_s);
  final AudioService _audio = AudioService();
  final TextEditingController _urlCtrl = TextEditingController();

  UiState _state = UiState.idle;
  bool? _healthy;
  double? _liveDb;
  final List<bool> _judgements = [];
  bool _judged = false;
  final List<double> _calibSamples = [];
  bool _vadCalibrating = false;
  double? _vadThresholdDb;
  BridgeResponse? _result;
  String? _error;
  String _fileLabel = '';
  String? _pickedPath;

  StreamSubscription<double>? _ampSub;
  bool _busy = false;
  bool _speaking = false;
  DateTime? _segmentStart;
  DateTime? _speechStart;
  DateTime? _silenceSince;
  @override
  void initState() {
    super.initState();
    _loadSavedBaseUrl();
  }

  Future<void> _loadSavedBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('base_url');

    if (!mounted) return;

    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _s.baseUrl = savedUrl.trim();
    }

    _urlCtrl.text = _s.baseUrl;
    _api = ApiService(_s);
    _checkHealth();
  }

  @override
  void dispose() {
    _ampSub?.cancel();
    _audio.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  String get _endpointPath => _s.direction == Direction.lehceToStandart
      ? ApiService.customerToOperatorPath
      : ApiService.operatorToCustomerPath;

  String _portOf(String url) => Uri.tryParse(url)?.port.toString() ?? '';

  String _fileName(String p) => p.split(RegExp(r'[\\/]')).last;

  void _setState(UiState st) {
    if (mounted) setState(() => _state = st);
  }

  Future<void> _checkHealth() async {
    final ok = await _api.checkHealth();
    if (mounted) setState(() => _healthy = ok);
  }

 Future<void> _applySettings(AppSettings s) async {
  setState(() {
    _s = s;
    _api = ApiService(_s);
    _urlCtrl.text = _s.baseUrl;
  });

  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('base_url', _s.baseUrl);

  _checkHealth();
} 
  Future<void> _sendFeedback() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final nameCtrl =
        TextEditingController(text: prefs.getString('feedback_name') ?? '');
    final noteCtrl = TextEditingController();
    final r = _result;
    String v(String? s) => (s == null || s.isEmpty) ? '-' : s;
    final lastJudge = _judgements.isEmpty
        ? 'Henüz değerlendirilmedi'
        : (_judgements.last ? 'Doğru' : 'Yanlış');
    final info = 'Son değerlendirme: $lastJudge\n'
        'Yön: ${v(r?.direction)}\n'
        'Söylenen (transkript): ${v(r?.rawText)}\n'
        'Dönüştürülen: ${v(r?.convertedText)}';
    bool consent = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Geri Bildirim'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Adın'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Düşüncen, önerin ya da hata',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Mesajınla birlikte gönderilecek bilgiler:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(info, style: const TextStyle(fontSize: 12)),
                CheckboxListTile(
                  value: consent,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'Yukarıdaki bilgilerin sivecore369@gmail.com adresine e-posta ile gönderilmesine izin veriyorum.',
                    style: TextStyle(fontSize: 13),
                  ),
                  onChanged: (val) => setD(() => consent = val ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: consent ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Gönder'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;

    final name =
        nameCtrl.text.trim().isEmpty ? 'İsimsiz' : nameCtrl.text.trim();
    await prefs.setString('feedback_name', name);
    final note = noteCtrl.text.trim().isEmpty ? '-' : noteCtrl.text.trim();
    final body = 'İsim: $name\n\nMesaj:\n$note\n\n'
        '--- Otomatik eklenen bilgiler ---\n$info';
    final uri = Uri.parse(
      'mailto:sivecore369@gmail.com'
      '?subject=${Uri.encodeComponent('Şive Köprüsü geri bildirim')}'
      '&body=${Uri.encodeComponent(body)}',
    );

    var opened = false;
    try {
      opened = await launchUrl(uri);
    } catch (_) {}
    if (opened) return;

    await Clipboard.setData(ClipboardData(text: body));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Mail uygulaması açılamadı. Metin kopyalandı, sivecore369@gmail.com adresine gönderebilirsin.',
        ),
      ),
    );
  }
Future<void> _openSettings() async {
  final s = await showSettingsDialog(context, _s);
  if (s != null) await _applySettings(s);
}
  
  // ---------- Mikrofon ve VAD ----------

  Future<void> _toggleMic() async {
    if (_busy) return;
    if (_state == UiState.listening || _state == UiState.recording) {
      await _stopMic(send: true, resume: false);
    } else {
      await _startMic();
    }
  }

  Future<void> _startMic() async {
    if (!mounted) return;
    if (!await _audio.hasMicPermission()) {
      setState(() =>
          _error = 'Mikrofon izni verilmedi. Uygulama izinlerinden açın.');
      return;
    }
    try {
      await _audio.start(_s);
    } catch (e) {
      setState(() => _error = 'Kayıt başlatılamadı: $e');
      return;
    }

    _segmentStart = null;
    _speaking = false;
    _speechStart = null;
    _silenceSince = null;

    _calibSamples.clear();
    _vadThresholdDb = null;
    _vadCalibrating = _s.vadEnabled;

    setState(() {
      _error = null;
      _state = _s.vadEnabled ? UiState.listening : UiState.recording;
    });

    if (_s.vadEnabled) {
      _ampSub = _audio.amplitudeStream().listen(_onAmplitude);
    }
  }

  Future<void> _stopMic({required bool send, bool resume = true}) async {
    await _ampSub?.cancel();
    _ampSub = null;
    final hadSpeech = _speaking;
    _speaking = false;
    final path = await _audio.stop();
    if (path == null) {
      _setState(UiState.idle);
      return;
    }
    if (!send) {
      try {
        await File(path).delete();
      } catch (_) {}
      _setState(UiState.idle);
      return;
    }
    if (_s.vadEnabled && !hadSpeech) {
      try {
        await File(path).delete();
      } catch (_) {}
      _setState(UiState.idle);
      return;
    }
    if (!_s.autoSend) {
      _pickedPath = path;
      _fileLabel = _fileName(path);
      _setState(UiState.idle);
      return;
    }
    await _sendFile(path, fromMic: resume);
  }

  void _onAmplitude(double db) {
    if (mounted) setState(() => _liveDb = db);
    if (_busy || !mounted) return;
    final now = DateTime.now();

    // Sessiz anların son ~3 saniyesini tut, ortam seviyesini oradan çıkar
    if (_vadCalibrating) {
      _calibSamples.add(db);
      if (_calibSamples.length >= 20) {
        final sorted = [..._calibSamples]..sort();
        _vadThresholdDb =
            (sorted[sorted.length ~/ 2] + 12).clamp(-70.0, -15.0).toDouble();
        _vadCalibrating = false;
      }
      return;
    }
    final threshold = _vadThresholdDb ?? -40.0;
    if (db > threshold) {
      _speechStart ??= now;
      _silenceSince = null;
      if (!_speaking &&
          now.difference(_speechStart!).inMilliseconds >= _s.minSpeechMs) {
        _speaking = true;
        _segmentStart = now;
        _setState(UiState.recording);
      }
    } else {
      _speechStart = null;
      if (_speaking) {
        _silenceSince ??= now;
        if (now.difference(_silenceSince!).inMilliseconds >= _s.silenceMs) {
          _finishSegment();
          return;
        }
      }
    }

    if (_speaking &&
        now.difference(_segmentStart!).inSeconds >= _s.maxRecordSec) {
      _finishSegment();
    }
  }

  Future<void> _finishSegment() async {
    if (_busy) return;
    _busy = true;
    try {
      await _stopMic(send: true);
    } finally {
      _busy = false;
    }
  }

  // ---------- Gönderme ve oynatma ----------

  Future<void> _sendFile(String path,
      {bool fromMic = true, bool deleteAfter = true}) async {
    _busy = true;
    _fileLabel = _fileName(path);
    _setState(UiState.uploading);
    try {
      final res = await _api.send(filePath: path, direction: _s.direction);
      _result = res;
      _judged = false;
      _error = null;
      if (_s.autoSwitchDirection && res.status == 'ok') {
        _s.direction = _s.direction.opposite;
      }
      if (mounted) setState(() {});

      final url = res.audioUrl;
      if (res.status == 'ok' &&
          _s.ttsEnabled &&
          url != null &&
          url.isNotEmpty) {
        _setState(UiState.playing);
        await _audio.play(_api.absoluteUrl(url), _s.ttsVolume);
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      if (deleteAfter) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      _busy = false;
      if (mounted) setState(() {});
      if (fromMic && _s.vadEnabled && _s.autoSend) {
        await _startMic();
      } else {
        _setState(UiState.idle);
      }
    }
  }

  Future<void> _pickFile() async {
    final p = await _audio.pickAudioFile();
    if (p == null) return;
    setState(() {
      _pickedPath = p;
      _fileLabel = _fileName(p);
    });
  }

  Future<void> _sendPicked() async {
    final p = _pickedPath;
    if (p == null || _busy) return;
    _pickedPath = null;
    await _sendFile(p, fromMic: false, deleteAfter: false);
  }

  Future<void> _replay() async {
    final u = _result?.audioUrl;
    if (u == null || u.isEmpty || _busy) return;
    _busy = true;
    _setState(UiState.playing);
    try {
      await _audio.play(_api.absoluteUrl(u), _s.ttsVolume);
    } catch (e) {
      setState(() => _error = 'Ses oynatılamadı: $e');
    } finally {
      _busy = false;
      _setState(UiState.idle);
    }
  }

  // ---------- Arayüz ----------

  String _stateLabel() {
    switch (_state) {
      case UiState.idle:
        return 'Hazır / kayıt alınabilir';
      case UiState.listening:
        return 'Dinleniyor (konuşma bekleniyor)';
      case UiState.recording:
        return 'Kayıt yapılıyor';
      case UiState.uploading:
        return 'Gönderiliyor...';
      case UiState.playing:
        return 'Yanıt oynatılıyor';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('sive-core • Tablet Köprüsü'),
        actions: [
          _Badge(
            text: _s.mockMode ? 'MOCK MOD: AKTİF' : 'MOCK MOD: KAPALI',
            color: _s.mockMode ? Colors.teal : Colors.grey,
          ),
          const SizedBox(width: 6),
          _Badge(
            text: _s.mockMode
                ? 'MOCK YANIT'
                : (_healthy == true
                    ? 'ONLINE (Port ${_portOf(_s.baseUrl)})'
                    : 'OFFLINE'),
            color: _s.mockMode
                ? Colors.teal
                : (_healthy == true ? Colors.green : Colors.redAccent),
          ),
                   IconButton(icon: const Icon(Icons.refresh), onPressed: _checkHealth),
          IconButton(
              icon: const Icon(Icons.feedback_outlined),
              tooltip: 'Geri bildirim',
              onPressed: _sendFeedback),
          IconButton(
              icon: const Icon(Icons.settings), onPressed: _openSettings),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(28),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Doğru: ${_judgements.where((e) => e).length}   Yanlış: ${_judgements.where((e) => !e).length}   Son: ${_judgements.isEmpty ? "-" : (_judgements.last ? "Doğru" : "Yanlış")}',
            ),
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(builder: (context, c) {
          final connection = _connectionCard();
          final voice = _voiceCard();
          final output = _outputCard();
         if (c.maxWidth > 900) {
            return SingleChildScrollView(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Column(children: [connection, voice])),
                  const SizedBox(width: 12),
                  Expanded(child: Column(children: [output])),
                ],
              ),
            );
          }
          return SingleChildScrollView(
            child: Column(children: [connection, voice, output]),
          );

        }),
      ),
    );
  }

  Widget _card({
    required String title,
    Widget? trailing,
    required List<Widget> children,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _connectionCard() {
    return _card(
      title: 'Bağlantı ve Mod Yönetimi',
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mock Mod (API olmadan test)'),
          subtitle: const Text('Açıkken sunucuya gitmez, sahte yanıt üretir'),
          value: _s.mockMode,
          onChanged: (v) {
            setState(() => _s.mockMode = v);
            _checkHealth();
          },
        ),
        TextField(
          controller: _urlCtrl,
          decoration: const InputDecoration(
            labelText: 'Base URL',
            prefixIcon: Icon(Icons.link),
          ),
           onSubmitted: (v) async {
             _s.baseUrl = v.trim();
             await _applySettings(_s);
},
        ),
        const SizedBox(height: 12),
        InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Upload endpoint',
            prefixIcon: Icon(Icons.call_split),
          ),
          child: Text(_endpointPath),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              Icons.circle,
              size: 10,
              color: _healthy == true ? Colors.green : Colors.redAccent,
            ),
            const SizedBox(width: 8),
            Text(
              _healthy == null
                  ? 'Bağlantı kontrol ediliyor...'
                  : (_healthy! ? 'Bağlantı: Hazır' : 'Bağlantı: Yok'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _voiceCard() {
    final busy = _state == UiState.uploading || _state == UiState.playing;
    final recording =
        _state == UiState.listening || _state == UiState.recording;
    return _card(
      title: 'Ses Girişi ve Dosya İşlemleri',
      children: [
        DropdownButtonFormField<String>(
          initialValue: _s.lehce,
          decoration: const InputDecoration(labelText: 'Lehçe / Bölge'),
          items: const [
            DropdownMenuItem(
              value: 'Karadeniz (Trabzon / Rize)',
              child: Text('Karadeniz (Trabzon / Rize)'),
            ),
            DropdownMenuItem(
                value: 'Otomatik Algıla', child: Text('Otomatik Algıla')),
          ],
          onChanged: recording || busy
              ? null
              : (v) => setState(() => _s.lehce = v ?? _s.lehce),
        ),
        const SizedBox(height: 12),
        SegmentedButton<Direction>(
          segments: const [
            ButtonSegment(
              value: Direction.lehceToStandart,
              label: Text('Lehçe → Standart'),
            ),
            ButtonSegment(
              value: Direction.standartToLehce,
              label: Text('Standart → Lehçe'),
            ),
          ],
          selected: {_s.direction},
          onSelectionChanged: recording || busy
              ? null
              : (v) => setState(() => _s.direction = v.first),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('VAD (otomatik konuşma algılama)'),
          value: _s.vadEnabled,
          onChanged: recording || busy
              ? null
              : (v) => setState(() => _s.vadEnabled = v),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: recording ? Colors.red : null,
              ),
              onPressed: busy ? null : _toggleMic,
              icon: Icon(recording ? Icons.stop : Icons.mic),
              label: Text(recording ? 'Durdur' : 'Kayıt'),
            ),
            OutlinedButton.icon(
              onPressed: recording || busy ? null : _pickFile,
              icon: const Icon(Icons.attach_file),
              label: const Text('Dosya Seç'),
            ),
            OutlinedButton.icon(
              onPressed:
                  _pickedPath == null || recording || busy ? null : _sendPicked,
              icon: const Icon(Icons.send),
              label: const Text('Köprüye Gönder'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text('Durum: ${_stateLabel()}'),
        if (_fileLabel.isNotEmpty) Text('Dosya: $_fileLabel'),
        if (_s.vadEnabled && recording)
          Text(
              "Anlık ses: ${_liveDb?.toStringAsFixed(1) ?? '-'} dB  (eşik: ${_s.vadThresholdDb.round()} dB)"),
      ],
    );
  }

  Widget _outputCard() {
    final r = _result;
    return _card(
      title: 'Model ve Lehçe Çıktısı',
      trailing: null,
      children: [
        if (_error != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child:
                Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ),
        if (r == null && _error == null)
          const Text('Henüz sonuç yok. Kayıt yapıp gönderin.'),
        if (r != null) ...[
          _textBox('Ham Metin (Transcript)', r.rawText),
          const SizedBox(height: 10),
          _textBox('Dönüştürülen Metin (Yanıt)', r.convertedText),
          const SizedBox(height: 8),
          if (!_judged)
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _judgements.add(true);
                    _judged = true;
                  }),
                  icon: const Icon(Icons.check),
                  label: const Text('Doğru'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _judgements.add(false);
                    _judged = true;
                  }),
                  icon: const Icon(Icons.close),
                  label: const Text('Yanlış'),
                ),
              ],
            ),
          const SizedBox(height: 10),
          if (r.preservedEntities.isNotEmpty)
            Wrap(
              spacing: 6,
              children: [
                for (final e in r.preservedEntities) Chip(label: Text(e)),
              ],
            ),
          if (r.status == 'needs_review')
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.orange),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Emin olamadık. Şunu mu dediniz?\n"${r.rawText}"'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: () =>
                            ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Onaylandı')),
                        ),
                        child: const Text('Evet'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => setState(() => _result = null),
                        child: const Text('Tekrar söyle'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (r.status == 'text_only')
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Yalnızca metin (ses üretilmedi).'),
            ),
          if (_s.saveTimings && r.timingsMs.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Teknik detaylar (timings_ms)'),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    r.timingsMs.entries
                        .map((e) => '${e.key}: ${e.value} ms')
                        .join('   |   '),
                  ),
                ),
              ],
            ),
          if (r.audioUrl != null && r.audioUrl!.isNotEmpty) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: recordingOrBusy() ? null : _replay,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Ses yanıtını oynat'),
            ),
          ],
        ],
      ],
    );
  }

  bool recordingOrBusy() =>
      _busy ||
      _state == UiState.listening ||
      _state == UiState.recording ||
      _state == UiState.uploading;

  Widget _textBox(String title, String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              IconButton(
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () => Clipboard.setData(ClipboardData(text: text)),
              ),
            ],
          ),
          Text(text.isEmpty ? '-' : text),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style:
            TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
