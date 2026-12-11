import '../models/burndown.dart';
import '../models/sprint.dart';
import '../models/sprint_summary.dart';

/// Sprintleri getiren servis. Hata durumunda `ApiException` fırlatılır.
abstract class SprintService {
  /// Projenin tüm sprintleri, başlangıç tarihi en yeni olan önce.
  Future<List<Sprint>> getSprints(int projectId);

  /// Sprint yoksa ya da kullanıcı projenin üyesi değilse `ApiException`
  /// fırlatır.
  Future<Sprint> getSprint(int id);

  /// Sprintin burndown verisi: başlangıçtan bitişe her gün için ideal ve
  /// kalan story point. Kalan, bugünden sonraki günlerde ve planlanan
  /// sprintte `null`. Sprint yoksa `'Sprint bulunamadı'` (404).
  Future<Burndown> getBurndown(int sprintId);

  /// Sprintin ilerleme özeti: kartlardaki sayılar, duruma ve kişiye göre
  /// dağılım. Sprint yoksa `'Sprint bulunamadı'` (404).
  Future<SprintSummary> getSummary(int sprintId);
}
