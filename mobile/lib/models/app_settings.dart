enum Direction { lehceToStandart, standartToLehce }

extension DirectionX on Direction {
  String get label => this == Direction.lehceToStandart
      ? 'Lehçe → Standart TR'
      : 'Standart TR → Lehçe';

  Direction get opposite => this == Direction.lehceToStandart
      ? Direction.standartToLehce
      : Direction.lehceToStandart;
}

class AppSettings {
  bool mockMode;
  String baseUrl;
  String lehce;
  Direction direction;
  int healthTimeoutSec;
  int uploadTimeoutSec;
  int sampleRate;
  bool useWav;
  bool ttsEnabled;
  double ttsVolume;
  bool autoSend;
  bool autoSwitchDirection;
  bool saveTimings;
  bool fallbackToMock;
  bool vadEnabled;
  int silenceMs;
  int maxRecordSec;
  int minSpeechMs;
  double vadThresholdDb;

  AppSettings({
    this.mockMode = false,
    this.baseUrl = 'http://127.0.0.1:8000',
    this.lehce = 'Karadeniz (Trabzon / Rize)',
    this.direction = Direction.lehceToStandart,
    this.healthTimeoutSec = 5,
    this.uploadTimeoutSec = 45,
    this.sampleRate = 16000,
    this.useWav = false,
    this.ttsEnabled = true,
    this.ttsVolume = 0.85,
    this.autoSend = true,
    this.autoSwitchDirection = false,
    this.saveTimings = true,
    this.fallbackToMock = false,
    this.vadEnabled = true,
    this.silenceMs = 1200,
    this.maxRecordSec = 25,
    this.minSpeechMs = 300,
    this.vadThresholdDb = -40,
  });

  AppSettings clone() => AppSettings(
        mockMode: mockMode,
        baseUrl: baseUrl,
        lehce: lehce,
        direction: direction,
        healthTimeoutSec: healthTimeoutSec,
        uploadTimeoutSec: uploadTimeoutSec,
        sampleRate: sampleRate,
        useWav: useWav,
        ttsEnabled: ttsEnabled,
        ttsVolume: ttsVolume,
        autoSend: autoSend,
        autoSwitchDirection: autoSwitchDirection,
        saveTimings: saveTimings,
        fallbackToMock: fallbackToMock,
        vadEnabled: vadEnabled,
        silenceMs: silenceMs,
        maxRecordSec: maxRecordSec,
        minSpeechMs: minSpeechMs,
        vadThresholdDb: vadThresholdDb,
      );
}