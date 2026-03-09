import 'package:flutter_test/flutter_test.dart';
import 'package:app/websocket_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WebSocketService URL Encoding Tests', () {
    late WebSocketService service;

    setUp(() {
      service = WebSocketService();
    });

    test('should append query parameters to base URL correctly', () {
      final baseUrl = 'wss://example.com/dev';
      final params = [
        MapEntry('userId', '123'),
        MapEntry('token', 'abc'),
      ];

      final resultUrl = service.buildUrl(baseUrl, params);
      expect(resultUrl, 'wss://example.com/dev?userId=123&token=abc');
    });

    test('should return base URL if parameters list is empty', () {
      final baseUrl = 'wss://example.com/dev';
      final params = <MapEntry<String, String>>[];

      final resultUrl = service.buildUrl(baseUrl, params);
      expect(resultUrl, 'wss://example.com/dev');
    });

    test('should not append parameters with empty keys', () {
      final baseUrl = 'wss://example.com/dev';
      final params = [
        MapEntry('', 'value'),
        MapEntry(' ', 'anotherValue'),
        MapEntry('userId', '123'),
      ];

      final resultUrl = service.buildUrl(baseUrl, params);
      expect(resultUrl, 'wss://example.com/dev?userId=123');
    });

    test('should trim spaces around keys and values', () {
      final baseUrl = 'wss://example.com/dev';
      final params = [
        MapEntry(' userId ', ' 123 '),
        MapEntry(' token', 'abc '),
      ];

      final resultUrl = service.buildUrl(baseUrl, params);
      expect(resultUrl, 'wss://example.com/dev?userId=123&token=abc');
    });

    test('should encode special characters properly', () {
      final baseUrl = 'wss://example.com/dev';
      final params = [
        MapEntry('specialKey', 'value with spaces & symbols'),
      ];

      final resultUrl = service.buildUrl(baseUrl, params);
      // The `Uri` class handles encoding standard URL rules properly.
      expect(resultUrl, 'wss://example.com/dev?specialKey=value+with+spaces+%26+symbols');
    });

    test('should handle existing query parameters in base URL', () {
      final baseUrl = 'wss://example.com/dev?existing=param';
      final params = [
        MapEntry('userId', '123'),
      ];

      final resultUrl = service.buildUrl(baseUrl, params);
      expect(resultUrl, 'wss://example.com/dev?existing=param&userId=123');
    });
  });
}
