import 'package:latlong2/latlong.dart';
import '../models/bus_models.dart';

/// Définition statique des arrêts physiques avec des coordonnées GPS réelles de Sousse.
class MockBusStops {
  static const stopGareSousse = BusStop(
    id: 's_gare',
    name: 'Gare Sousse Ville',
    location: LatLng(35.8288, 10.6411),
    zone: 'Sousse Centre',
  );

  static const stopBabBhar = BusStop(
    id: 's_babbhar',
    name: 'Bab Bhar (Place des Martyrs)',
    location: LatLng(35.8256, 10.6369),
    zone: 'Sousse Médina',
  );

  static const stopFarhatHached = BusStop(
    id: 's_hached',
    name: 'Hôpital Farhat Hached',
    location: LatLng(35.8340, 10.6270),
    zone: 'Sousse Centre',
  );

  static const stopMohamedV = BusStop(
    id: 's_mohamed_v',
    name: 'Avenue Mohamed V',
    location: LatLng(35.8240, 10.6210),
    zone: 'Sousse Ouest',
  );

  static const stopIssat = BusStop(
    id: 's_issat',
    name: 'ISSAT Sousse (Cité Ibn Khaldoun)',
    location: LatLng(35.8197, 10.5932),
    zone: 'Taffala',
  );

  static const stopSahloulHopital = BusStop(
    id: 's_sahloul_hopital',
    name: 'CHU Sahloul',
    location: LatLng(35.8368, 10.5960),
    zone: 'Sahloul',
  );

  static const stopSahloulFac = BusStop(
    id: 's_sahloul_fac',
    name: 'Faculté de Médecine Sahloul',
    location: LatLng(35.8415, 10.5930),
    zone: 'Sahloul',
  );

  static const stopKhezama = BusStop(
    id: 's_khezama',
    name: 'Khézama Est',
    location: LatLng(35.8520, 10.6210),
    zone: 'Khézama',
  );

  static const stopHammamSoussePlage = BusStop(
    id: 's_hammam_plage',
    name: 'Hammam Sousse Plage',
    location: LatLng(35.8610, 10.6050),
    zone: 'Hammam Sousse',
  );

  static const stopHammamSousseCentre = BusStop(
    id: 's_hammam_centre',
    name: 'Hammam Sousse Centre',
    location: LatLng(35.8580, 10.5940),
    zone: 'Hammam Sousse',
  );

  static const stopKalaaKebira = BusStop(
    id: 's_kalaa',
    name: 'Kalâa Kébira Centre',
    location: LatLng(35.8690, 10.5350),
    zone: 'Kalâa Kébira',
  );
}

/// Liste réaliste de 3 lignes de bus majeures à Sousse avec arrêts partagés.
final List<BusLine> mockBusLines = [
  // Ligne 12 : Gare Sousse -> Bab Bhar -> Mohamed V -> ISSAT Sousse -> Kalâa Kébira
  BusLine(
    id: 'line_12',
    number: '12',
    name: 'Gare Sousse - ISSAT - Kalâa Kébira',
    stops: [
      MockBusStops.stopGareSousse,
      MockBusStops.stopBabBhar,
      MockBusStops.stopMohamedV,
      MockBusStops.stopIssat,
      MockBusStops.stopKalaaKebira,
    ],
    frequencyMinutes: 20,
    startHour: 6,
    endHour: 21,
    ticketPrice: 0.950,
  ),

  // Ligne 4 : Bab Bhar -> Farhat Hached -> CHU Sahloul -> Faculté de Médecine
  BusLine(
    id: 'line_4',
    number: '4',
    name: 'Bab Bhar - Sahloul Hôpital',
    stops: [
      MockBusStops.stopBabBhar,
      MockBusStops.stopFarhatHached,
      MockBusStops.stopSahloulHopital,
      MockBusStops.stopSahloulFac,
    ],
    frequencyMinutes: 15,
    startHour: 6,
    endHour: 22,
    ticketPrice: 0.750,
  ),

  // Ligne 8 : Gare Sousse -> Bab Bhar -> Farhat Hached -> Khézama -> Hammam Sousse
  BusLine(
    id: 'line_8',
    number: '8',
    name: 'Sousse Centre - Hammam Sousse',
    stops: [
      MockBusStops.stopGareSousse,
      MockBusStops.stopBabBhar,
      MockBusStops.stopFarhatHached,
      MockBusStops.stopKhezama,
      MockBusStops.stopHammamSoussePlage,
      MockBusStops.stopHammamSousseCentre,
    ],
    frequencyMinutes: 12,
    startHour: 5,
    endHour: 23,
    ticketPrice: 0.850,
  ),
];

/// Retourne tous les arrêts uniques sans doublons.
List<BusStop> getAllUniqueStops() {
  final Map<String, BusStop> uniqueMap = {};
  for (final line in mockBusLines) {
    for (final stop in line.stops) {
      uniqueMap[stop.id] = stop;
    }
  }
  return uniqueMap.values.toList();
}
