import 'dart:async';
import 'package:flutter/material.dart';

import '../data/mock_bus_data.dart';
import '../models/bus_models.dart';
import '../services/bus_service.dart';
import '../services/storage_service.dart';
import 'line_detail_screen.dart';

/// Écran Vue 3 : Calculateur d'itinéraire départ / arrivée et gestion des favoris persistants.
/// Traite les cas négatifs (départ == arrivée, champs vides, hors service).
class TripPlannerScreen extends StatefulWidget {
  final BusLine? initialLine;

  const TripPlannerScreen({super.key, this.initialLine});

  @override
  State<TripPlannerScreen> createState() => _TripPlannerScreenState();
}

class _TripPlannerScreenState extends State<TripPlannerScreen> {
  final BusService _busService = BusService();
  final StorageService _storageService = StorageService();
  final List<BusLine> _lines = mockBusLines;

  BusLine? _selectedLine;
  BusStop? _selectedStartStop;
  BusStop? _selectedEndStop;

  String? _errorMessage;
  String? _warningMessage;
  bool _hasCalculated = false;

  int _stopCount = 0;
  int _tripDurationMinutes = 0;
  int? _nextBusWaitMinutes;
  int _totalEstimatedMinutes = 0;
  double _ticketPrice = 0.0;

  // Gestion des favoris persistants et de l'alerte (T7)
  List<BusStop> _favoriteStops = [];
  Timer? _alertTimer;
  int _remainingAlertSeconds = 0;
  bool _isAlertActive = false;
  String? _alertStationName;

  @override
  void initState() {
    super.initState();
    if (widget.initialLine != null) {
      _selectedLine = widget.initialLine;
      if (widget.initialLine!.stops.length >= 2) {
        _selectedStartStop = widget.initialLine!.stops.first;
        _selectedEndStop = widget.initialLine!.stops.last;
      }
    }
    _loadFavoriteStops();
  }

  @override
  void dispose() {
    // Annulation impérative du Timer pour éviter toute fuite mémoire
    _alertTimer?.cancel();
    super.dispose();
  }

  /// Charge la liste des stations favorites enregistrées dans SharedPreferences
  Future<void> _loadFavoriteStops() async {
    final favIds = await _storageService.getFavoriteStopIds();
    final allStops = getAllUniqueStops();
    if (mounted) {
      setState(() {
        _favoriteStops = allStops.where((s) => favIds.contains(s.id)).toList();
      });
    }
  }

  /// Supprime une station des favoris
  Future<void> _removeFavorite(BusStop stop) async {
    await _storageService.toggleFavoriteStop(stop.id);
    await _loadFavoriteStops();
    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Station "${stop.name}" retirée des favoris'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// Démarre le compte à rebours d'alerte avant le départ du bus
  void _startBusAlert(BusStop stop, int seconds) {
    _alertTimer?.cancel();

    setState(() {
      _isAlertActive = true;
      _alertStationName = stop.name;
      _remainingAlertSeconds = seconds;
    });

    _alertTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingAlertSeconds > 1) {
        setState(() {
          _remainingAlertSeconds--;
        });
      } else {
        timer.cancel();
        setState(() {
          _remainingAlertSeconds = 0;
          _isAlertActive = false;
        });
        _showAlertReachedDialog(stop);
      }
    });

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Alerte activée pour "${stop.name}" (${_formatTimer(seconds)})'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Arrête manuellement l'alerte
  void _stopAlert() {
    _alertTimer?.cancel();
    setState(() {
      _isAlertActive = false;
      _remainingAlertSeconds = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Alerte annulée'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  /// Affiche le dialogue visuel quand le compte à rebours atteint 0
  void _showAlertReachedDialog(BusStop stop) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.notifications_active_rounded, color: Colors.orange, size: 28),
            SizedBox(width: 8),
            Text('Alerte Bus !', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Le bus arrive à la station :',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              stop.name,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            const Text(
              'Préparez-vous à monter ! Le bus entre en gare.',
              style: TextStyle(fontSize: 14),
            ),
          ],
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1565C0)),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Compris'),
          ),
        ],
      ),
    );
  }

  String _formatTimer(int totalSec) {
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  /// Appelé lors du changement de ligne de bus
  void _onLineChanged(BusLine? newLine) {
    setState(() {
      _selectedLine = newLine;
      _selectedStartStop = null;
      _selectedEndStop = null;
      _errorMessage = null;
      _warningMessage = null;
      _hasCalculated = false;
    });
  }

  /// Inverse les arrêts de départ et d'arrivée
  void _swapStops() {
    if (_selectedStartStop != null && _selectedEndStop != null) {
      setState(() {
        final temp = _selectedStartStop;
        _selectedStartStop = _selectedEndStop;
        _selectedEndStop = temp;
        _errorMessage = null;
        if (_hasCalculated) {
          _calculateTrip();
        }
      });
    }
  }

  /// Validation stricte et calcul de l'itinéraire (Gestion des cas négatifs M5)
  void _calculateTrip() {
    setState(() {
      _errorMessage = null;
      _warningMessage = null;
      _hasCalculated = false;

      // Cas négatif 1 : Ligne non sélectionnée
      if (_selectedLine == null) {
        _errorMessage = 'Veuillez sélectionner une ligne de bus.';
        return;
      }

      // Cas négatif 2 : Station de départ manquante
      if (_selectedStartStop == null) {
        _errorMessage = 'Veuillez sélectionner un arrêt de départ.';
        return;
      }

      // Cas négatif 3 : Station d'arrivée manquante
      if (_selectedEndStop == null) {
        _errorMessage = 'Veuillez sélectionner un arrêt d\'arrivée.';
        return;
      }

      // Cas négatif 4 : Départ == Arrivée
      if (_selectedStartStop!.id == _selectedEndStop!.id) {
        _errorMessage =
            'L\'arrêt de départ et l\'arrêt d\'arrivée ne peuvent pas être identiques.';
        return;
      }

      // Calcul de la durée du trajet
      final duration = _busService.calculateTripDurationMinutes(
        _selectedLine!,
        _selectedStartStop!,
        _selectedEndStop!,
      );

      if (duration < 0) {
        _errorMessage =
            'Impossible de calculer le trajet entre ces deux arrêts sur cette ligne.';
        return;
      }

      final now = DateTime.now();
      final waitMinutes = _busService.estimateNextBusMinutes(_selectedLine!, now);

      // Cas négatif 5 : Ligne hors service actuellement
      if (waitMinutes == null) {
        _warningMessage =
            'Attention : Cette ligne est actuellement hors service (heures de circulation : ${_selectedLine!.startHour}h00 - ${_selectedLine!.endHour}h00). Le temps d\'attente ne peut pas être estimé.';
        _totalEstimatedMinutes = duration;
      } else {
        _totalEstimatedMinutes = waitMinutes + duration;
      }

      final startIndex =
          _selectedLine!.stops.indexWhere((s) => s.id == _selectedStartStop!.id);
      final endIndex =
          _selectedLine!.stops.indexWhere((s) => s.id == _selectedEndStop!.id);

      _stopCount = (endIndex - startIndex).abs();
      _tripDurationMinutes = duration;
      _nextBusWaitMinutes = waitMinutes;
      _ticketPrice = _selectedLine!.ticketPrice;
      _hasCalculated = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Calculateur d\'itinéraire',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF1565C0),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Formulaire de sélection
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Paramètres du trajet',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1565C0),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Choix de la ligne de bus
                    DropdownButtonFormField<BusLine>(
                      key: ValueKey('line_${_selectedLine?.id}'),
                      initialValue: _selectedLine,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Ligne de bus',
                        prefixIcon: const Icon(Icons.directions_bus, color: Color(0xFF1565C0)),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      ),
                      hint: const Text('Sélectionnez une ligne'),
                      items: _lines.map((line) {
                        return DropdownMenuItem<BusLine>(
                          value: line,
                          child: Text(
                            'Ligne ${line.number} - ${line.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: _onLineChanged,
                    ),

                    const SizedBox(height: 14),

                    // Choix du départ
                    DropdownButtonFormField<BusStop>(
                      key: ValueKey('start_${_selectedLine?.id}_${_selectedStartStop?.id}'),
                      initialValue: _selectedStartStop,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Arrêt de départ',
                        prefixIcon: const Icon(Icons.trip_origin, color: Colors.green),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      ),
                      hint: Text(
                        _selectedLine == null
                            ? 'Choisissez d\'abord une ligne'
                            : 'Sélectionnez le départ',
                      ),
                      items: _selectedLine?.stops.map((stop) {
                        return DropdownMenuItem<BusStop>(
                          value: stop,
                          child: Text(
                            '${stop.name} (${stop.zone})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: _selectedLine == null
                          ? null
                          : (newStop) {
                              setState(() {
                                _selectedStartStop = newStop;
                                _errorMessage = null;
                              });
                            },
                    ),

                    // Bouton inverser départ/arrivée
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Inverser départ et arrivée',
                        icon: const Icon(Icons.swap_vert_circle_rounded, color: Color(0xFF1565C0), size: 30),
                        onPressed: _swapStops,
                      ),
                    ),

                    // Choix de l'arrivée
                    DropdownButtonFormField<BusStop>(
                      key: ValueKey('end_${_selectedLine?.id}_${_selectedEndStop?.id}'),
                      initialValue: _selectedEndStop,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Arrêt d\'arrivée',
                        prefixIcon: const Icon(Icons.location_on, color: Colors.red),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      ),
                      hint: Text(
                        _selectedLine == null
                            ? 'Choisissez d\'abord une ligne'
                            : 'Sélectionnez l\'arrivée',
                      ),
                      items: _selectedLine?.stops.map((stop) {
                        return DropdownMenuItem<BusStop>(
                          value: stop,
                          child: Text(
                            '${stop.name} (${stop.zone})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: _selectedLine == null
                          ? null
                          : (newStop) {
                              setState(() {
                                _selectedEndStop = newStop;
                                _errorMessage = null;
                              });
                            },
                    ),

                    const SizedBox(height: 18),

                    // Bouton de calcul
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _calculateTrip,
                      icon: const Icon(Icons.calculate_rounded),
                      label: const Text(
                        'Estimer le trajet',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // 2. Gestion du cas d'erreur explicite (Cas négatif M5)
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.red.shade300, width: 1.5),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade800, size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: Colors.red.shade900,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 3. Avertissement hors-service (Cas négatif M5)
            if (_warningMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.amber.shade400, width: 1.5),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.amber.shade900, size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _warningMessage!,
                        style: TextStyle(
                          color: Colors.amber.shade900,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 4. Carte des Résultats du Trajet
            if (_hasCalculated && _errorMessage == null)
              Card(
                elevation: 3,
                color: const Color(0xFFF0F7FF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFFB3D4FC)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1565C0),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Ligne ${_selectedLine!.number}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Estimation du Trajet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1565C0),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'De : ${_selectedStartStop!.name}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        'Vers : ${_selectedEndStop!.name}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const Divider(height: 24),

                      // Grille des métriques
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildMetric(
                            icon: Icons.timer,
                            label: 'Trajet',
                            value: '$_tripDurationMinutes min',
                            color: const Color(0xFF1565C0),
                          ),
                          _buildMetric(
                            icon: Icons.hourglass_top_rounded,
                            label: 'Attente',
                            value: _nextBusWaitMinutes != null
                                ? '$_nextBusWaitMinutes min'
                                : 'Hors service',
                            color: _nextBusWaitMinutes != null ? Colors.orange.shade800 : Colors.red,
                          ),
                          _buildMetric(
                            icon: Icons.alarm_on,
                            label: 'Total',
                            value: '$_totalEstimatedMinutes min',
                            color: Colors.green.shade800,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildMetric(
                            icon: Icons.alt_route,
                            label: 'Arrêts',
                            value: '$_stopCount arrêts',
                            color: Colors.indigo,
                          ),
                          _buildMetric(
                            icon: Icons.confirmation_number_outlined,
                            label: 'Prix ticket',
                            value: '${_ticketPrice.toStringAsFixed(3)} TND',
                            color: Colors.teal.shade800,
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Bouton d'alerte départ
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade800,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          // Démarre l'alerte sur l'arrêt de départ (ex: temps d'attente ou 60s pour la démo)
                          final wait = (_nextBusWaitMinutes != null && _nextBusWaitMinutes! > 0)
                              ? _nextBusWaitMinutes! * 60
                              : 60;
                          _startBusAlert(_selectedStartStop!, wait);
                        },
                        icon: const Icon(Icons.add_alarm_rounded),
                        label: const Text('Activer alerte départ pour ce trajet'),
                      ),

                      const SizedBox(height: 8),

                      // Raccourci vers la Vue 2
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1565C0),
                          side: const BorderSide(color: Color(0xFF1565C0)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => LineDetailScreen(line: _selectedLine!),
                            ),
                          );
                        },
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Voir le tracé complet de cette ligne'),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 24),

            // 5. Zone de l'alerte en direct (si active)
            if (_isAlertActive)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.orange.shade400, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 6,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade800,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.timer_outlined,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alerte active : $_alertStationName',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Arrivée du bus dans : ${_formatTimer(_remainingAlertSeconds)}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Arrêter l\'alerte',
                      icon: const Icon(Icons.cancel_rounded, color: Colors.red, size: 28),
                      onPressed: _stopAlert,
                    ),
                  ],
                ),
              ),

            // 6. Section des Stations Favorites (connectée à SharedPreferences)
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.favorite, color: Colors.red, size: 22),
                        const SizedBox(width: 8),
                        Text(
                          'Mes Stations Favorites',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red.shade100,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${_favoriteStops.length}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.red.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_favoriteStops.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.info_outline, color: Colors.grey),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Aucune station favorite enregistrée. Cliquez sur le cœur d\'un arrêt sur la carte pour l\'ajouter ici.',
                                style: TextStyle(color: Colors.black54, fontSize: 12.5),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _favoriteStops.length,
                        separatorBuilder: (context, index) => const Divider(height: 12),
                        itemBuilder: (context, index) {
                          final stop = _favoriteStops[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.place, color: Colors.red, size: 20),
                            ),
                            title: Text(
                              stop.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                            subtitle: Text('Zone : ${stop.zone}', style: const TextStyle(fontSize: 12)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.alarm_add_rounded, color: Colors.orange, size: 22),
                                  tooltip: 'Lancer alerte (60s)',
                                  onPressed: () => _startBusAlert(stop, 60),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 22),
                                  tooltip: 'Supprimer des favoris',
                                  onPressed: () => _removeFavorite(stop),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetric({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
      ],
    );
  }
}
