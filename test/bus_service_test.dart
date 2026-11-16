import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:bustrack_map/data/mock_bus_data.dart';
import 'package:bustrack_map/services/bus_service.dart';

void main() {
  late BusService busService;

  setUp(() {
    busService = BusService();
  });

  group('BusService Tests', () {
    test('calculateDistanceMeters retourne une distance positive et cohérente', () {
      final p1 = MockBusStops.stopGareSousse.location;
      final p2 = MockBusStops.stopBabBhar.location;

      final distance = busService.calculateDistanceMeters(p1, p2);

      // La distance réelle entre la Gare de Sousse et Bab Bhar est d'environ 520m
      expect(distance, greaterThan(400));
      expect(distance, lessThan(700));

      // La distance d'un point à lui-même est 0
      expect(busService.calculateDistanceMeters(p1, p1), equals(0.0));
    });

    test('estimateWalkingMinutes calcule le temps de marche avec un minimum de 1 min', () {
      expect(busService.estimateWalkingMinutes(0), equals(0));
      expect(busService.estimateWalkingMinutes(50), equals(1)); // 50m / 80 = 0.625 => ceil = 1
      expect(busService.estimateWalkingMinutes(500), equals(7)); // 500m / 80 = 6.25 => ceil = 7
    });

    test('findNearestStop détecte correctement l\'arrêt le plus proche', () {
      // Coordonnées proches de l'ISSAT Sousse
      const userNearIssat = LatLng(35.8199, 10.5935);
      final stops = getAllUniqueStops();

      final result = busService.findNearestStop(userNearIssat, stops);

      expect(result, isNotNull);
      expect(result!.stop.id, equals(MockBusStops.stopIssat.id));
      expect(result.distanceMeters, lessThan(100)); // moins de 100m
      expect(result.walkingMinutes, equals(1));
    });

    test('estimateNextBusMinutes gère le cas actif et le cas hors service (cas négatif)', () {
      final line12 = mockBusLines.firstWhere((l) => l.number == '12');

      // Cas 1 : En service à 10h15 (amplitude 6h - 21h, fréquence 20 min)
      // (10*60 + 15) - (6*60) = 255 min écoulées. 255 % 20 = 15. Prochain départ dans 20 - 15 = 5 min.
      final activeTime = DateTime(2026, 11, 16, 10, 15);
      final nextMinutes = busService.estimateNextBusMinutes(line12, activeTime);
      expect(nextMinutes, equals(5));

      // Cas 2 : Hors service à 23h30 (après 21h) -> doit retourner null
      final offTime = DateTime(2026, 11, 16, 23, 30);
      final offResult = busService.estimateNextBusMinutes(line12, offTime);
      expect(offResult, isNull);
    });

    test('calculateTripDurationMinutes gère trajet normal et cas négatifs (départ == arrivée)', () {
      final line12 = mockBusLines.firstWhere((l) => l.number == '12');
      final start = MockBusStops.stopGareSousse; // index 0
      final end = MockBusStops.stopIssat; // index 3

      // 3 intervalles d'arrêts * 3 min = 9 min
      final duration = busService.calculateTripDurationMinutes(line12, start, end);
      expect(duration, equals(9));

      // Cas négatif : départ == arrivée -> doit retourner -1
      final sameDuration = busService.calculateTripDurationMinutes(line12, start, start);
      expect(sameDuration, equals(-1));
    });

    test('estimateBusPosition retourne des coordonnées valides sur la ligne', () {
      final line4 = mockBusLines.firstWhere((l) => l.number == '4');
      final now = DateTime(2026, 11, 16, 12, 5, 30);

      final busPos = busService.estimateBusPosition(line4, now);
      expect(busPos.latitude, greaterThan(35.0));
      expect(busPos.longitude, greaterThan(10.0));
    });
  });
}
