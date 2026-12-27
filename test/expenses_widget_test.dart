import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shiftora/expenses.dart';
import 'package:shiftora/expenses_ui.dart';
import 'package:shiftora/main.dart';
import 'package:shiftora/shift.dart';
import 'package:shiftora/preferences.dart';
void main(){
  setUpAll(()=>initializeDateFormatting());
  testWidgets('manual daily expense confirmation and persistence callback',(tester)async{
    tester.view.physicalSize=const Size(420,900);tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    DailyExpense? result;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>FilledButton(onPressed:()async{
      result=await showModalBottomSheet<DailyExpense>(context:context,isScrollControlled:true,builder:(_)=>const DailyExpenseEditor(day:'2025-01-03',reference:545,current:DailyExpense(day:'2025-01-03',mode:MealMode.receipt,price:1200,employer:450)));
    },child:const Text('Open'))))));
    await tester.tap(find.text('Open'));await tester.pumpAndSettle();
    expect(find.text('Repas estimé : 2.05 €'),findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton,'Enregistrer les frais')).onPressed,isNull);
    await tester.ensureVisible(find.byType(CheckboxListTile));await tester.tap(find.byType(CheckboxListTile));await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Enregistrer les frais'));await tester.tap(find.text('Enregistrer les frais'));await tester.pumpAndSettle();
    expect(result?.meal(545),205);
  });
  testWidgets('annual dialog selects a month',(tester)async{
    int? selected;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>FilledButton(onPressed:()async{selected=await showDialog<int>(context:context,builder:(_)=>const AnnualCalendarDialog(year:2025,shifts:[]));},child:const Text('Open'))))));
    await tester.tap(find.text('Open'));await tester.pumpAndSettle();
    expect(find.text('2025'),findsOneWidget);
    await tester.tap(find.text('Jan'));await tester.pumpAndSettle();
    expect(selected,202501);
  });
  testWidgets('expense screen displays actual days, not planned',(tester)async{
    final now=DateTime.now();
    final s=Shift(id:'r',day:now,kind:ShiftKind.morning,start:300,end:780,pause:30,rateCents:1300,recorded:true);
    await tester.pumpWidget(MaterialApp(home:ExpensesScreen(shifts:[s],initial:const ExpenseLedger(),onSave:(_)async=>true)));
    expect(find.text(formatDateForRegion(now,"FR")),findsOneWidget);
    expect(find.text('À vérifier'),findsOneWidget);
  });
}
