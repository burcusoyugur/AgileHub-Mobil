import 'package:agilehub_mobil/services/api_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiConfig.buildBaseUrl', () {
    test('API_HOST verilmezse Android emülatörü 10.0.2.2 kullanır', () {
      expect(
        ApiConfig.buildBaseUrl(host: '', port: 5203, isAndroid: true),
        'http://10.0.2.2:5203',
      );
    });

    test('API_HOST verilmezse diğer platformlar localhost kullanır', () {
      expect(
        ApiConfig.buildBaseUrl(host: '', port: 5203, isAndroid: false),
        'http://localhost:5203',
      );
    });

    test('API_HOST verilirse platformdan bağımsız o kullanılır', () {
      expect(
        ApiConfig.buildBaseUrl(
          host: '192.168.1.20',
          port: 5203,
          isAndroid: true,
        ),
        'http://192.168.1.20:5203',
      );
      expect(
        ApiConfig.buildBaseUrl(
          host: '192.168.1.20',
          port: 5203,
          isAndroid: false,
        ),
        'http://192.168.1.20:5203',
      );
    });

    test('API_HOST etrafındaki boşluklar yok sayılır, API_PORT uygulanır', () {
      expect(
        ApiConfig.buildBaseUrl(
          host: ' 192.168.1.20 ',
          port: 8080,
          isAndroid: true,
        ),
        'http://192.168.1.20:8080',
      );
    });
  });
}
