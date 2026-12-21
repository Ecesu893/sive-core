import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../models/app_settings.dart';

class AudioService {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  Future<bool> hasMicPermission() => _recorder.hasPermission();

  Future<void> start(AppSettings s) async {
    final dir = await getTemporaryDirectory();
    final ext = s.useWav ? 'wav' : 'm4a';
    final path = '${dir.path}/rec_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _recorder.start(
      RecordConfig(
        encoder: s.useWav ? AudioEncoder.wav : AudioEncoder.aacLc,
        sampleRate: s.sampleRate,
        numChannels: 1,
      ),
      path: path,
    );
  }

  Future<String?> stop() => _recorder.stop();

  Stream<double> amplitudeStream() => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 100))
      .map((a) => a.current);

  Future<void> play(String url, double volume) async {
    await _player.setVolume(volume);
    await _player.setUrl(url);
    await _player.play();
  }

  Future<void> stopPlayback() => _player.stop();

  Future<String?> pickAudioFile() async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
        if (files.isEmpty) return null;
    return files.single.path;
  }

  Future<void> dispose() async {
    await _recorder.dispose();
    await _player.dispose();
  }
}