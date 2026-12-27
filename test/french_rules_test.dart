import 'package:flutter_test/flutter_test.dart';
import 'package:shiftora/french_rules.dart';
import 'package:shiftora/preferences.dart';
import 'package:shiftora/calendar_export.dart';
import 'package:shiftora/shift.dart';
void main(){
 test('SMIC historical periods and unknown future',(){
  expect(smicReference(DateTime(2024,10,31)),isNull);
  expect(smicReference(DateTime(2024,11,1)),1188);
  expect(smicReference(DateTime(2025,12,31)),1188);
  expect(smicReference(DateTime(2026,1,1)),1202);
  expect(smicReference(DateTime(2026,5,31)),1202);
  expect(smicReference(DateTime(2026,6,1)),1231);
  expect(smicReference(DateTime(2026,11,30)),1231);
  expect(smicReference(DateTime(2026,12,1)),1251);
  expect(smicReference(DateTime(2027,1,1)),isNull);
 });
 test('deduction caps and unknown tax year',(){
  expect(standardDeduction(2025,30000),30000);
  expect(standardDeduction(2025,500000),50900);
  expect(standardDeduction(2025,2500000),250000);
  expect(standardDeduction(2025,20000000),1455500);
  expect(standardDeduction(2026,2500000),isNull);
 });
 test('mileage brackets and electric multiplier',(){
  expect(mileageAllowance(2025,5000,5),318000);
  expect(mileageAllowance(2025,10000,5),496500);
  expect(mileageAllowance(2025,25000,5),1067500);
  expect(mileageAllowance(2025,10000,5,electric:true),595800);
  expect(mileageAllowance(2025,-1,5),isNull);
  expect(mileageAllowance(2026,10000,5),isNull);
 });
 test('interim amounts, ICCP includes IFM',(){
  expect(interimAllowances(200000,10,10),(20000,22000));
  expect(interimAllowances(200000,0,10),(0,20000));
  expect(()=>interimAllowances(200000,-1,10),throwsArgumentError);
 });
 test('region date formats',(){
  final d=DateTime(2026,12,27);
  expect(formatDateForRegion(d,'FR'),'27/12/2026');
  expect(formatDateForRegion(d,'US'),'12/27/2026');
  expect(formatDateForRegion(d,'DE'),'27.12.2026');
  expect(formatDateForRegion(d,'CA'),'2026-12-27');
 });
 test('ICS exports night shifts, escapes descriptions and folds long lines',(){
  final s=Shift(id:'n',day:DateTime(2026,12,27),kind:ShiftKind.night,start:1260,end:300,pause:30,rateCents:1251);
  final ics=calendarIcs([s],title:(_)=>'Nuit, usine; étude',now:DateTime.utc(2026));
  expect(ics,contains('BEGIN:VCALENDAR\r\n'));
  expect(ics,contains(r'Nuit\, usine\; étude'));
  expect(ics,contains('DTEND:'));
  expect(calendarIcs([s],title:(_)=>List.filled(90,'é').join()),contains('\r\n '));
 });
}
