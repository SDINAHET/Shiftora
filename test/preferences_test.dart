import 'package:flutter_test/flutter_test.dart';
import 'package:shiftora/preferences.dart';
import 'package:shiftora/contract.dart';
import 'package:shiftora/i18n.dart';
import 'package:shiftora/i18n_extra.dart';
import 'package:shiftora/i18n_priority.dart';
void main(){
  test('20 distinct languages and partial locale placeholders',(){
    expect(languageNames.length,20);
    expect(extraLanguageCodes.length,17);
    final regex=RegExp(r'\{\d+\}');
    for(final e in extraTranslations.entries){
      expect(e.value.length,17);
      expect(translations.containsKey(e.key),isTrue,reason:e.key);
      for(final v in e.value){
        expect(v.trim(),isNotEmpty);
        expect(regex.allMatches(v).map((m)=>m[0]).toSet(),regex.allMatches(e.key).map((m)=>m[0]).toSet());
      }
    }
  });
  test('priority translations preserve placeholders and improve catalog coverage',(){
    final regex=RegExp(r'\{\d+\}');
    for(final e in priorityTranslations.entries){
      expect(e.value.length,3,reason:e.key);
      expect(translations.containsKey(e.key),isTrue,reason:e.key);
      for(final v in e.value){
        expect(v.trim(),isNotEmpty);
        expect(regex.allMatches(v).map((m)=>m[0]).toSet(),regex.allMatches(e.key).map((m)=>m[0]).toSet(),reason:e.key);
      }
    }
    expect(translations.keys.every((k)=>priorityTranslations.containsKey(k)||extraTranslations.containsKey(k)),isTrue);
    for(final code in ['de','it','pt'])expect(catalogCoverage(code),100);
    for(final code in languageNames.keys)expect(catalogCoverage(code),inInclusiveRange(1,100));
    expect(catalogCoverage('fr'),100);
  });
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
