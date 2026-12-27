import 'contract.dart';
import 'shift.dart';

/// National holidays, mainland France (excluding regional/local holidays).
bool frenchHoliday(DateTime d){
  if(const {101,501,508,714,815,1101,1111,1225}.contains(d.month*100+d.day))return true;
  final y=d.year,a=y%19,b=y~/100,c=y%100,e=b%4,f=(b+8)~/25,g=(b-f+1)~/3;
  final h=(19*a+b-b~/4-g+15)%30,l=(32+2*e+2*(c~/4)-h-c%4)%7,m=(a+11*h+22*l)~/451;
  final easter=DateTime.utc(y,(h+l-7*m+114)~/31,(h+l-7*m+114)%31+1);
  return [1,39,50].contains(DateTime.utc(y,d.month,d.day).difference(easter).inDays);
}
/// Paid minutes allocated proportionally across calendar dates, preserving the total.
List<(DateTime,int)> paidDays(Shift s){
  final nominal=s.end<s.start?s.end+1440-s.start:s.end-s.start;
  if(nominal<=0||s.paidMinutes<=0)return [];
  final first=DateTime(s.day.year,s.day.month,s.day.day);
  final firstMinutes=(s.paidMinutes*(1440-s.start).clamp(0,nominal)/nominal).round();
  return [(first,firstMinutes),if(firstMinutes<s.paidMinutes)(DateTime(first.year,first.month,first.day+1),s.paidMinutes-firstMinutes)];
}
DateTime monday(DateTime d)=>DateTime(d.year,d.month,d.day-d.weekday+1);
int bandMinutes(int before,int n,int lower,int upper){
  final from=before.clamp(lower,upper);
  final to=(before+n).clamp(lower,upper);
  return (to-from).toInt();
}
/// Independent per-contract, per-week, per actual/planned stream. Configured premiums
/// are additive estimates, not a statutory payroll engine.
Map<String,Pay> payroll(Iterable<Shift> source,Iterable<WorkContract> contracts){
  final byId={for(final c in contracts)c.id:c};
  final weeks=<(String,String,bool),int>{};
  final result=<String,Pay>{};
  final list=source.toList()..sort((a,b)=>shiftStart(a).compareTo(shiftStart(b)));
  for(final s in list){
    final c=byId[s.contractId];final base=estimatePay(s,c);
    if(c==null){result[s.id]=base;continue;}
    final rate=s.rateOverride?s.rateCents:c.rateOn(s.day);
    var sunday=0.0,holiday=0.0,overtime=0.0;
    for(final (day,n) in paidDays(s)){
      if(day.weekday==7)sunday+=n*rate*c.sundayPercent/6000;
      if(c.frenchHolidays&&frenchHoliday(day))holiday+=n*rate*c.holidayPercent/6000;
      final key=(c.id,dateKey(monday(day)),s.recorded);
      final before=weeks[key]??0;
      final a=bandMinutes(before,n,c.overtimeFrom*60,c.overtimeSecond*60);
      final b=bandMinutes(before,n,c.overtimeSecond*60,1000000000);
      overtime+=(a*c.overtimePercent+b*c.overtimeSecondPercent)*rate/6000;
      weeks[key]=before+n;
    }
    result[s.id]=base+Pay(sunday:sunday.round(),holiday:holiday.round(),overtime:overtime.round());
  }
  return result;
}
/// One proposed round trip per actual day and contract (site). User verifies
/// multiple sites and routes; same employer/identical distances are deduplicated.
Map<String,int> commuteByEmployer(Iterable<Shift> source,Iterable<WorkContract> contracts,int year){
  final byId={for(final c in contracts)c.id:c};
  final seen=<(String,String,int)>{};
  final result=<String,int>{};
  for(final s in source){
    if(!s.recorded||s.day.year!=year||s.paidMinutes<=0)continue;
    final c=byId[s.contractId];if(c==null||c.commuteMeters<=0)continue;
    final name=c.employer.trim().isEmpty?c.name:c.employer.trim();
    if(seen.add((dateKey(s.day),name.toLowerCase(),c.commuteMeters))){
      result[name]=(result[name]??0)+2*c.commuteMeters;
    }
  }
  return result;
}
