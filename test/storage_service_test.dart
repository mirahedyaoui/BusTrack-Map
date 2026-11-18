import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bustrack_map/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StorageService storageService;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    storageService = StorageService();
  });

  group('StorageService Tests (SharedPreferences)', () {
    test('getFavoriteStopIds retourne une liste vide par défaut', () async {
      final list = await storageService.getFavoriteStopIds();
      expect(list, isEmpty);
    });

    test('toggleFavoriteStop ajoute puis retire un arrêt sans doublon', () async {
      const stopId = 's_issat';

      // 1. Premier toggle -> Ajout aux favoris
      final isNowFav = await storageService.toggleFavoriteStop(stopId);
      expect(isNowFav, isTrue);

      final listAfterAdd = await storageService.getFavoriteStopIds();
      expect(listAfterAdd, contains(stopId));
      expect(listAfterAdd.length, equals(1));

      // 2. Deuxième toggle -> Retrait des favoris
      final isNowRemoved = await storageService.toggleFavoriteStop(stopId);
      expect(isNowRemoved, isFalse);

      final listAfterRemove = await storageService.getFavoriteStopIds();
      expect(listAfterRemove, isEmpty);
    });

    test('isFavoriteStop vérifie correctement l\'état d\'une station', () async {
      const stopId = 's_gare';
      expect(await storageService.isFavoriteStop(stopId), isFalse);

      await storageService.toggleFavoriteStop(stopId);
      expect(await storageService.isFavoriteStop(stopId), isTrue);
    });
  });
}
