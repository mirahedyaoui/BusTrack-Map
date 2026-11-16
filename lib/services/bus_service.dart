import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import '../models/bus_models.dart';

/// Résultat structuré du calcul de l'arrêt le plus proche.
class NearestStopResult {
  final BusStop stop;
  final double distanceMeters;
  final int walkingMinutes;

  const NearestStopResult({
    required this.stop,
    required this.distanceMeters,
    required this.walkingMinutes,
  });
}

/// Service métier autonome pour les calculs géographiques et horaires.
/// Fonctionne 100% hors-ligne sans clé API payante ni appel réseau.
class BusService {
  /// Rayon moyen de la Terre en mètres.
  static const double earthRadiusMeters = 6371000.0;

  /// Vitesse moyenne de marche à pied en mètres par minute (~4.8 km/h).
  static const double walkingSpeedMetersPerMin = 80.0;

  /// Durée forfaitaire estimée en minutes entre deux arrêts consécutifs.
  static const int minutesBetweenStops = 3;

  /// Calcule la distance en mètres entre deux coordonnées GPS
  /// en appliquant la formule trigonométrique de Haversine.
  double calculateDistanceMeters(LatLng p1, LatLng p2) {
    final double lat1Rad = p1.latitude * math.pi / 180.0;
    final double lat2Rad = p2.latitude * math.pi / 180.0;
    final double deltaLat = (p2.latitude - p1.latitude) * math.pi / 180.0;
    final double deltaLng = (p2.longitude - p1.longitude) * math.pi / 180.0;

    final double a = math.sin(deltaLat / 2) * math.sin(deltaLat / 2) +
        math.cos(lat1Rad) *
            math.cos(lat2Rad) *
            math.sin(deltaLng / 2) *
            math.sin(deltaLng / 2);

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  /// Estime le temps de marche à pied en minutes (minimum 1 min si distance > 0).
  int estimateWalkingMinutes(double distanceMeters) {
    if (distanceMeters <= 0) return 0;
    final int minutes = (distanceMeters / walkingSpeedMetersPerMin).ceil();
    return minutes < 1 ? 1 : minutes;
  }

  /// Parcourt tous les arrêts et retourne le plus proche avec distance et temps de marche.
  NearestStopResult? findNearestStop(LatLng userPosition, List<BusStop> allStops) {
    if (allStops.isEmpty) return null;

    BusStop? nearest;
    double minDistance = double.infinity;

    for (final stop in allStops) {
      final double distance = calculateDistanceMeters(userPosition, stop.location);
      if (distance < minDistance) {
        minDistance = distance;
        nearest = stop;
      }
    }

    if (nearest == null) return null;

    return NearestStopResult(
      stop: nearest,
      distanceMeters: minDistance,
      walkingMinutes: estimateWalkingMinutes(minDistance),
    );
  }

  /// Estime le temps d'attente en minutes avant le prochain bus.
  /// Retourne null si le bus est actuellement hors service (cas négatif géré).
  int? estimateNextBusMinutes(BusLine line, DateTime now) {
    if (!line.isServiceActive(now)) {
      return null;
    }

    final int totalMinutesToday = now.hour * 60 + now.minute;
    final int serviceStartMinutes = line.startHour * 60;
    final int minutesSinceStart = totalMinutesToday - serviceStartMinutes;

    if (minutesSinceStart < 0) return null;

    final int remainder = minutesSinceStart % line.frequencyMinutes;
    final int wait = line.frequencyMinutes - remainder;
    return wait == 0 ? line.frequencyMinutes : wait;
  }

  /// Estime une position GPS interpolée pour simuler l'avancement du bus en temps réel.
  LatLng estimateBusPosition(BusLine line, DateTime now) {
    if (line.stops.isEmpty) {
      return const LatLng(0, 0);
    }
    if (line.stops.length == 1) {
      return line.stops.first.location;
    }

    final int totalMinutesToday = now.hour * 60 + now.minute;
    final int seconds = now.second;
    final double currentCycleMinute =
        (totalMinutesToday % line.frequencyMinutes) + (seconds / 60.0);

    // Progression normalisée entre 0.0 et 1.0 le long de la ligne
    final double progress = (currentCycleMinute / line.frequencyMinutes).clamp(0.0, 0.9999);

    final int segmentCount = line.stops.length - 1;
    final double scaledProgress = progress * segmentCount;
    final int currentIndex = scaledProgress.floor();
    final double segmentFraction = scaledProgress - currentIndex;

    final LatLng start = line.stops[currentIndex].location;
    final LatLng end = line.stops[currentIndex + 1].location;

    // Interpolation linéaire entre deux arrêts successifs
    final double lat = start.latitude + (end.latitude - start.latitude) * segmentFraction;
    final double lng = start.longitude + (end.longitude - start.longitude) * segmentFraction;

    return LatLng(lat, lng);
  }

  /// Calcule le temps de trajet estimé entre deux arrêts d'une même ligne.
  /// Retourne -1 si les arrêts sont identiques ou introuvables (cas négatif géré).
  int calculateTripDurationMinutes(BusLine line, BusStop startStop, BusStop endStop) {
    if (startStop.id == endStop.id) {
      return -1;
    }

    final int startIndex = line.stops.indexWhere((s) => s.id == startStop.id);
    final int endIndex = line.stops.indexWhere((s) => s.id == endStop.id);

    if (startIndex == -1 || endIndex == -1) {
      return -1;
    }

    final int stopDiff = (endIndex - startIndex).abs();
    return stopDiff * minutesBetweenStops;
  }
}
