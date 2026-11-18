import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../data/mock_bus_data.dart';
import '../models/bus_models.dart';
import '../services/bus_service.dart';
import '../services/storage_service.dart';
import 'line_detail_screen.dart';
import 'trip_planner_screen.dart';

/// Écran principal Vue 1 : Carte interactive, géolocalisation et arrêt le plus proche.
class HomeMapScreen extends StatefulWidget {
  const HomeMapScreen({super.key});

  @override
  State<HomeMapScreen> createState() => _HomeMapScreenState();
}

class _HomeMapScreenState extends State<HomeMapScreen> {
  final MapController _mapController = MapController();
  final BusService _busService = BusService();
  final StorageService _storageService = StorageService();

  // Coordonnées par défaut au centre de Sousse
  static const LatLng _defaultCenterSousse = LatLng(35.8256, 10.6084);

  final List<BusStop> _allStops = getAllUniqueStops();
  final List<BusLine> _allLines = mockBusLines;

  LatLng? _userLocation;
  bool _isManualLocation = false;
  bool _isLoadingGps = false;
  String? _gpsErrorMessage;
  NearestStopResult? _nearestStopResult;
  Set<String> _favoriteStopIds = {};

  @override
  void initState() {
    super.initState();
    // Tentative de localisation GPS automatique au démarrage
    _initUserLocation();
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

  /// Initialise la position de l'utilisateur via le capteur GPS.
  Future<void> _initUserLocation() async {
    setState(() {
      _isLoadingGps = true;
      _gpsErrorMessage = null;
    });

    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() {
          _isLoadingGps = false;
          _gpsErrorMessage =
              'Service GPS désactivé. Touchez la carte pour définir votre position manuellement.';
        });
        _setDefaultFallbackLocation();
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (!mounted) return;
          setState(() {
            _isLoadingGps = false;
            _gpsErrorMessage =
                'Permission GPS refusée. Touchez la carte pour vous positionner manuellement.';
          });
          _setDefaultFallbackLocation();
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _isLoadingGps = false;
          _gpsErrorMessage =
              'Permission GPS refusée définitivement. Touchez la carte pour placer votre position.';
        });
        _setDefaultFallbackLocation();
        return;
      }

      // Permission accordée : récupération de la position réelle
      final Position pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );

      final LatLng gpsLatLng = LatLng(pos.latitude, pos.longitude);
      _updateUserPosition(gpsLatLng, isManual: false);
    } catch (_) {
      // Cas négatif M5 : repli propre sans crash
      if (!mounted) return;
      setState(() {
        _isLoadingGps = false;
        _gpsErrorMessage =
            'Signal GPS indisponible. Touchez n\'importe quel endroit de la carte pour vous placer.';
      });
      _setDefaultFallbackLocation();
    }
  }

  /// Position par défaut à Sousse si le GPS est inaccessible
  void _setDefaultFallbackLocation() {
    if (_userLocation == null) {
      _updateUserPosition(_defaultCenterSousse, isManual: true);
    }
  }

  /// Met à jour la position utilisateur et recalcule l'arrêt le plus proche.
  void _updateUserPosition(LatLng newPos, {required bool isManual}) {
    final nearest = _busService.findNearestStop(newPos, _allStops);

    if (!mounted) return;
    setState(() {
      _userLocation = newPos;
      _isManualLocation = isManual;
      _isLoadingGps = false;
      _nearestStopResult = nearest;
      if (isManual) {
        _gpsErrorMessage = null; // L'utilisateur a résolu la position manuellement
      }
    });

    try {
      _mapController.move(newPos, 14.5);
    } catch (_) {
      // Carte pas encore entièrement dessinée lors du premier cycle
    }
  }

  /// Recentrage animé sur la position courante
  void _recenterOnUser() {
    if (_userLocation != null) {
      _mapController.move(_userLocation!, 15.0);
    } else {
      _initUserLocation();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.directions_bus_rounded, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'BusTrack Map',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1565C0), // Bleu transport
        elevation: 2,
        actions: [
          IconButton(
            tooltip: 'Planificateur d\'itinéraire (Vue 3)',
            icon: const Icon(Icons.alt_route_rounded, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TripPlannerScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Recentrer sur Sousse',
            icon: const Icon(Icons.location_city, color: Colors.white),
            onPressed: () => _mapController.move(_defaultCenterSousse, 13.5),
          ),
        ],
      ),
      body: Stack(
        children: [
          // 1. Carte interactive OpenStreetMap
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _defaultCenterSousse,
              initialZoom: 13.5,
              onTap: (tapPosition, latLng) {
                // Cas négatif M5 : Clic carte pour fixer la position manuelle
                _updateUserPosition(latLng, isManual: true);
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Position mise à jour manuellement sur la carte'),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.bustrack_map',
              ),
              MarkerLayer(
                markers: [
                  // Marqueurs des arrêts de bus
                  ..._allStops.map(
                    (stop) => Marker(
                      point: stop.location,
                      width: 40,
                      height: 40,
                      child: GestureDetector(
                        onTap: () => _showStopDetailsModal(stop),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFF1565C0), width: 2),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 4,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.directions_bus,
                            size: 20,
                            color: Color(0xFF1565C0),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Marqueur de l'utilisateur (GPS ou manuel)
                  if (_userLocation != null)
                    Marker(
                      point: _userLocation!,
                      width: 48,
                      height: 48,
                      child: Tooltip(
                        message: _isManualLocation
                            ? 'Votre position (manuelle)'
                            : 'Votre position (GPS)',
                        child: Icon(
                          _isManualLocation
                              ? Icons.location_pin
                              : Icons.person_pin_circle_rounded,
                          size: 44,
                          color: _isManualLocation
                              ? Colors.deepOrange
                              : const Color(0xFF00ACC1),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),

          // 2. Bandeau d'information en cas de problème GPS (Cas négatif M5)
          if (_gpsErrorMessage != null)
            Positioned(
              top: 10,
              left: 12,
              right: 12,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(12),
                color: Colors.amber.shade100,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Colors.brown, size: 26),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _gpsErrorMessage!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.brown,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18, color: Colors.brown),
                        onPressed: () {
                          setState(() => _gpsErrorMessage = null);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 3. Bouton flottant de géolocalisation
          Positioned(
            right: 16,
            bottom: 240,
            child: FloatingActionButton.small(
              heroTag: 'fab_gps',
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF1565C0),
              tooltip: 'Recentrer sur ma position',
              onPressed: _isLoadingGps ? null : _recenterOnUser,
              child: _isLoadingGps
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
            ),
          ),

          // 4. Volet inférieur coulissant moderne (DraggableSheet)
          DraggableScrollableSheet(
            initialChildSize: 0.35,
            minChildSize: 0.16,
            maxChildSize: 0.65,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 10,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    // Barre de poignée
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    // Carte : Arrêt le plus proche
                    _buildNearestStopCard(theme),

                    const SizedBox(height: 12),

                    // Raccourci vers le calculateur de trajet (Vue 3)
                    InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const TripPlannerScreen()),
                        );
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F0FE),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFBDD7FF)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.alt_route_rounded, color: Color(0xFF1565C0), size: 22),
                            SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Planificateur & Estimation de Trajet',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: Color(0xFF1565C0),
                                    ),
                                  ),
                                  Text(
                                    'Estimez temps d\'attente, trajet et tarif (Vue 3)',
                                    style: TextStyle(fontSize: 11, color: Colors.black54),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Color(0xFF1565C0)),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // En-tête Lignes
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Lignes disponibles',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '${_allLines.length} lignes',
                          style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Liste des lignes de bus
                    ..._allLines.map((line) => _buildLineTile(line, now, theme)),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Construit la carte récapitulative de l'arrêt le plus proche
  Widget _buildNearestStopCard(ThemeData theme) {
    if (_nearestStopResult == null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text('Calcul de la station la plus proche...'),
      );
    }

    final stop = _nearestStopResult!.stop;
    final distance = _nearestStopResult!.distanceMeters;
    final walkingMin = _nearestStopResult!.walkingMinutes;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4F8),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD0E1FD)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF1565C0),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.near_me_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Arrêt le plus proche (${_isManualLocation ? 'Point manuel' : 'GPS'})',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1565C0),
                  ),
                ),
              ),
              Text(
                '${distance.toStringAsFixed(0)} m',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Color(0xFF1565C0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  stop.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  _favoriteStopIds.contains(stop.id)
                      ? Icons.favorite
                      : Icons.favorite_border,
                  color: _favoriteStopIds.contains(stop.id)
                      ? Colors.red
                      : Colors.grey.shade600,
                ),
                tooltip: _favoriteStopIds.contains(stop.id)
                    ? 'Retirer des favoris'
                    : 'Ajouter aux favoris',
                onPressed: () => _toggleFavorite(stop),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              const Icon(Icons.directions_walk, size: 16, color: Colors.grey),
              const SizedBox(width: 4),
              Text(
                '~ $walkingMin min de marche (${stop.zone})',
                style: const TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Construit la vignette cliquable d'une ligne de bus
  Widget _buildLineTile(BusLine line, DateTime now, ThemeData theme) {
    final nextMinutes = _busService.estimateNextBusMinutes(line, now);
    final bool isServiceActive = nextMinutes != null;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF1565C0),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            line.number,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ),
        title: Text(
          line.name,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          '${line.stops.length} arrêts • ${line.ticketPrice.toStringAsFixed(3)} TND',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isServiceActive ? Colors.green.shade50 : Colors.red.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isServiceActive ? Colors.green.shade200 : Colors.red.shade200,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isServiceActive ? '$nextMinutes min' : 'Arrêt',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: isServiceActive ? Colors.green.shade800 : Colors.red.shade800,
                ),
              ),
              Text(
                isServiceActive ? 'Prochain' : 'Service clos',
                style: TextStyle(
                  fontSize: 10,
                  color: isServiceActive ? Colors.green.shade700 : Colors.red.shade700,
                ),
              ),
            ],
          ),
        ),
        onTap: () {
          // Navigation vers la Vue 2 avec transmission de la ligne sélectionnée
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => LineDetailScreen(line: line),
            ),
          );
        },
      ),
    );
  }

  /// Boîte de dialogue au clic sur un marqueur d'arrêt
  void _showStopDetailsModal(BusStop stop) {
    final linesServingStop = _allLines
        .where((line) => line.stops.any((s) => s.id == stop.id))
        .toList();

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.directions_bus, color: Color(0xFF1565C0)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      stop.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _favoriteStopIds.contains(stop.id)
                          ? Icons.favorite
                          : Icons.favorite_border,
                      color: _favoriteStopIds.contains(stop.id)
                          ? Colors.red
                          : Colors.grey.shade600,
                    ),
                    tooltip: 'Favori',
                    onPressed: () {
                      _toggleFavorite(stop);
                      Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Zone : ${stop.zone}',
                style: const TextStyle(color: Colors.grey),
              ),
              const Divider(height: 20),
              const Text(
                'Lignes desservant cet arrêt :',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: linesServingStop
                    .map(
                      (l) => ActionChip(
                        avatar: CircleAvatar(
                          backgroundColor: const Color(0xFF1565C0),
                          child: Text(
                            l.number,
                            style: const TextStyle(color: Colors.white, fontSize: 10),
                          ),
                        ),
                        label: Text(l.name, style: const TextStyle(fontSize: 12)),
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => LineDetailScreen(line: l),
                            ),
                          );
                        },
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        );
      },
    );
  }
}
