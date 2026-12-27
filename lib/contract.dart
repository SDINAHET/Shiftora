import 'shift.dart';

class RateChange {
  final DateTime from;
  final int cents;
  const RateChange(this.from,this.cents);
  Map<String,Object> toJson()=>{'from':dateKey(from),'cents':cents};
  factory RateChange.fromJson(Map<String,dynamic> j)=>RateChange(DateTime.parse(j['from'] as String),j['cents'] as int);
}

enum WorkPattern { weekday, twoShift, threeShift, fourFour, custom }
String patternLabel(WorkPattern p)=>switch(p){
  WorkPattern.weekday=>'Journée / bureau',
  WorkPattern.twoShift=>'2×8 (alternance 5/2)',
  WorkPattern.threeShift=>'3×8 (2/2/2/2)',
  WorkPattern.fourFour=>'4 jours / 4 repos',
  WorkPattern.custom=>'Cycle personnalisé',
};

class Slot {
  final int start,end,pause;
  const Slot(this.start,this.end,this.pause);
  int get duration=>end<start?end+1440-start:end-start;
  bool get valid=>start>=0&&start<1440&&end>=0&&end<1440&&duration>0&&pause>=0&&pause<duration;
  Map<String,Object> toJson()=>{'start':start,'end':end,'pause':pause};
  factory Slot.fromJson(Map<String,dynamic> j)=>Slot(j['start'] as int,j['end'] as int,j['pause'] as int);
}

class WorkContract {
  final String id,name,employer;
  final DateTime start;
  final DateTime? end;
  final WorkPattern pattern;
  final List<RateChange> rates;
  final Map<ShiftKind,Slot> slots;
  final List<int> weekdays; // ISO weekdays
  final List<ShiftKind?> custom;
  final int meal,coldPerHour,nightPerHour,nightPercent,nightStart,nightEnd,payDay,payTime,payOffset,ifmPercent,iccpPercent,sundayPercent,holidayPercent,overtimeFrom,overtimeSecond,overtimePercent,overtimeSecondPercent,commuteMeters;
  final bool frenchHolidays;
  const WorkContract({required this.id,required this.name,required this.employer,required this.start,this.end,
    required this.pattern,required this.rates,required this.slots,this.weekdays=const[1,2,3,4,5],
    this.custom=const[ShiftKind.morning,ShiftKind.morning,null],
    this.meal=0,this.coldPerHour=0,this.nightPerHour=0,this.nightPercent=0,
    this.nightStart=1260,this.nightEnd=360,this.payDay=12,this.payTime=540,this.payOffset=1,this.ifmPercent=0,this.iccpPercent=0,this.sundayPercent=0,this.holidayPercent=0,this.overtimeFrom=35,this.overtimeSecond=43,this.overtimePercent=0,this.overtimeSecondPercent=0,this.commuteMeters=0,this.frenchHolidays=false});
  bool covers(DateTime date){
    final d=dateKey(date);
    return d.compareTo(dateKey(start))>=0&&(end==null||d.compareTo(dateKey(end!))<=0);
  }
  int rateOn(DateTime date){
    final ordered=rates.toList()..sort((a,b)=>a.from.compareTo(b.from));
    var amount=ordered.first.cents;
    for(final r in ordered){if(dateKey(r.from).compareTo(dateKey(date))<=0)amount=r.cents;else{break;}}
    return amount;
  }
  DateTime paymentDate(DateTime earningMonth){
    final m=DateTime(earningMonth.year,earningMonth.month+payOffset);
    final max=DateTime(m.year,m.month+1,0).day;
    return DateTime(m.year,m.month,payDay.clamp(1,max).toInt(),payTime~/60,payTime%60);
  }
  Map<String,Object?> toJson()=>{'id':id,'name':name,'employer':employer,'start':dateKey(start),
    'end':end==null?null:dateKey(end!),'pattern':pattern.name,'rates':rates.map((r)=>r.toJson()).toList(),
    'slots':{for(final e in slots.entries)e.key.name:e.value.toJson()},'weekdays':weekdays,
    'custom':custom.map((k)=>k?.name).toList(),'meal':meal,'coldPerHour':coldPerHour,'nightPerHour':nightPerHour,
    'nightPercent':nightPercent,'nightStart':nightStart,'nightEnd':nightEnd,'payDay':payDay,'payTime':payTime,'payOffset':payOffset,'ifmPercent':ifmPercent,'iccpPercent':iccpPercent,'sundayPercent':sundayPercent,'holidayPercent':holidayPercent,'overtimeFrom':overtimeFrom,'overtimeSecond':overtimeSecond,'overtimePercent':overtimePercent,'overtimeSecondPercent':overtimeSecondPercent,'commuteMeters':commuteMeters,'frenchHolidays':frenchHolidays};
  factory WorkContract.fromJson(Map<String,dynamic> j)=>WorkContract(id:j['id'] as String,name:j['name'] as String,employer:j['employer'] as String,
    start:DateTime.parse(j['start'] as String),end:j['end']==null?null:DateTime.parse(j['end'] as String),
    pattern:WorkPattern.values.byName(j['pattern'] as String),
    rates:(j['rates'] as List).map((e)=>RateChange.fromJson(Map<String,dynamic>.from(e as Map))).toList(),
    slots:{for(final e in (j['slots'] as Map).entries)ShiftKind.values.byName(e.key as String):Slot.fromJson(Map<String,dynamic>.from(e.value as Map))},
    weekdays:List<int>.from(j['weekdays'] as List),custom:(j['custom'] as List).map((x)=>x==null?null:ShiftKind.values.byName(x as String)).toList(),
    meal:j['meal'] as int,coldPerHour:j['coldPerHour'] as int,nightPerHour:j['nightPerHour'] as int,nightPercent:j['nightPercent'] as int,
    nightStart:j['nightStart'] as int,nightEnd:j['nightEnd'] as int,payDay:j['payDay'] as int,payTime:j['payTime'] as int,payOffset:j['payOffset'] as int,ifmPercent:(j['ifmPercent'] as int?)??0,iccpPercent:(j['iccpPercent'] as int?)??0,sundayPercent:(j['sundayPercent'] as int?)??0,holidayPercent:(j['holidayPercent'] as int?)??0,overtimeFrom:(j['overtimeFrom'] as int?)??35,overtimeSecond:(j['overtimeSecond'] as int?)??43,overtimePercent:(j['overtimePercent'] as int?)??0,overtimeSecondPercent:(j['overtimeSecondPercent'] as int?)??0,commuteMeters:(j['commuteMeters'] as int?)??0,frenchHolidays:(j['frenchHolidays'] as bool?)??false);
  bool get valid=>id.isNotEmpty&&name.trim().isNotEmpty&&name.length<=120&&employer.length<=120&&start.year>=2000&&start.year<=2100
    &&(end==null||!end!.isBefore(start))&&rates.isNotEmpty&&rates.length<=100
    &&rates.any((r)=>dateKey(r.from)==dateKey(start))&&rates.every((r)=>r.cents>=0&&r.cents<=1000000&&!r.from.isBefore(start)&&(end==null||!r.from.isAfter(end!)))
    &&rates.map((r)=>dateKey(r.from)).toSet().length==rates.length
    &&ShiftKind.values.every((k)=>slots[k]?.valid==true)&&weekdays.isNotEmpty&&weekdays.every((d)=>d>=1&&d<=7)
    &&custom.isNotEmpty&&custom.length<=31&&meal>=0&&meal<=1000000&&coldPerHour>=0&&coldPerHour<=1000000&&nightPerHour>=0&&nightPerHour<=1000000
    &&nightPercent>=0&&nightPercent<=1000&&nightStart>=0&&nightStart<1440&&nightEnd>=0&&nightEnd<1440&&nightStart!=nightEnd
    &&payDay>=1&&payDay<=31&&payTime>=0&&payTime<1440&&(payOffset==0||payOffset==1)&&ifmPercent>=0&&ifmPercent<=100&&iccpPercent>=0&&iccpPercent<=100&&[sundayPercent,holidayPercent,overtimePercent,overtimeSecondPercent].every((v)=>v>=0&&v<=1000)&&overtimeFrom>=1&&overtimeFrom<=168&&overtimeSecond>=overtimeFrom&&overtimeSecond<=168&&commuteMeters>=0&&commuteMeters<=2000000;
}
const defaultSlots=<ShiftKind,Slot>{
  ShiftKind.other:Slot(540,1020,60),
  ShiftKind.morning:Slot(360,840,30),ShiftKind.evening:Slot(840,1320,30),ShiftKind.night:Slot(1320,360,30),
};
int calendarDays(DateTime a,DateTime b)=>DateTime.utc(b.year,b.month,b.day).difference(DateTime.utc(a.year,a.month,a.day)).inDays;
ShiftKind? kindOn(WorkContract c,DateTime day){
  if(!c.covers(day))return null;
  if(c.pattern==WorkPattern.weekday)return c.weekdays.contains(day.weekday)?ShiftKind.other:null;
  final cycle=switch(c.pattern){WorkPattern.twoShift=>rotations[0].pattern,WorkPattern.threeShift=>rotations[1].pattern,
    WorkPattern.fourFour=>rotations[2].pattern,WorkPattern.custom=>c.custom,WorkPattern.weekday=><ShiftKind?>[]};
  return cycle[calendarDays(c.start,day)%cycle.length];
}
List<Shift> planContract(WorkContract c,DateTime from,int days,List<Shift> existing){
  if(days<1||days>366||!c.valid)return [];
  final result=<Shift>[];
  for(var i=0;i<days;i++){
    final d=DateTime(from.year,from.month,from.day+i);final kind=kindOn(c,d);
    if(kind==null)continue;final slot=c.slots[kind]!;
    final s=Shift(id:'contract-${c.id}-${dateKey(d)}',day:d,kind:kind,start:slot.start,end:slot.end,pause:slot.pause,rateCents:c.rateOn(d),contractId:c.id);
    if([...existing,...result].any((e)=>e.id==s.id||overlaps(e,s)))continue;
    result.add(s);
  }
  return result;
}
class Pay {
  final int base,night,cold,meal,minutes,sunday,holiday,overtime;
  const Pay({this.base=0,this.night=0,this.cold=0,this.meal=0,this.minutes=0,this.sunday=0,this.holiday=0,this.overtime=0});
  int get gross=>base+night+cold+sunday+holiday+overtime;
  Pay operator +(Pay b)=>Pay(base:base+b.base,night:night+b.night,cold:cold+b.cold,meal:meal+b.meal,minutes:minutes+b.minutes,sunday:sunday+b.sunday,holiday:holiday+b.holiday,overtime:overtime+b.overtime);
}
/// Night overlap on the nominal clock; unpaid pause distributed proportionally.
int nightPaidMinutes(Shift s,WorkContract c){
  var count=0;final nominal=s.end<s.start?s.end+1440-s.start:s.end-s.start;
  if(nominal<=0)return 0;
  for(var i=0;i<nominal;i++){
    final minute=(s.start+i)%1440;
    if(c.nightStart<c.nightEnd?minute>=c.nightStart&&minute<c.nightEnd:minute>=c.nightStart||minute<c.nightEnd)count++;
  }
  return (count*s.paidMinutes/nominal).round();
}
Pay estimatePay(Shift s,WorkContract? c){
  final meal=s.mealEligible?(s.mealCents??c?.meal??0):0;
  if(c==null)return Pay(base:s.grossCents,meal:meal,minutes:s.paidMinutes);
  final rate=s.rateOverride?s.rateCents:c.rateOn(s.day);
  final night=nightPaidMinutes(s,c);
  return Pay(base:(s.paidMinutes*rate/60).round(),
    night:(night*(c.nightPerHour+rate*c.nightPercent/100)/60).round(),
    cold:s.coldEligible?(s.paidMinutes*c.coldPerHour/60).round():0,meal:meal,minutes:s.paidMinutes);
}
List<Shift> forecastShifts(List<Shift> all,DateTime month){
  final entries=all.where((s)=>s.day.year==month.year&&s.day.month==month.month).toList();
  final actual=entries.where((s)=>s.recorded).toList();
  // Any real entry for an overlapping planned time substitutes that planned shift.
  return [...actual,...entries.where((s)=>!s.recorded&&!actual.any((a)=>a.contractId==s.contractId&&shiftStart(s).isBefore(shiftEnd(a))&&shiftStart(a).isBefore(shiftEnd(s))))];
}
/// Only a labelled hourly rate is prefilled; OCR is never a source of truth.
int? parseHourlyRate(String text){
  final match=RegExp(r'(?:taux\s+horaire(?:\s+brut)?|salaire\s+horaire(?:\s+brut)?|(?:gross\s+)?hourly\s+(?:rate|pay|wage)|tarifa\s+(?:bruta\s+)?por\s+hora|salario\s+por\s+hora)\s*[:=]?\s*(?:€|\$|£|EUR|USD|GBP|CAD|CHF)?\s*(\d{1,4}(?:[,.]\d{1,2})?)(?![\d,.])',caseSensitive:false).firstMatch(text);
  final n=double.tryParse((match?.group(1)??'').replaceAll(',','.'));
  return n!=null&&n.isFinite&&n>=0&&n<=10000?(n*100).round():null;
}
DateTime? parseContractDate(String text,{required bool ending}){
  final label=ending?r'(?:date\s+de\s+fin|fin\s+de\s+mission|terme\s+du\s+contrat)':r'(?:date\s+de\s+d[ée]but|d[ée]but\s+de\s+mission|prise\s+de\s+poste)';
  final match=RegExp(label+r'\s*[:=]?\s*(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})',caseSensitive:false).firstMatch(text);
  if(match==null)return null;
  final day=int.parse(match[1]!);final month=int.parse(match[2]!);final year=int.parse(match[3]!);
  if(year<2000||year>2100||month<1||month>12||day<1||day>31)return null;
  final d=DateTime(year,month,day);
  return d.day==day&&d.month==month?d:null;
}
