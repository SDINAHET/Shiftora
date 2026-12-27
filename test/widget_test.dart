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
  testWidgets('calendar swipe changes month, other swipe changes tab and clears selection',(tester)async{
    size(tester);
    SharedPreferences.setMockInitialValues({'shiftora.language':'fr'});
    final prefs=await SharedPreferences.getInstance();
    await tester.pumpWidget(Shiftora(prefs:prefs));
    await tester.pumpAndSettle();
    await tester.fling(find.text('Votre journée'),const Offset(-300,0),1200);
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,1);
    await tester.fling(find.byType(GridView),const Offset(-280,0),1200);
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,1);
    await tester.scrollUntilVisible(find.text('Sélectionnez un jour du calendrier.'),180,scrollable:find.byType(Scrollable).first);
    expect(find.text('Sélectionnez un jour du calendrier.'),findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('dashboard, clock persists after app restart', (tester) async {
    size(tester);
    SharedPreferences.setMockInitialValues({'shiftora.language':'fr'});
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
    SharedPreferences.setMockInitialValues({'shiftora.language':'fr'});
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
    SharedPreferences.setMockInitialValues({'shiftora.language':'fr'});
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

  testWidgets('language picker search, header and selection on small screen',(tester)async{
    tester.view.physicalSize=const Size(360,640);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? selected;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(context)=>Scaffold(body:TextButton(
      onPressed:()async{selected=await Navigator.push<String>(context,MaterialPageRoute(builder:(_)=>const LanguagePickerScreen(selected:'fr')));},
      child:const Text('Open picker'))))));
    await tester.tap(find.text('Open picker'));await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField),'japonais');await tester.pumpAndSettle();
    expect(find.text('日本語'),findsOneWidget);
    expect(find.text('Deutsch'),findsNothing);
    expect(tester.getRect(find.text('日本語')).top,greaterThan(tester.getRect(find.byType(TextField)).bottom));
    await tester.tap(find.text('日本語'));await tester.pumpAndSettle();
    expect(selected,'ja');
    expect(tester.takeException(),isNull);
  });
  testWidgets('work defaults label spacing and values survive editing',(tester)async{
    size(tester);
    SharedPreferences.setMockInitialValues({'shiftora.language':'fr'});
    final prefs=await SharedPreferences.getInstance();
    await tester.pumpWidget(Shiftora(prefs:prefs));await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Réglages'));await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Réglages de travail'));
    await tester.tap(find.text('Réglages de travail'));await tester.pumpAndSettle();
    final fields=find.byType(TextField);
    expect(fields,findsNWidgets(3));
    final labels=['Taux brut horaire (€)','Pause non rémunérée (min)','Panier repas par poste (€)'];
    for(var i=0;i<3;i++){
      final label=find.text(labels[i]);
      expect(label,findsOneWidget);
      expect(tester.getRect(label).bottom,lessThan(tester.getRect(fields.at(i)).top));
    }
    await tester.enterText(fields.at(0),'13,75');
    await tester.enterText(fields.at(1),'25');
    await tester.enterText(fields.at(2),'6,20');
    await tester.ensureVisible(find.text('Enregistrer les réglages'));
    await tester.tap(find.text('Enregistrer les réglages'));await tester.pumpAndSettle();
    expect(prefs.getString('shiftora.defaults'),contains('"rate":1375'));
    expect(prefs.getString('shiftora.defaults'),contains('"meal":620'));
    expect(tester.takeException(),isNull);
  });

  testWidgets('settings language, week start, currency and navigation persist',(tester)async{
    size(tester);
    SharedPreferences.setMockInitialValues({'shiftora.language':'fr'});
    final prefs=await SharedPreferences.getInstance();
    await tester.pumpWidget(Shiftora(prefs:prefs));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Réglages'));await tester.pumpAndSettle();
    await tester.tap(find.text('Langue'));await tester.pumpAndSettle();
    await tester.tap(find.text('English'));await tester.pumpAndSettle();
    expect(prefs.getString('shiftora.language'),'en');
    expect(find.text('Language'),findsOneWidget);
    await tester.tap(find.text('Week starts on'));await tester.pumpAndSettle();
    await tester.tap(find.text('Sunday').last);await tester.pumpAndSettle();
    expect(prefs.getInt('shiftora.weekStart'),7);
    await tester.tap(find.text('Currency'));await tester.pumpAndSettle();
    await tester.tap(find.text('GBP'));await tester.pumpAndSettle();
    expect(prefs.getString('shiftora.currency'),'GBP');
    await tester.tap(find.text('Animations'));await tester.pumpAndSettle();
    expect(prefs.getBool('shiftora.motion'),false);
    await tester.tap(find.byType(BackButton));await tester.pumpAndSettle();
    expect(find.text('Your day'),findsOneWidget);
    for(final tab in ['Schedule','Hours','Earnings','Contracts','Home']){
      await tester.tap(find.descendant(of:find.byType(NavigationBar),matching:find.text(tab)));
      await tester.pumpAndSettle();
      expect(tester.takeException(),isNull);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(Shiftora(prefs:prefs));await tester.pumpAndSettle();
    expect(find.text('Your day'),findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));await tester.pumpAndSettle();
    await tester.tap(find.text('Language'));await tester.pumpAndSettle();
    await tester.tap(find.text('Español'));await tester.pumpAndSettle();
    expect(prefs.getString('shiftora.language'),'es');
    await tester.tap(find.byType(BackButton));await tester.pumpAndSettle();
    expect(find.text('Tu jornada'),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('create a contract, reopen it, navigate calendar month and week',(tester)async{
    size(tester);
    SharedPreferences.setMockInitialValues({'shiftora.language':'fr'});
    final prefs=await SharedPreferences.getInstance();
    await tester.pumpWidget(Shiftora(prefs:prefs));await tester.pumpAndSettle();
    await tester.tap(find.descendant(of:find.byType(NavigationBar),matching:find.text('Contrats')));await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter un contrat'));await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first,'Mission test');
    await tester.enterText(find.byType(TextField).last,'Agence test');
    await tester.ensureVisible(find.text('Enregistrer le contrat'));
    await tester.tap(find.text('Enregistrer le contrat'));await tester.pumpAndSettle();
    expect(find.text('Mission test'),findsOneWidget);
    expect(prefs.getString('shiftora.v2'),contains('Mission test'));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(Shiftora(prefs:prefs));await tester.pumpAndSettle();
    await tester.tap(find.descendant(of:find.byType(NavigationBar),matching:find.text('Contrats')));await tester.pumpAndSettle();
    expect(find.text('Mission test'),findsOneWidget);
    await tester.tap(find.descendant(of:find.byType(NavigationBar),matching:find.text('Planning')));await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mois suivant'));await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mois précédent'));await tester.pumpAndSettle();
    await tester.tap(find.text('Semaine'));await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Semaine suivante'));await tester.pumpAndSettle();
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shift presets update hours and meal is editable without a contract',(tester)async{
    size(tester);
    Shift? result;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>FilledButton(onPressed:()async{
      result=await showModalBottomSheet<Shift>(context:context,isScrollControlled:true,builder:(_)=>ShiftEditor(day:DateTime(2027,1,1),defaultMeal:650));
    },child:const Text('Open'))))));
    await tester.tap(find.text('Open'));await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<ShiftKind>));await tester.pumpAndSettle();
    await tester.tap(find.text('Afternoon').last);await tester.pumpAndSettle();
    expect(find.text('Start 13:00'),findsOneWidget);
    expect(find.text('End 21:00'),findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<ShiftKind>));await tester.pumpAndSettle();
    await tester.tap(find.text('Night').last);await tester.pumpAndSettle();
    expect(find.text('Start 21:00'),findsOneWidget);
    expect(find.text('End 05:00'),findsOneWidget);
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));await tester.pumpAndSettle();
    expect(result?.kind,ShiftKind.night);
    expect(result?.mealCents,650);
    expect(result?.durationMinutes,480);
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
    expect(find.text('Manual hours entry'),findsOneWidget);
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(result,isNotNull);
    expect(result!.recorded,isTrue);
    expect(result!.paidMinutes,450);
    expect(result!.grossCents,11250);
  });
}
