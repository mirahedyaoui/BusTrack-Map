import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bustrack_map/main.dart';
import 'package:bustrack_map/screens/line_detail_screen.dart';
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
}
