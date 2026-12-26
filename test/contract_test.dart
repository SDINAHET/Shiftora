import 'package:flutter_test/flutter_test.dart';
import 'package:shiftora/contract.dart';
import 'package:shiftora/shift.dart';
void main(){
  final c=WorkContract(id:'c',name:'Mission',employer:'Agence',start:DateTime(2026,1,1),pattern:WorkPattern.weekday,rates:[RateChange(DateTime(2026,1,1),1200),RateChange(DateTime(2026,2,1),1400)],slots:defaultSlots,meal:500,coldPerHour:100,nightPercent:25,payDay:31);
  test('dated rates, generated schedule, backup',(){
    expect(c.valid,isTrue);
    expect(c.rateOn(DateTime(2026,1,31)),1200);
    expect(c.rateOn(DateTime(2026,2,1)),1400);
    expect(c.paymentDate(DateTime(2026,1)).day,28);
    final plans=planContract(c,DateTime(2026,2,2),7,[]);
    expect(plans.length,5);
    expect(plans.first.rateCents,1400);
    expect(WorkContract.fromJson(c.toJson()).valid,isTrue);
  });
  test('night, cold and meal; planning replaced by actual',(){
    final s=Shift(id:'p',day:DateTime(2026,2,2),kind:ShiftKind.night,start:1320,end:360,pause:0,rateCents:1400,contractId:'c');
    final p=estimatePay(s,c);
    expect(p.base,11200);expect(p.night,2800);expect(p.cold,800);expect(p.meal,500);
    expect(forecastShifts([s,recordFromPlan(s,'r')],DateTime(2026,2)).length,1);
  });
  test('labelled OCR rate',(){expect(parseHourlyRate('Taux horaire brut : 13,50 €'),1350);expect(parseHourlyRate('Total : 13,50 €'),isNull);});
}
