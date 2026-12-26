import 'package:flutter_test/flutter_test.dart';
import 'package:shiftora/preferences.dart';
import 'package:shiftora/contract.dart';
import 'package:shiftora/i18n.dart';
void main(){
  test('week starts Monday or Sunday across years',(){
    expect(weekOffset(DateTime(2026,12,27),1),6);
    expect(weekOffset(DateTime(2026,12,27),7),0);
    expect(weekOffset(DateTime(2026,12,28),7),1);
  });
  test('all translation pairs nonempty and preserve placeholders',(){
    final regex=RegExp(r'\{\d+\}');
    for(final e in translations.entries){
      expect(e.value.length,2);
      final keys=regex.allMatches(e.key).map((m)=>m[0]).toSet();
      for(final v in e.value){expect(v.trim(),isNotEmpty);expect(regex.allMatches(v).map((m)=>m[0]).toSet(),keys,reason:e.key);}
    }
  });
  test('French English Spanish hourly labels',(){
    expect(parseHourlyRate('Taux horaire brut : 12,50 €'),1250);
    expect(parseHourlyRate(r'Hourly rate: £15.20'),1520);
    expect(parseHourlyRate('Tarifa por hora: 14,25 €'),1425);
    expect(parseHourlyRate('Hourly rate: 12.345'),isNull);
  });
}
