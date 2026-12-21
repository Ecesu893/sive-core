import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/app_settings.dart';
import '../models/bridge_response.dart';

class ApiService {
  final AppSettings settings;
  ApiService(this.settings);

  static const healthPath = '/api/health';
  static const customerToOperatorPath = '/api/customer-to-operator';
  static const operatorToCustomerPath = '/api/operator-to-customer';

  String get _base => settings.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  String absoluteUrl(String u) => u.startsWith('http') ? u : '$_base$u';

  String _pathFor(Direction d) =>
      d == Direction.lehceToStandart ? customerToOperatorPath : operatorToCustomerPath;

  Future<bool> checkHealth() async {
    if (settings.mockMode) return true;
    try {
      final res = await http
          .get(Uri.parse('$_base$healthPath'))
          .timeout(Duration(seconds: settings.healthTimeoutSec));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<BridgeResponse> send({
    required String filePath,
    required Direction direction,
  }) async {
    if (settings.mockMode) {
      await Future.delayed(const Duration(milliseconds: 600));
      return _mockResponse(direction);
    }
    try {
      return await _post(_pathFor(direction), filePath)
          .timeout(Duration(seconds: settings.uploadTimeoutSec));
    } on ApiException {
      rethrow;
    } catch (e) {
      if (settings.fallbackToMock) return _mockResponse(direction);
      if (e is TimeoutException) {
        throw ApiException('TIMEOUT', 'Ses yükleme zaman aşımına uğradı');
      }
      throw ApiException('NETWORK', 'Sunucuya ulaşılamadı: $_base');
    }
  }

  Future<BridgeResponse> _post(String path, String filePath) async {
    final req = http.MultipartRequest('POST', Uri.parse('$_base$path'));
    req.files.add(await http.MultipartFile.fromPath('audio', filePath));
    final streamed = await req.send();
    final body = await streamed.stream.bytesToString();
    final Map<String, dynamic> json =
        body.isEmpty ? <String, dynamic>{} : jsonDecode(body) as Map<String, dynamic>;

    if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
      return BridgeResponse.fromJson(json);
    }
    throw ApiException(
      (json['error_code'] ?? 'HTTP_${streamed.statusCode}').toString(),
      (json['message'] ?? 'Sunucu hatası').toString(),
    );
  }

  BridgeResponse _mockResponse(Direction d) {
    final toStd = d == Direction.lehceToStandart;
    return BridgeResponse(
      direction: toStd ? 'customer_to_operator' : 'operator_to_customer',
      rawText: toStd ? 'kargom ne zaman gelir' : 'Kargonuz ne zaman teslim edilir?',
      convertedText: toStd ? 'Kargonuz ne zaman teslim edilir?' : 'kargom ne zaman gelir',
      audioUrl: null,
      preservedEntities: const ['kargo'],
      timingsMs: const {'audio_prep': 10, 'asr': 120, 'llm': 300, 'tts': 0, 'total': 430},
      status: 'text_only',
    );
  }
}