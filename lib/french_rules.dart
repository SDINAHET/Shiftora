/// Verified mainland France historical reference rates, in cents/hour.
/// This table is a snapshot, not an automatic legal update.
int? smicReference(DateTime day){
  final d=DateTime(day.year,day.month,day.day);
  if(d.isBefore(DateTime(2024,11,1))||!d.isBefore(DateTime(2027,1,1)))return null;
  if(!d.isBefore(DateTime(2026,12,1)))return 1251;
  if(!d.isBefore(DateTime(2026,6,1)))return 1231;
  if(!d.isBefore(DateTime(2026,1,1)))return 1202;
  return 1188;
}
/// 2025 earnings, 2026 declaration. Not income tax or household calculation.
int? standardDeduction(int year,int taxableCents){
  if(year!=2025||taxableCents<0)return null;
  return (taxableCents/10).round().clamp(50900,1455500).clamp(0,taxableCents).toInt();
}
/// Annual per-vehicle mileage, for 2025 earnings only. Includes fuel.
int? mileageAllowance(int year,double km,int cv,{bool electric=false}){
  if(year!=2025||!km.isFinite||km<0||km>1000000||cv<1||cv>99)return null;
  final a=switch(cv){<=3=>(.529,.316,1065,.370),4=>(.606,.340,1330,.407),5=>(.636,.357,1395,.427),6=>(.665,.374,1457,.447),_=>(.697,.394,1515,.470)};
  final euros=km<=5000?km*a.$1:km<=20000?km*a.$2+a.$3:km*a.$4;
  return (euros*(electric?1.2:1)*100).round();
}
/// Accrued estimate, not necessarily payable at the end of the mission.
(int,int) interimAllowances(int gross,int ifmPercent,int iccpPercent){
  if(gross<0||ifmPercent<0||iccpPercent<0||ifmPercent>100||iccpPercent>100)throw ArgumentError('Invalid allowance');
  final ifm=(gross*ifmPercent/100).round();
  return (ifm,((gross+ifm)*iccpPercent/100).round());
}
