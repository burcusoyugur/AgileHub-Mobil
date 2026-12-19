import 'dart:convert';

/// Bütün ekranlarda aynı durum için aynı cümle görünsün diye hata mesajları
/// tek yerde tutulur. Ekrana özgü mesajlar ("Görev bulunamadı" vb.) servislerde
/// kalır.
abstract final class ErrorMessages {
  /// İnternet yok ya da sunucu kapalı.
  static const connection =
      'Sunucuya ulaşılamıyor. İnternet bağlantını ve sunucuyu kontrol et.';

  /// Sunucu 10 saniye içinde yanıt vermedi.
  static const timeout =
      'Sunucu zamanında yanıt vermedi. Bağlantını kontrol edip tekrar dene.';

  /// 401: token yok, bozuk ya da süresi dolmuş.
  static const sessionExpired =
      'Oturumun süresi doldu, lütfen tekrar giriş yap';

  /// 403: kullanıcı projenin üyesi değil ya da işlem yetkisi yok.
  static const forbidden = 'Bu kayda erişim yetkin yok';

  /// 404: servis daha özel bir mesaj vermediyse.
  static const notFound = 'Kayıt bulunamadı, silinmiş olabilir';

  /// 400: sunucu nedenini söylemediyse.
  static const invalid = 'Gönderilen bilgiler geçersiz';

  /// 400: sunucu isteği hiç okuyamadı (bozuk JSON, yanlış tür vb.).
  static const unreadable = 'Gönderilen bilgiler okunamadı.';

  /// 409.
  static const conflict = 'Bu kayıt zaten var';

  /// 500 ve üstü.
  static const server = 'Sunucuda bir hata oluştu, lütfen tekrar dene';

  /// Başka her durum.
  static const unexpected = 'Beklenmeyen bir hata oluştu';
}

/// Proje, sprint ve görev servislerinin fırlattığı hata.
///
/// [message] ekranda doğrudan gösterilecek Türkçe metindir. [statusCode]
/// API'den gelen HTTP kodudur; sunucuya hiç ulaşılamadıysa `null` olur.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  bool get isNotFound => statusCode == 404;
  bool get isForbidden => statusCode == 403;
  bool get isUnauthorized => statusCode == 401;

  /// Gönderilen bilgi sunucunun kurallarına uymadı (400).
  bool get isValidation => statusCode == 400;

  /// Aynı kayıt zaten var (409).
  bool get isConflict => statusCode == 409;

  /// Sunucunun kendi kodunda bir hata oluştu (500 ve üstü).
  bool get isServerError => statusCode != null && statusCode! >= 500;

  /// Sunucuya hiç ulaşılamadı: internet yok, sunucu kapalı ya da zaman aşımı.
  bool get isConnectionError => statusCode == null;

  @override
  String toString() => message;
}

/// ASP.NET'in Türkçeleştirilmemiş, kullanıcıya gösterilmemesi gereken
/// mesajlarında geçen parçalar (küçük harfle).
const _technicalPatterns = [
  'the json value could not be converted',
  'field is required',
  'one or more validation errors',
  'is invalid after a value',
  'is an invalid start of a value',
  'linenumber',
  'bytepositioninline',
  'path: \$',
  'agilehub.',
  'system.',
];

/// Mesaj İngilizce/teknik bir çerçeve metni mi?
bool _isTechnical(String message) {
  final lower = message.toLowerCase();
  return _technicalPatterns.any(lower.contains);
}

/// Sunucunun isteği hiç okuyamadığını gösteren `errors` anahtarı mı?
/// `$`, `$.baslik` gibi JSON yolları ve model bağlamadaki `istek` parametresi.
bool _isUnreadableKey(Object? key) {
  if (key is! String) return false;
  return key.startsWith(r'$') || key.toLowerCase() == 'istek';
}

/// API'nin hata gövdesinden (ProblemDetails) ekranda gösterilecek mesajı çıkarır.
///
/// Sıra: önce `detail` (ör. "Başlık zorunludur."), yoksa `errors` içindeki ilk
/// Türkçe mesaj (ör. "Geçerli bir e-posta adresi gir."). Sunucu isteği hiç
/// okuyamadıysa (İngilizce kalıp, `$` ya da `istek` anahtarı) iç tip adları
/// gösterilmesin diye [ErrorMessages.unreadable] döner. Kullanılabilir mesaj
/// yoksa ya da gövde JSON değilse `null` döner; çağıran kendi varsayılan
/// mesajını kullanır. `title` kullanılmaz: doğrulama hatalarında İngilizce gelir.
String? problemMessage(List<int> bodyBytes) {
  if (bodyBytes.isEmpty) return null;

  final Object? body;
  try {
    body = jsonDecode(utf8.decode(bodyBytes, allowMalformed: true));
  } on FormatException {
    // HTML hata sayfası, boş metin vb. Uygulama çökmesin, varsayılan mesaj kullanılsın.
    return null;
  }
  if (body is! Map<String, dynamic>) return null;

  var unreadable = false;

  final detail = body['detail'];
  if (detail is String && detail.trim().isNotEmpty) {
    if (!_isTechnical(detail)) return detail.trim();
    unreadable = true;
  }

  final errors = body['errors'];
  if (errors is Map) {
    for (final entry in errors.entries) {
      if (_isUnreadableKey(entry.key)) {
        unreadable = true;
        continue;
      }
      final value = entry.value;
      final messages = value is List ? value : [value];
      for (final item in messages) {
        if (item is! String || item.trim().isEmpty) continue;
        if (_isTechnical(item)) {
          unreadable = true;
          continue;
        }
        return item.trim();
      }
    }
  }
  return unreadable ? ErrorMessages.unreadable : null;
}
