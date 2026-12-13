import 'package:flutter_test/flutter_test.dart';

import 'package:agilehub_mobil/providers/auth_provider.dart';
import 'package:agilehub_mobil/routes/app_router.dart';

void main() {
  late final router = createRouter(AuthProvider());

  /// Adresin eşleştiği son rotanın yolu (yönlendirme kuralları çalışmadan).
  String matchedPath(String location) =>
      router.configuration.findMatch(Uri.parse(location)).fullPath;

  tearDownAll(router.dispose);

  test('"+" adresi görev formunu açar, "new" görev kimliği sanılmaz', () {
    expect(
      matchedPath('/projects/1/task/new'),
      '/projects/:projectId/task/new',
    );
  });

  test('görev detayı ve düzenleme adresleri değişmedi', () {
    expect(
      matchedPath('/projects/1/task/42'),
      '/projects/:projectId/task/:taskId',
    );
    expect(
      matchedPath('/projects/1/task/42/edit'),
      '/projects/:projectId/task/:taskId/edit',
    );
  });

  test('"Tüm görevler" adresi proje görevleri ekranını açar', () {
    expect(matchedPath('/projects/1/tasks'), '/projects/:projectId/tasks');
  });

  test('sprint özeti adresi sprintId sorgu parametresiyle de eşleşir', () {
    expect(
      matchedPath('/projects/1/sprint-summary'),
      '/projects/:projectId/sprint-summary',
    );
    expect(
      matchedPath('/projects/1/sprint-summary?sprintId=5'),
      '/projects/:projectId/sprint-summary',
    );
  });
}
