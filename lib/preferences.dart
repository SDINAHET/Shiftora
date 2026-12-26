import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

const currencies=['EUR','USD','GBP','CAD','CHF'];
class DisplayPreferences extends InheritedWidget {
  final String language,currency;
  final int weekStart;
  final bool motion;
  final ThemeMode appearance;
  final ValueChanged<String> setLanguage,setCurrency;
  final ValueChanged<int> setWeekStart;
  final ValueChanged<bool> setMotion;
  final ValueChanged<ThemeMode> setAppearance;
  const DisplayPreferences({super.key,required super.child,required this.language,required this.currency,required this.weekStart,required this.motion,required this.appearance,required this.setLanguage,required this.setCurrency,required this.setWeekStart,required this.setMotion,required this.setAppearance});
  static DisplayPreferences? maybeOf(BuildContext context)=>context.dependOnInheritedWidgetOfExactType<DisplayPreferences>();
  @override
  bool updateShouldNotify(DisplayPreferences old)=>old.language!=language||old.currency!=currency||old.weekStart!=weekStart||old.motion!=motion||old.appearance!=appearance;
}
String money(BuildContext context,int cents){
  final currency=DisplayPreferences.maybeOf(context)?.currency??'EUR';
  final locale=Localizations.localeOf(context).languageCode;
  return NumberFormat.simpleCurrency(locale:locale,name:currency,decimalDigits:2).format(cents/100);
}
int weekOffset(DateTime day,int start)=>(day.weekday-start+7)%7;
bool motionEnabled(BuildContext context)=>(DisplayPreferences.maybeOf(context)?.motion??true)&&!MediaQuery.of(context).disableAnimations;
