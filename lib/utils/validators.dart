/// Formlarda ortak kullanılan doğrulama fonksiyonları.
///
/// Giriş ve kayıt ekranları aynı kuralları kullansın diye burada toplandı.
class Validators {
  Validators._();

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _digitPattern = RegExp(r'\d');

  static String? fullName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Ad soyad boş olamaz';
    if (name.length < 3) return 'Ad soyad en az 3 karakter olmalı';
    return null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'E-posta boş olamaz';
    if (!_emailPattern.hasMatch(email)) return 'Geçerli bir e-posta girin';
    return null;
  }

  static String? password(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Şifre boş olamaz';
    if (password.length < 6) return 'Şifre en az 6 karakter olmalı';
    if (!_digitPattern.hasMatch(password)) {
      return 'Şifre en az bir rakam içermeli';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Şifre tekrarı boş olamaz';
    if (value != password) return 'Şifreler eşleşmiyor';
    return null;
  }

  static String? taskTitle(String? value) {
    final title = value?.trim() ?? '';
    if (title.isEmpty) return 'Başlık boş olamaz';
    if (title.length > 300) return 'Başlık en fazla 300 karakter olabilir';
    return null;
  }

  /// Story point isteğe bağlıdır; boşsa geçerlidir.
  static String? storyPoints(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final points = int.tryParse(text);
    if (points == null) return 'Story point sayı olmalı';
    if (points < 0 || points > 100) {
      return 'Story point 0 ile 100 arasında olmalı';
    }
    return null;
  }

  static String? comment(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Yorum boş olamaz';
    if (text.length > 2000) return 'Yorum en fazla 2000 karakter olabilir';
    return null;
  }
}
