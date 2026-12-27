import 'dart:convert';
import 'dart:io';
import 'shift.dart';

const bundledRules='''{"schema":1,"revision":1,"published":"2026-12-27","smicUntil":"2027-01-01","smic":{"2024-11-01":1188,"2026-01-01":1202,"2026-06-01":1231,"2026-12-01":1251},"tax":{"2025":{"minimum":50900,"maximum":1455500,"meal":545,"mileage":[[0.529,0.316,1065,0.370],[0.606,0.340,1330,0.407],[0.636,0.357,1395,0.427],[0.665,0.374,1457,0.447],[0.697,0.394,1515,0.470]]}},"sources":["https://www.service-public.gouv.fr/particuliers/actualites/A17008","https://simulateur-ir-ifi.impots.gouv.fr/calcul_impot/2026/aides/frais.htm","https://www.impots.gouv.fr/particulier/frais-de-transport","https://www.impots.gouv.fr/particulier/frais-de-repas"]}''';
class FrenchRules {
  final int revision;
  final String published,smicUntil;
  final Map<String,int> rates;
  final Map<int,Map<String,dynamic>> tax;
  const FrenchRules(this.revision,this.published,this.smicUntil,this.rates,this.tax);
  factory FrenchRules.parse(String raw){
    if(raw.length>64000)throw const FormatException('Rules too large');
    final j=jsonDecode(raw) as Map<String,dynamic>;
    bool date(String s)=>RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)&&DateTime.tryParse(s)!=null&&dateKey(DateTime.parse(s))==s;
    final revision=j['revision'] as int,published=j['published'] as String,until=j['smicUntil'] as String;
    if(j['schema']!=1||revision<1||!date(published)||!date(until)||until.compareTo(published)<=0)throw const FormatException('Invalid rules');
    final rates=Map<String,int>.from(j['smic'] as Map);
    if(rates.isEmpty||rates.length>200||rates.entries.any((e)=>!date(e.key)||e.key.compareTo(until)>=0||e.value<100||e.value>100000))throw const FormatException('Invalid SMIC');
    final taxes=<int,Map<String,dynamic>>{};
    final rawTax=j['tax'] as Map;
    if(rawTax.length>30)throw const FormatException('Tax rules too large');
    for(final e in rawTax.entries){
      final year=int.parse(e.key as String);final t=Map<String,dynamic>.from(e.value as Map);
      final min=t['minimum'] as int,max=t['maximum'] as int,meal=t['meal'] as int;
      final rows=t['mileage'] as List;
      if(year<2000||year>2100||min<0||max<min||max>100000000||meal<0||meal>100000||rows.length!=5)throw const FormatException('Invalid tax rule');
      for(final row in rows){if(row is! List||row.length!=4||row.any((n)=>n is! num||!n.isFinite||n<0)||[0,1,3].any((i)=>(row[i] as num)>5)||(row[2] as num)>100000)throw const FormatException('Invalid mileage');}
      taxes[year]=t;
    }
    final sources=j['sources'] as List;
    if(sources.isEmpty||sources.any((x)=>x is! String||!x.startsWith('https://')))throw const FormatException('Missing source');
    return FrenchRules(revision,published,until,rates,taxes);
  }
  int? smic(DateTime day){
    final key=dateKey(day);if(key.compareTo(smicUntil)>=0)return null;
    final valid=rates.keys.where((x)=>x.compareTo(key)<=0).toList()..sort();
    return valid.isEmpty?null:rates[valid.last];
  }
}
FrenchRules frenchRules=FrenchRules.parse(bundledRules);
bool installFrenchRules(String raw){
  final next=FrenchRules.parse(raw);
  if(next.revision<frenchRules.revision)return false;
  frenchRules=next;return true;
}
Future<String> downloadFrenchRules()async{
  final client=HttpClient()..connectionTimeout=const Duration(seconds:8);
  try{
    final req=await client.getUrl(Uri.parse('https://raw.githubusercontent.com/SDINAHET/Shiftora/refs/heads/feat/android-beta-v0.11-consolidation/rules/fr.json'));
    req.followRedirects=false;
    final res=await req.close().timeout(const Duration(seconds:12));
    if(res.statusCode!=200)throw const HttpException('Rules unavailable');
    final bytes=<int>[];
    await for(final chunk in res.timeout(const Duration(seconds:12))){if(bytes.length+chunk.length>64000)throw const FormatException('Rules too large');bytes.addAll(chunk);}
    final raw=utf8.decode(bytes);FrenchRules.parse(raw);return raw;
  }finally{client.close(force:true);}
}
int? smicReference(DateTime day)=>frenchRules.smic(day);
bool hasTaxRules(int year)=>frenchRules.tax.containsKey(year);
int? mealRule(int year)=>frenchRules.tax[year]?['meal'] as int?;
int? standardDeduction(int year,int taxableCents){
  final t=frenchRules.tax[year];if(t==null||taxableCents<0)return null;
  return (taxableCents/10).round().clamp(t['minimum'] as int,t['maximum'] as int).clamp(0,taxableCents).toInt();
}
int? mileageAllowance(int year,double km,int cv,{bool electric=false}){
  final t=frenchRules.tax[year];if(t==null||!km.isFinite||km<0||km>1000000||cv<1||cv>99)return null;
  final a=(t['mileage'] as List)[(cv-3).clamp(0,4).toInt()] as List;
  final euros=km<=5000?km*(a[0] as num):km<=20000?km*(a[1] as num)+(a[2] as num):km*(a[3] as num);
  return (euros*(electric?1.2:1)*100).round();
}
(int,int) interimAllowances(int gross,int ifmPercent,int iccpPercent){
  if(gross<0||ifmPercent<0||iccpPercent<0||ifmPercent>100||iccpPercent>100)throw ArgumentError('Invalid allowance');
  final ifm=(gross*ifmPercent/100).round();
  return (ifm,((gross+ifm)*iccpPercent/100).round());
}
