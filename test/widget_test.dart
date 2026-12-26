import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftora/main.dart';
import 'package:shiftora/shift.dart';

void size(WidgetTester tester) {
  tester.view.physicalSize=const Size(420,900);
  tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('dashboard, clock persists after app restart', (tester) async {
    size(tester);
    SharedPreferences.setMockInitialValues({});
    final prefs=await SharedPreferences.getInstance();
    await tester.pumpWidget(Shiftora(prefs:prefs));
    await tester.pumpAndSettle();
    expect(find.text('Votre journée'), findsOneWidget);
    expect(find.text('Saisir mes heures'), findsOneWidget);
    await tester.tap(find.text('Heures').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Démarrer le poste'), 200, scrollable:find.byType(Scrollable).first);
    await tester.tap(find.text('Démarrer le poste'));
    await tester.pumpAndSettle();
    expect(find.text('Terminer et enregistrer'), findsOneWidget);
    expect(prefs.getString('shiftora.v2'), contains('activeStart'));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(Shiftora(prefs:prefs));
    await tester.pumpAndSettle();
    expect(find.text('Pointage en cours'), findsOneWidget);
    await tester.tap(find.text('Heures').last);
    await tester.pumpAndSettle();
    expect(find.text('Terminer et enregistrer'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('compact dashboard shows all key data without scrolling at typical phone size',(tester)async{
    tester.view.physicalSize=const Size(360,720);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final prefs=await SharedPreferences.getInstance();
    await tester.pumpWidget(Shiftora(prefs:prefs));
    await tester.pumpAndSettle();
    for(final label in ['Votre journée','Heures réelles','Total prévu','Prochaine paie','Prochain poste','Aujourd’hui','Saisir mes heures']){
      final f=find.text(label);
      expect(f,findsOneWidget);
      expect(tester.getRect(f).bottom,lessThan(650),reason:'Visible above bottom navigation: $label');
    }
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('appearance can be changed and survives restart',(tester)async{
    size(tester);
    SharedPreferences.setMockInitialValues({});
    final prefs=await SharedPreferences.getInstance();
    await tester.pumpWidget(Shiftora(prefs:prefs));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Apparence'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sombre'));
    await tester.pumpAndSettle();
    expect(prefs.getString('shiftora.theme'),'dark');
    expect(Theme.of(tester.element(find.text('Votre journée'))).brightness,Brightness.dark);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(Shiftora(prefs:prefs));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.text('Votre journée'))).brightness,Brightness.dark);
    await tester.tap(find.byTooltip('Apparence'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clair'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.text('Votre journée'))).brightness,Brightness.light);
    expect(prefs.getString('shiftora.theme'),'light');
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('manual hours saved without a running timer', (tester) async {
    size(tester);
    Shift? result;
    final yesterday=DateTime.now().subtract(const Duration(days:2));
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>FilledButton(
      onPressed:() async {
        result=await showModalBottomSheet<Shift>(context:context,isScrollControlled:true,
          builder:(_)=>ShiftEditor(day:yesterday,manual:true,defaultRate:1500,defaultPause:30));
      },
      child:const Text('Saisie'),
    )))));
    await tester.tap(find.text('Saisie'));
    await tester.pumpAndSettle();
    expect(find.text('Saisie manuelle des heures'),findsOneWidget);
    await tester.ensureVisible(find.text('Enregistrer'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(result,isNotNull);
    expect(result!.recorded,isTrue);
    expect(result!.paidMinutes,450);
    expect(result!.grossCents,11250);
  });
}
