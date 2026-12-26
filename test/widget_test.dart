import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftora/main.dart';

void main() {
  testWidgets('empty calendar and clock navigation', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(Shiftora(prefs: prefs));
    await tester.pumpAndSettle();
    expect(find.text('Prochain poste'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Générer un cycle'), 200, scrollable:find.byType(Scrollable).first);
    expect(find.text('Générer un cycle'), findsOneWidget);
    await tester.tap(find.text('Pointage').last);
    await tester.pumpAndSettle();
    expect(find.text('Démarrer le poste'), findsOneWidget);
    await tester.tap(find.text('Démarrer le poste'));
    await tester.pumpAndSettle();
    expect(find.text('Terminer et enregistrer'), findsOneWidget);
    expect(prefs.getString('shiftora.v2'), isNotNull);
    await tester.pumpWidget(const SizedBox());
  });
}
