import 'shift.dart';
import 'french_rules.dart';

enum MealMode { none, receipt, noCanteenNoReceipt, canteenCap, manual }

/// All money in cents. A tax year without a verified reference needs explicit input.
int? homeMealReference(int year) => mealRule(year);
int? parseMoney(String text){
  final n=double.tryParse(text.trim().replaceAll(',','.'));
  return n==null||!n.isFinite||n<0||n>100000?(null):(n*100).round();
}
class DailyExpense {
  final String day;
  final MealMode mode;
  final int price, employer, cap, manual, travel, other;
  const DailyExpense({required this.day,this.mode=MealMode.none,this.price=0,this.employer=0,this.cap=0,this.manual=0,this.travel=0,this.other=0});
  bool get valid=>RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day)&&DateTime.tryParse(day)!=null&&dateKey(DateTime.parse(day))==day&&[price,employer,cap,manual,travel,other].every((n)=>n>=0&&n<=10000000);
  int? meal(int? reference){
    if(mode==MealMode.none)return 0;
    if(mode==MealMode.manual)return manual;
    if(reference==null||reference<0)return null;
    final base=switch(mode){
      MealMode.receipt=>price-reference,
      MealMode.noCanteenNoReceipt=>reference,
      MealMode.canteenCap=>(price<cap?price:cap)-reference,
      _=>0,
    };
    return (base-employer).clamp(0,10000000).toInt();
  }
  Map<String,Object> toJson()=>{'day':day,'mode':mode.name,'price':price,'employer':employer,'cap':cap,'manual':manual,'travel':travel,'other':other};
  factory DailyExpense.fromJson(Map<String,dynamic> j)=>DailyExpense(day:j['day'] as String,mode:MealMode.values.byName(j['mode'] as String),price:j['price'] as int,employer:j['employer'] as int,cap:j['cap'] as int,manual:j['manual'] as int,travel:j['travel'] as int,other:j['other'] as int);
}
class ExpenseLedger {
  final Map<String,DailyExpense> days;
  final Map<int,int> references;
  const ExpenseLedger({this.days=const{},this.references=const{}});
  int? reference(int year)=>references[year]??homeMealReference(year);
  ExpenseLedger withDay(DailyExpense day)=>ExpenseLedger(days:{...days,day.day:day},references:references);
  ExpenseLedger withoutDay(String day)=>ExpenseLedger(days:{for(final e in days.entries)if(e.key!=day)e.key:e.value},references:references);
  ExpenseLedger withReference(int year,int value)=>ExpenseLedger(days:days,references:{...references,year:value});
  Map<String,Object> toJson()=>{'days':days.values.map((d)=>d.toJson()).toList(),'references':{for(final e in references.entries)e.key.toString():e.value}};
  factory ExpenseLedger.fromJson(Map<String,dynamic> j){
    final days=(j['days'] as List? ?? []).map((e)=>DailyExpense.fromJson(Map<String,dynamic>.from(e as Map))).toList();
    final refs={for(final e in (j['references'] as Map? ?? {}).entries)int.parse(e.key as String):e.value as int};
    if(days.length>40000||days.any((d)=>!d.valid)||days.map((d)=>d.day).toSet().length!=days.length||refs.entries.any((e)=>e.key<2000||e.key>2100||e.value<0||e.value>10000000))throw const FormatException('Invalid expense ledger');
    return ExpenseLedger(days:{for(final d in days)d.day:d},references:refs);
  }
  /// Unique start dates of actual work: simultaneous contracts do not duplicate meals.
  List<String> workedDays(Iterable<Shift> shifts,int year)=>({for(final s in shifts)if(s.recorded&&s.day.year==year&&s.paidMinutes>0)dateKey(s.day)}.toList()..sort());
  ExpenseTotals totals(Iterable<Shift> shifts,int year){
    var meal=0,travel=0,other=0,confirmed=0,unresolved=0;
    for(final day in workedDays(shifts,year)){
      final e=days[day];if(e==null)continue;
      final m=e.meal(reference(year));if(m==null){unresolved++;}else{meal+=m;confirmed++;}
      travel+=e.travel;other+=e.other;
    }
    return ExpenseTotals(meal,travel,other,confirmed,unresolved);
  }
}
class ExpenseTotals {
  final int meals,travel,other,confirmed,unresolved;
  const ExpenseTotals(this.meals,this.travel,this.other,this.confirmed,this.unresolved);
  int get total=>meals+travel+other;
}
