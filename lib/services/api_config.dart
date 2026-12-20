import 'dart:io';

/// Ortak API'ye bağlantı ayarları.
class ApiConfig {
  ApiConfig._();

  static const int port = int.fromEnvironment('API_PORT', defaultValue: 5203);

  /// API 4. haftada hazır olana kadar sahte servis kullanılır. Gerçek API
  /// için: flutter run --dart-define=USE_MOCK_AUTH=false
  static const bool useMockAuth = bool.fromEnvironment(
    'USE_MOCK_AUTH',
    defaultValue: true,
  );

  /// Proje ve sprint verileri için de 4. haftaya kadar sahte servis
  /// kullanılır. Gerçek API için: flutter run --dart-define=USE_MOCK_DATA=false
  static const bool useMockData = bool.fromEnvironment(
    'USE_MOCK_DATA',
    defaultValue: true,
  );

  /// Sunucunun adresi (bilgisayarın IP'si). Gerçek telefondan bağlanmak için:
  /// flutter run --dart-define=API_HOST=192.168.1.20
  /// Verilmezse emülatör/masaüstü varsayılanı kullanılır (aşağıya bak).
  static const String host = String.fromEnvironment('API_HOST');

  /// `API_HOST` verilmişse onu, yoksa Android emülatöründe 10.0.2.2'yi (emülatörde
  /// bilgisayarın localhost adresi budur), diğer platformlarda localhost'u kullanır.
  static String get baseUrl =>
      buildBaseUrl(host: host, port: port, isAndroid: Platform.isAndroid);

  /// Adresi kurar; platform ve ortam değişkenlerinden bağımsız olduğu için
  /// testlenebilir.
  static String buildBaseUrl({
    required String host,
    required int port,
    required bool isAndroid,
  }) {
    final name = host.trim();
    if (name.isNotEmpty) return 'http://$name:$port';
    return isAndroid ? 'http://10.0.2.2:$port' : 'http://localhost:$port';
  }
}
