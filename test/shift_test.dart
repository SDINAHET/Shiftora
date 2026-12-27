import 'package:flutter_test/flutter_test.dart';
import 'package:shiftora/shift.dart';
import 'package:shiftora/contract.dart';

void main() {
  test('manual meal amount is retained, copied and kept separate from gross',(){
    final s=Shift(id:'meal',day:DateTime(2027,1,1),kind:ShiftKind.evening,start:780,end:1260,pause:30,rateCents:1250,mealCents:650);
    final restored=Shift.fromJson(s.toJson());
    expect(restored.mealCents,650);
    expect(recordFromPlan(restored,'actual').mealCents,650);
    expect(estimatePay(restored,null).meal,650);
    expect(estimatePay(restored,null).gross,9375);
    expect(estimatePay(Shift.fromJson(s.toJson()..['mealEligible']=false),null).meal,0);
    expect(estimatePay(Shift.fromJson(s.toJson()..remove('mealCents')),null).meal,0);
    expect(validShift(Shift.fromJson(s.toJson()..['mealCents']=-1)),isFalse);
  });
  test('day shift subtracts unpaid breaks and calculates gross cents', () {
    final shift = Shift(id: 'test', day: DateTime(2027,1,1), kind: ShiftKind.morning,
      start: 300, end: 780, pause: 30, rateCents: 1250);
    expect(shift.paidMinutes, 450);
    expect(shift.grossCents, 9375);
  });
  test('overnight shift and JSON roundtrip', () {
    final shift = Shift(id: 'night', day: DateTime(2027,1,31), kind: ShiftKind.night,
      start: 1320, end: 360, pause: 30, rateCents: 1400);
    final restored = Shift.fromJson(shift.toJson());
    expect(restored.durationMinutes, 480);
    expect(restored.paidMinutes, 450);
    expect(restored.grossCents, 10500);
    expect(dateKey(restored.day), '2027-01-31');
  });
  test('rotation respects existing planned days and repeats across month', () {
    final start = DateTime(2027,1,29);
    final planned = Shift(id:'existing',day:start,kind:ShiftKind.other,start:600,end:660,pause:0,rateCents:1250);
    final result = generateRotation(start:start,days:8,rotation:rotations[1],rateCents:1250,pause:30,existing:[planned]);
    expect(result.length,5);
    expect(result.every((s)=>dateKey(s.day)!=dateKey(start)),isTrue);
    expect(result.where((s)=>s.kind==ShiftKind.night).length,2);
    expect(result.every((s)=>s.paidMinutes==450),isTrue);
    expect(shiftsCsv(result),contains('2027-02-02'));
  });
  test('legacy record defaults to planned and elapsed override survives JSON', () {
    final s=Shift(id:'clock',day:DateTime(2027,3,28),kind:ShiftKind.other,start:60,end:240,pause:10,rateCents:1200,recorded:true,elapsedMinutes:120);
    final restored=Shift.fromJson(s.toJson());
    expect(restored.recorded,isTrue);
    expect(restored.paidMinutes,110);
    final old=s.toJson()..remove('recorded')..remove('elapsedMinutes');
    expect(Shift.fromJson(old).recorded,isFalse);
  });
  test('manual actual record never overlaps its planned counterpart', () {
    final plan=Shift(id:'p',day:DateTime(2027,1,1),kind:ShiftKind.night,start:1320,end:360,pause:30,rateCents:1500);
    final actual=recordFromPlan(plan,'actual-a');
    expect(actual.recorded,isTrue);
    expect(overlaps(plan,actual),isFalse);
    expect(overlaps(actual,recordFromPlan(plan,'actual-b')),isTrue);
    final next=Shift(id:'next',day:DateTime(2027,1,2),kind:ShiftKind.morning,start:300,end:480,pause:0,rateCents:1500,recorded:true);
    expect(overlaps(actual,next),isTrue);
    expect(validShift(actual),isTrue);
  });
}
