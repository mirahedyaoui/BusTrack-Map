import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bustrack_map/main.dart';
import 'package:bustrack_map/screens/line_detail_screen.dart';
import 'package:bustrack_map/screens/trip_planner_screen.dart';
import 'package:bustrack_map/data/mock_bus_data.dart';

void main() {
  testWidgets('Smoke test BusTrackApp lance HomeMapScreen', (WidgetTester tester) async {
    await tester.pumpWidget(const BusTrackApp());
    expect(find.text('BusTrack Map'), findsOneWidget);
    expect(find.text('Lignes disponibles'), findsOneWidget);
  });

  testWidgets('LineDetailScreen affiche les infos de la ligne et les arrêts', (WidgetTester tester) async {
    final line = mockBusLines.first; // Ligne 12

    await tester.pumpWidget(
      MaterialApp(
        home: LineDetailScreen(line: line),
      ),
    );

    expect(find.text('Ligne 12 - Détails'), findsOneWidget);
    expect(find.text('Ligne 12'), findsOneWidget);
    expect(find.text(line.name), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsAtLeastNWidgets(1));

    // Clic sur Actualiser
    await tester.tap(find.text('Actualiser'));
    await tester.pump();
  });

  testWidgets('TripPlannerScreen gère la validation et le calcul de trajet', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TripPlannerScreen(),
      ),
    );

    expect(find.text('Calculateur d\'itinéraire'), findsOneWidget);
    expect(find.text('Estimer le trajet'), findsOneWidget);

    // Clic direct sans sélection -> Déclenche cas négatif validation
    await tester.tap(find.text('Estimer le trajet'));
    await tester.pump();

    expect(find.text('Veuillez sélectionner une ligne de bus.'), findsOneWidget);
  });

  testWidgets('TripPlannerScreen pré-rempli avec initialLine calcule avec succès', (WidgetTester tester) async {
    final line = mockBusLines.first; // Ligne 12 avec arrêt 0 (Gare) et arrêt 4 (Kalâa)

    await tester.pumpWidget(
      MaterialApp(
        home: TripPlannerScreen(initialLine: line),
      ),
    );

    expect(find.text('Calculateur d\'itinéraire'), findsOneWidget);

    // Clic pour estimer le trajet entre le premier et dernier arrêt
    await tester.tap(find.text('Estimer le trajet'));
    await tester.pump();

    // Vérifie que l'estimation est affichée
    expect(find.text('Estimation du Trajet'), findsOneWidget);
    expect(find.text('De : ${line.stops.first.name}'), findsOneWidget);
    expect(find.text('Vers : ${line.stops.last.name}'), findsOneWidget);
  });
}
