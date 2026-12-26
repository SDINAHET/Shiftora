import 'package:flutter_test/flutter_test.dart';
import 'package:shiftora/shift.dart';

void main() {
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
}
