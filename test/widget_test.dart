import 'package:flutter_test/flutter_test.dart';
import 'package:bustrack_map/main.dart';

void main() {
  testWidgets('Smoke test BusTrackApp lance HomeMapScreen', (WidgetTester tester) async {
    await tester.pumpWidget(const BusTrackApp());
    expect(find.text('BusTrack Map'), findsOneWidget);
    expect(find.text('Lignes disponibles'), findsOneWidget);
  });
}
