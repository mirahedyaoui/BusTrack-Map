import 'package:latlong2/latlong.dart';

/// Représente un arrêt physique de bus avec ses coordonnées géographiques.
class BusStop {
  final String id;
  final String name;
  final LatLng location;
  final String zone;

  const BusStop({
    required this.id,
    required this.name,
    required this.location,
    required this.zone,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BusStop && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'BusStop($id, $name, $location, $zone)';
}

/// Représente une ligne de bus avec son itinéraire ordonné d'arrêts et ses caractéristiques.
class BusLine {
  final String id;
  final String number;
  final String name;
  final List<BusStop> stops;
  final int frequencyMinutes;
  final int startHour;
  final int endHour;
  final double ticketPrice;

  const BusLine({
    required this.id,
    required this.number,
    required this.name,
    required this.stops,
    required this.frequencyMinutes,
    required this.startHour,
    required this.endHour,
    required this.ticketPrice,
  });

  /// Liste des points LatLng ordonnés le long de la ligne (utile pour Polyline).
  List<LatLng> get routePoints => stops.map((s) => s.location).toList();

  /// Indique si la ligne est actuellement en service selon l'heure fournie.
  bool isServiceActive(DateTime time) {
    return time.hour >= startHour && time.hour < endHour;
  }

  @override
  String toString() => 'BusLine($number: $name)';
}
