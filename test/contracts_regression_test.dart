import 'package:flutter_test/flutter_test.dart';
import 'package:shiftora/contract.dart';
import 'package:shiftora/shift.dart';
void main(){
  WorkContract c({WorkPattern pattern=WorkPattern.weekday,DateTime? end,List<RateChange>? rates,Map<ShiftKind,Slot>? slots,List<int> weekdays=const[1,2,3,4,5],List<ShiftKind?> custom=const[ShiftKind.morning,null]})=>WorkContract(id:'c',name:'Mission',employer:'Agency',start:DateTime(2025,1,1),end:end,pattern:pattern,rates:rates??[RateChange(DateTime(2025,1,1),1200)],slots:slots??defaultSlots,weekdays:weekdays,custom:custom);
  test('contract validation invalid boundaries and rotation patterns',(){
    expect(c(end:DateTime(2024,12,31)).valid,isFalse);
    expect(c(rates:[]).valid,isFalse);
    expect(c(rates:[RateChange(DateTime(2025,1,2),1200)]).valid,isFalse);
    expect(c(slots:{}).valid,isFalse);
    expect(c(weekdays:[]).valid,isFalse);
    expect(c(custom:[]).valid,isFalse);
    expect(c().covers(DateTime(2024,12,31)),isFalse);
    expect(c(end:DateTime(2025,1,20)).covers(DateTime(2025,1,21)),isFalse);
    expect(c().covers(DateTime(2025,1,1)),isTrue);
    for(final p in WorkPattern.values){
      final contract=c(pattern:p);
      expect(contract.valid,isTrue);
      expect(patternLabel(p),isNotEmpty);
      expect(planContract(contract,DateTime(2025,1,1),14,[]),isNotEmpty);
    }
    expect(planContract(c(),DateTime(2025,1,1),0,[]),isEmpty);
    final plans=planContract(c(),DateTime(2025,1,1),7,[]);
    expect(planContract(c(),DateTime(2025,1,1),7,plans),isEmpty);
  });
  test('French contract dates reject impossible days and unrelated dates',(){
    expect(parseContractDate('Date de début : 01/02/2025',ending:false),DateTime(2025,2,1));
    expect(parseContractDate('Date de fin : 28/02/2025',ending:true),DateTime(2025,2,28));
    expect(parseContractDate('Date de fin : 31/02/2025',ending:true),isNull);
    expect(parseContractDate('Date de fin : 28/13/2025',ending:true),isNull);
    expect(parseContractDate('Date de fin : 01/01/1999',ending:true),isNull);
  });
  test('manual meal and hourly overrides keep base and allowance separate',(){
    final s=Shift(id:'x',day:DateTime(2025,1,2),kind:ShiftKind.other,start:540,end:1020,pause:60,rateCents:1500,contractId:'c',rateOverride:true,mealCents:700,coldEligible:false);
    final a=estimatePay(s,c());
    expect(a.base,10500);expect(a.meal,700);expect(a.cold,0);expect(a.minutes,420);
    final sum=a+a;expect(sum.meal,1400);expect(sum.gross,21000);
  });
}
