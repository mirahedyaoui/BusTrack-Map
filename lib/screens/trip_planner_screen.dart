import 'package:flutter/material.dart';

import '../data/mock_bus_data.dart';
import '../models/bus_models.dart';
import '../services/bus_service.dart';
import 'line_detail_screen.dart';

/// Écran Vue 3 : Calculateur d'itinéraire départ / arrivée et estimation de trajet.
/// Traite les cas négatifs (départ == arrivée, champs vides, hors service).
class TripPlannerScreen extends StatefulWidget {
  final BusLine? initialLine;

  const TripPlannerScreen({super.key, this.initialLine});

  @override
  State<TripPlannerScreen> createState() => _TripPlannerScreenState();
}

class _TripPlannerScreenState extends State<TripPlannerScreen> {
  final BusService _busService = BusService();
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

            // 5. Zone réservée aux Stations Favorites (connectée en T7)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              color: Colors.grey.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.bookmark_border_rounded, color: Colors.grey.shade700),
                        const SizedBox(width: 8),
                        Text(
                          'Stations Favorites & Alertes',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade100,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Étape T7',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Cet espace accueillera la sauvegarde locale de vos stations favorites (via SharedPreferences) et le compte à rebours d\'alerte avant l\'arrivée du bus.',
                      style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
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
