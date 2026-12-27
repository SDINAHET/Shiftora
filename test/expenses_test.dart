import 'package:flutter_test/flutter_test.dart';
import 'package:shiftora/expenses.dart';
import 'package:shiftora/shift.dart';
import 'package:shiftora/contract.dart';
void main(){
  Shift shift(String id,DateTime day,{bool recorded=true,String? contractId,int start=300,int end=780})=>Shift(id:id,day:day,kind:ShiftKind.morning,start:start,end:end,pause:0,rateCents:1250,recorded:recorded,contractId:contractId);
  test('2025 verified reference, other years require confirmation',(){
    expect(homeMealReference(2025),545);expect(homeMealReference(2026),isNull);
    expect(const ExpenseLedger().withReference(2026,550).reference(2026),550);
    expect(parseMoney('12,50'),1250);expect(parseMoney('NaN'),isNull);expect(parseMoney('-1'),isNull);
  });
  test('all meal formula modes and deductions',(){
    const d='2025-01-03';
    expect(const DailyExpense(day:d).meal(null),0);
    expect(const DailyExpense(day:d,mode:MealMode.receipt,price:1200,employer:450).meal(545),205);
    expect(const DailyExpense(day:d,mode:MealMode.receipt,price:200).meal(545),0);
    expect(const DailyExpense(day:d,mode:MealMode.noCanteenNoReceipt,employer:45).meal(545),500);
    expect(const DailyExpense(day:d,mode:MealMode.canteenCap,price:1200,cap:600).meal(545),55);
    expect(const DailyExpense(day:d,mode:MealMode.manual,manual:700).meal(null),700);
    expect(const DailyExpense(day:d,mode:MealMode.receipt,price:1200).meal(null),isNull);
  });
  test('actual days only, repeated employers and tax years, live deletion',(){
    final actual=shift('a',DateTime(2025,1,3),contractId:'a');
    final second=shift('b',DateTime(2025,1,3),contractId:'b',start:800,end:900);
    final planned=shift('c',DateTime(2025,1,4),recorded:false);
    final otherYear=shift('d',DateTime(2026,1,3));
    final entries=[actual,second,planned,otherYear];
    final ledger=const ExpenseLedger().withDay(const DailyExpense(day:'2025-01-03',mode:MealMode.receipt,price:1200,employer:450,travel:300,other:100))
      .withDay(const DailyExpense(day:'2025-01-04',mode:MealMode.manual,manual:999))
      .withDay(const DailyExpense(day:'2026-01-03',mode:MealMode.receipt,price:1200));
    expect(ledger.workedDays(entries,2025),['2025-01-03']);
    expect(ledger.totals(entries,2025).total,605);
    expect(ledger.totals(entries,2026).unresolved,1);
    expect(ledger.totals([planned],2025).total,0);
    expect(ledger.withoutDay('2025-01-03').totals(entries,2025).total,0);
    expect(ExpenseLedger.fromJson(ledger.toJson()).totals(entries,2025).total,605);
    expect(()=>ExpenseLedger.fromJson({'days':[const DailyExpense(day:'2025-02-31').toJson()]}),throwsFormatException);
  });
  test('multi-contract forecast does not replace another contract',(){
    final plan=shift('a',DateTime(2025,1,3),recorded:false,contractId:'a');
    final other=shift('b',DateTime(2025,1,3),contractId:'b');
    expect(forecastShifts([plan,other],DateTime(2025,1)).length,2);
    expect(forecastShifts([plan,recordFromPlan(plan,'real')],DateTime(2025,1)).length,1);
    expect(overlaps(other,recordFromPlan(plan,'real')),isTrue);
  });
}
