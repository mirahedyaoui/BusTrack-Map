import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/bus_models.dart';
import '../services/bus_service.dart';
import '../services/storage_service.dart';
import 'trip_planner_screen.dart';

/// Écran Vue 2 : Visualisation détaillée d'une ligne de bus.
/// Reçoit l'objet [line] passé en argument depuis l'écran précédent.
class LineDetailScreen extends StatefulWidget {
  final BusLine line;

  const LineDetailScreen({super.key, required this.line});

  @override
  State<LineDetailScreen> createState() => _LineDetailScreenState();
}

class _LineDetailScreenState extends State<LineDetailScreen> {
  final MapController _mapController = MapController();
  final BusService _busService = BusService();
  final StorageService _storageService = StorageService();

  late DateTime _currentTime;
  late LatLng _busPosition;
  int? _nextBusMinutes;
  Set<String> _favoriteStopIds = {};

  @override
  void initState() {
    super.initState();
    _currentTime = DateTime.now();
    _busPosition = _busService.estimateBusPosition(widget.line, _currentTime);
    _nextBusMinutes = _busService.estimateNextBusMinutes(widget.line, _currentTime);
    _loadFavorites();
  }

  /// Charge les favoris depuis SharedPreferences
  Future<void> _loadFavorites() async {
    final ids = await _storageService.getFavoriteStopIds();
    if (mounted) {
      setState(() => _favoriteStopIds = ids.toSet());
    }
  }

  /// Bascule l'état favori d'un arrêt avec notification visuelle
  Future<void> _toggleFavorite(BusStop stop) async {
    final isNowFav = await _storageService.toggleFavoriteStop(stop.id);
    await _loadFavorites();

    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isNowFav
                ? 'Station "${stop.name}" ajoutée aux favoris'
                : 'Station "${stop.name}" retirée des favoris',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// Recalcule la position virtuelle du bus et le prochain passage en fonction de l'heure courante.
  void _refreshPosition() {
    final now = DateTime.now();
    final newPos = _busService.estimateBusPosition(widget.line, now);
    final nextMinutes = _busService.estimateNextBusMinutes(widget.line, now);

    setState(() {
      _currentTime = now;
      _busPosition = newPos;
      _nextBusMinutes = nextMinutes;
    });

    // Recentrer la carte sur le bus mis à jour
    _mapController.move(newPos, _mapController.camera.zoom);

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Position du bus actualisée à ${_formatTime(now)}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Calcule le barycentre géographique pour centrer la carte sur la ligne
  LatLng _computeLineCenter() {
    if (widget.line.stops.isEmpty) {
      return const LatLng(35.8256, 10.6084);
    }
    double totalLat = 0.0;
    double totalLng = 0.0;
    for (final stop in widget.line.stops) {
      totalLat += stop.location.latitude;
      totalLng += stop.location.longitude;
    }
    return LatLng(
      totalLat / widget.line.stops.length,
      totalLng / widget.line.stops.length,
    );
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isServiceActive = _nextBusMinutes != null;
    final LatLng center = _computeLineCenter();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Ligne ${widget.line.number} - Détails',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF1565C0),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Calculer un trajet sur cette ligne (Vue 3)',
            icon: const Icon(Icons.alt_route_rounded, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TripPlannerScreen(initialLine: widget.line),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Actualiser la position du bus',
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _refreshPosition,
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Partie haute : Carte interactive avec tracé (Polyline) et bus virtuel
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.42,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: 13.0,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.bustrack_map',
                    ),
                    // Tracé complet de la ligne de bus
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: widget.line.routePoints,
                          strokeWidth: 5.0,
                          color: const Color(0xFF1565C0),
                          borderColor: Colors.white,
                          borderStrokeWidth: 2.0,
                        ),
                      ],
                    ),
                    // Arrêts ordonnés + Bus virtuel
                    MarkerLayer(
                      markers: [
                        // Marqueurs de chaque arrêt numéroté
                        ...widget.line.stops.asMap().entries.map((entry) {
                          final int index = entry.key + 1;
                          final BusStop stop = entry.value;

                          return Marker(
                            point: stop.location,
                            width: 34,
                            height: 34,
                            child: GestureDetector(
                              onTap: () {
                                _mapController.move(stop.location, 15.0);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Arrêt $index : ${stop.name} (${stop.zone})'),
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFF1565C0),
                                    width: 2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 3,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '$index',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1565C0),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),

                        // Marqueur distinct pour la position simulée du bus
                        Marker(
                          point: _busPosition,
                          width: 52,
                          height: 52,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF2E7D32), // Vert émeraude
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black38,
                                  blurRadius: 6,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.directions_bus_filled_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                // Bouton pour recentrer sur le bus
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'fab_bus_center',
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF2E7D32),
                    tooltip: 'Centrer sur le bus',
                    onPressed: () => _mapController.move(_busPosition, 14.5),
                    child: const Icon(Icons.directions_bus),
                  ),
                ),
              ],
            ),
          ),

          // 2. Partie basse : Fiche descriptive et liste ordonnée des arrêts
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Fiche récapitulative de la ligne
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1565C0),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Ligne ${widget.line.number}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                widget.line.name,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            _buildInfoChip(
                              Icons.schedule,
                              'Amplitude',
                              '${widget.line.startHour}h00 - ${widget.line.endHour}h00',
                            ),
                            _buildInfoChip(
                              Icons.timelapse,
                              'Fréquence',
                              'Toutes les ${widget.line.frequencyMinutes} min',
                            ),
                            _buildInfoChip(
                              Icons.payments_outlined,
                              'Tarif ticket',
                              '${widget.line.ticketPrice.toStringAsFixed(3)} TND',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Indicateur prochain bus
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: isServiceActive ? Colors.green.shade50 : Colors.red.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isServiceActive
                                  ? Colors.green.shade300
                                  : Colors.red.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isServiceActive ? Icons.check_circle_outline : Icons.cancel_outlined,
                                color: isServiceActive ? Colors.green.shade800 : Colors.red.shade800,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isServiceActive
                                      ? 'Prochain bus estimé dans $_nextBusMinutes min'
                                      : 'Ligne hors service actuellement (fermeture ${widget.line.endHour}h)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: isServiceActive
                                        ? Colors.green.shade900
                                        : Colors.red.shade900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // Titre et bouton actualiser
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Arrêts desservis (${widget.line.stops.length})',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _refreshPosition,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Actualiser'),
                    ),
                  ],
                ),

                const SizedBox(height: 6),

                // Liste ordonnée chronologique des arrêts
                ...widget.line.stops.asMap().entries.map((entry) {
                  final int index = entry.key + 1;
                  final BusStop stop = entry.value;
                  final bool isFirst = entry.key == 0;
                  final bool isLast = entry.key == widget.line.stops.length - 1;

                  return InkWell(
                    onTap: () => _mapController.move(stop.location, 15.0),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Indicateur visuel d'étape (Timeline)
                          Column(
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: isFirst
                                      ? Colors.green
                                      : isLast
                                          ? Colors.red
                                          : const Color(0xFF1565C0),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '$index',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stop.name,
                                  style: TextStyle(
                                    fontWeight: (isFirst || isLast)
                                        ? FontWeight.bold
                                        : FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  'Zone : ${stop.zone} ${isFirst ? "(Départ)" : isLast ? "(Terminus)" : ""}',
                                  style: const TextStyle(color: Colors.grey, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              _favoriteStopIds.contains(stop.id)
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              size: 20,
                              color: _favoriteStopIds.contains(stop.id)
                                  ? Colors.red
                                  : Colors.grey.shade400,
                            ),
                            tooltip: 'Favori',
                            onPressed: () => _toggleFavorite(stop),
                          ),
                          const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF1565C0)),
        const SizedBox(width: 4),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
            Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ],
    );
  }
}
