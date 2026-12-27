import 'package:flutter_test/flutter_test.dart';
import 'package:shiftora/contract.dart';
import 'package:shiftora/payroll.dart';
import 'package:shiftora/shift.dart';
import 'package:shiftora/french_rules.dart';

WorkContract contract(String id,{String employer='Agence',int distance=20000})=>WorkContract(id:id,name:'Mission $id',employer:employer,start:DateTime(2026),pattern:WorkPattern.weekday,rates:[RateChange(DateTime(2026),1200)],slots:defaultSlots,sundayPercent:50,holidayPercent:100,frenchHolidays:true,overtimeFrom:35,overtimeSecond:43,overtimePercent:25,overtimeSecondPercent:50,commuteMeters:distance);
Shift work(String id,int day,{String c='a',bool actual=true,int start=480,int end=960,int pause=0})=>Shift(id:id,day:DateTime(2026,1,day),kind:ShiftKind.other,start:start,end:end,pause:pause,rateCents:1200,recorded:actual,contractId:c);
void main(){
  test('weekly tiers across shifts, isolated contracts and forecast streams',(){
    final c=contract('a'),b=contract('b');
    final shifts=[for(var d=5;d<=10;d++)work('s$d',d),work('b',10,c:'b'),work('planned',10,actual:false)];
    final p=payroll(shifts,[c,b]);
    expect(p['s5']!.overtime,0);
    expect(p['s9']!.overtime,1500); // 5 h at 25 %
    expect(p['s10']!.overtime,3900); // 3 h at 25%, 5 h at 50%
    expect(p['b']!.overtime,0);
    expect(p['planned']!.overtime,0);
  });
  test('night cross-midnight premium and proportional unpaid break',(){
    final s=work('night',3,start:1320,end:360,pause:60); // Sat to Sun
    final split=paidDays(s);
    expect(split.map((x)=>x.$2).reduce((a,b)=>a+b),420);
    final p=payroll([s],[contract('a')])[s.id]!;
    expect(p.sunday,3150);
    expect(p.gross,p.base+p.sunday);
    expect(frenchHoliday(DateTime(2026,4,6)),isTrue);
    expect(frenchHoliday(DateTime(2026,5,14)),isTrue);
    expect(frenchHoliday(DateTime(2027,3,29)),isTrue);
    expect(frenchHoliday(DateTime(2026,4,7)),isFalse);
    expect(payroll([work('holiday',1)],[contract('a')])['holiday']!.holiday,9600);
  });
  test('commutes only actual work, deduplicate identical employer route per day',(){
    final a=contract('a'),b=contract('b'),c=contract('c',employer:'Usine',distance:10000);
    final shifts=[work('m',5),work('s',5,c:'b'),work('x',5,c:'c'),work('later',6),work('plan',7,actual:false)];
    expect(commuteByEmployer(shifts,[a,b,c],2026),{'Agence':80000,'Usine':20000});
  });
  test('legacy defaults and new payroll settings serialize',(){
    final c=contract('a');
    final restored=WorkContract.fromJson(c.toJson());
    expect(restored.valid,isTrue);
    expect(restored.commuteMeters,20000);
    expect(restored.overtimePercent,25);
    expect(restored.frenchHolidays,isTrue);
    final old=c.toJson()..remove('commuteMeters')..remove('sundayPercent')..remove('overtimePercent')..remove('frenchHolidays');
    expect(WorkContract.fromJson(old).commuteMeters,0);
    expect(WorkContract.fromJson(old).sundayPercent,0);
  });
  test('rules catalog validates and rejects malformed/older snapshots',(){
    final rules=FrenchRules.parse(bundledRules);
    expect(rules.revision,1);
    expect(rules.smic(DateTime(2026,12,27)),1251);
    expect(rules.smic(DateTime(2027)),isNull);
    expect(()=>FrenchRules.parse(bundledRules.replaceFirst('1251','-1')),throwsFormatException);
    expect(()=>FrenchRules.parse('{}'),throwsA(anything));
    expect(()=>FrenchRules.parse(bundledRules.replaceFirst('0.529','9.0')),throwsFormatException);
  });
}
