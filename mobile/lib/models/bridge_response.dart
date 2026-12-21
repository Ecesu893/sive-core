class BridgeResponse {
  final String direction;
  final String rawText;
  final String convertedText;
  final String? audioUrl;
  final List<String> preservedEntities;
  final Map<String, int> timingsMs;
  final String status;

  BridgeResponse({
    required this.direction,
    required this.rawText,
    required this.convertedText,
    required this.audioUrl,
    required this.preservedEntities,
    required this.timingsMs,
    required this.status,
  });

  factory BridgeResponse.fromJson(Map<String, dynamic> json) {
    final timings = <String, int>{};
    final rawTimings = json['timings_ms'];
    if (rawTimings is Map) {
      rawTimings.forEach((k, v) {
        if (v is num) timings[k.toString()] = v.round();
      });
    }
    final entities = json['preserved_entities'];
    return BridgeResponse(
      direction: (json['direction'] ?? '').toString(),
      rawText: (json['raw_text'] ?? '').toString(),
      convertedText: (json['converted_text'] ?? '').toString(),
      audioUrl: json['audio_url']?.toString(),
      preservedEntities: entities is List
          ? entities.map((e) => e.toString()).toList()
          : <String>[],
      timingsMs: timings,
      status: (json['status'] ?? 'ok').toString(),
    );
  }
}

class ApiException implements Exception {
  final String code;
  final String message;
  ApiException(this.code, this.message);

  @override
  String toString() => '$code: $message';
}