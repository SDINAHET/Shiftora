import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

const currencies=['EUR','USD','GBP','CAD','CHF'];
class DisplayPreferences extends InheritedWidget {
  final String language,currency,region;
  final int weekStart;
  final bool motion;
  final ThemeMode appearance;
  final ValueChanged<String> setLanguage,setCurrency;
  final ValueChanged<String>? setRegion;
  final ValueChanged<int> setWeekStart;
  final ValueChanged<bool> setMotion;
  final ValueChanged<ThemeMode> setAppearance;
  const DisplayPreferences({super.key,required super.child,required this.language,required this.currency,this.region="system",this.setRegion,required this.weekStart,required this.motion,required this.appearance,required this.setLanguage,required this.setCurrency,required this.setWeekStart,required this.setMotion,required this.setAppearance});
  static DisplayPreferences? maybeOf(BuildContext context)=>context.dependOnInheritedWidgetOfExactType<DisplayPreferences>();
  @override
  bool updateShouldNotify(DisplayPreferences old)=>old.region!=region||old.language!=language||old.currency!=currency||old.weekStart!=weekStart||old.motion!=motion||old.appearance!=appearance;
}
String money(BuildContext context,int cents){
  final currency=DisplayPreferences.maybeOf(context)?.currency??'EUR';
  final locale=Localizations.localeOf(context).languageCode;
  return NumberFormat.simpleCurrency(locale:locale,name:currency,decimalDigits:2).format(cents/100);
}
int weekOffset(DateTime day,int start)=>(day.weekday-start+7)%7;
bool motionEnabled(BuildContext context)=>(DisplayPreferences.maybeOf(context)?.motion??true)&&!MediaQuery.of(context).disableAnimations;

const regions={'system':'System','FR':'France','GB':'United Kingdom','US':'United States','DE':'Deutschland','IT':'Italia','PT':'Portugal','ES':'España','CA':'Canada','CH':'Schweiz / Suisse','BE':'Belgique / België'};
String effectiveRegion(BuildContext context){
  final p=DisplayPreferences.maybeOf(context);
  if(p!=null&&p.region!='system')return p.region;
  final platform=WidgetsBinding.instance.platformDispatcher.locale;
  return platform.countryCode??Localizations.localeOf(context).countryCode??'';
}
bool frenchPayroll(BuildContext context)=>effectiveRegion(context)=='FR'&&(DisplayPreferences.maybeOf(context)?.currency??'EUR')=='EUR';
String formatDateForRegion(DateTime day,String region){
  String two(int v)=>v.toString().padLeft(2,'0');
  if(region=='US')return '${two(day.month)}/${two(day.day)}/${day.year}';
  if(region=='DE'||region=='CH')return '${two(day.day)}.${two(day.month)}.${day.year}';
  if(region=='CA')return '${day.year}-${two(day.month)}-${two(day.day)}';
  return '${two(day.day)}/${two(day.month)}/${day.year}';
}
String displayDate(BuildContext context,DateTime day){
  final country=effectiveRegion(context);
  return country.isEmpty?MaterialLocalizations.of(context).formatCompactDate(day):formatDateForRegion(day,country);
}
