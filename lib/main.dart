import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'shift.dart';
import 'i18n.dart';
import 'preferences.dart';
import 'contract.dart';
import 'contracts_ui.dart';
import 'brand.dart';
import 'expenses.dart';
import 'expenses_ui.dart';
import 'french_rules.dart';
import 'payroll.dart';
import 'calendar_export.dart';

const brand = Color(0xff24675e);

String kindLabel(BuildContext context,ShiftKind kind) => switch (kind) {
  ShiftKind.morning => tr(context,"Matin"),
  ShiftKind.evening => tr(context,"Après-midi"),
  ShiftKind.night => tr(context,"Nuit"),
  ShiftKind.other => tr(context,"Autre"),
};

Color kindColor(ShiftKind kind) => switch (kind) {
  ShiftKind.morning => const Color(0xff38bdf8),
  ShiftKind.evening => const Color(0xfffbbf24),
  ShiftKind.night => const Color(0xffa78bfa),
  ShiftKind.other => const Color(0xff2dd4bf),
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final prefs = await SharedPreferences.getInstance();
  runApp(Shiftora(prefs: prefs));
}

class Shiftora extends StatefulWidget {
  final SharedPreferences prefs;
  const Shiftora({super.key, required this.prefs});
  @override
  State<Shiftora> createState()=>_ShiftoraState();
}
class _ShiftoraState extends State<Shiftora>{
  late ThemeMode appearance;
  late String language,currency,region;
  late int weekStart;
  late bool motion;
  @override
  void initState(){
    super.initState();
    language=widget.prefs.getString('shiftora.language')??'system';
    if(language!='system'&&!languageNames.containsKey(language))language='system';
    currency=widget.prefs.getString('shiftora.currency')??'EUR';
    region=widget.prefs.getString('shiftora.region')??'system';if(!regions.containsKey(region))region='system';
    if(!currencies.contains(currency))currency='EUR';
    weekStart=widget.prefs.getInt('shiftora.weekStart')==7?7:1;
    motion=widget.prefs.getBool('shiftora.motion')??true;
    appearance=ThemeMode.values.where((m)=>m.name==widget.prefs.getString('shiftora.theme')).firstOrNull??ThemeMode.system;
  }
  Future<void> setAppearance(ThemeMode mode)async{
    if(!mounted)return;
    setState(()=>appearance=mode);
    await widget.prefs.setString('shiftora.theme',mode.name);
  }

  void setLanguage(String value){setState(()=>language=value);widget.prefs.setString('shiftora.language',value);}
  void setRegion(String value){setState(()=>region=value);widget.prefs.setString('shiftora.region',value);}
  void setCurrency(String value){setState(()=>currency=value);widget.prefs.setString('shiftora.currency',value);}
  void setWeekStart(int value){setState(()=>weekStart=value);widget.prefs.setInt('shiftora.weekStart',value);}
  void setMotion(bool value){setState(()=>motion=value);widget.prefs.setBool('shiftora.motion',value);}

  ThemeData theme(Brightness brightness) {
    final dark=brightness==Brightness.dark;
    final colors = ColorScheme.fromSeed(seedColor: brand, brightness: brightness);
    final base=ThemeData(useMaterial3:true,colorScheme:colors,fontFamily:'Roboto');
    return base.copyWith(
      scaffoldBackgroundColor: dark ? const Color(0xff111c20) : const Color(0xfff3f5f6),
      appBarTheme: AppBarTheme(backgroundColor:dark?const Color(0xff111c20):const Color(0xfff3f5f6),surfaceTintColor:Colors.transparent,elevation:0,toolbarHeight:52),
      cardTheme: CardThemeData(color:dark?const Color(0xff1d2b30):Colors.white,elevation:0,margin:EdgeInsets.zero,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15))),
      inputDecorationTheme: InputDecorationTheme(filled:true,contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:12),border:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:BorderSide.none)),
      navigationBarTheme: NavigationBarThemeData(height:68,backgroundColor:dark?const Color(0xff1d2b30):Colors.white,indicatorColor:colors.secondaryContainer,indicatorShape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)),labelTextStyle:WidgetStateProperty.all(const TextStyle(fontSize:10.5,fontWeight:FontWeight.w600))),
      dividerTheme: DividerThemeData(color:colors.outlineVariant.withValues(alpha:.5),space:16),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Shiftora',
    debugShowCheckedModeBanner: false,
    locale: language=='system'?null:Locale(language),
    supportedLocales: [for(final code in languageNames.keys)Locale(code)],
    builder:(context,child)=>DisplayPreferences(language:language,currency:currency,region:region,setRegion:setRegion,weekStart:weekStart,motion:motion,appearance:appearance,setLanguage:setLanguage,setCurrency:setCurrency,setWeekStart:setWeekStart,setMotion:setMotion,setAppearance:setAppearance,child:child??const SizedBox()),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: theme(Brightness.light),
    darkTheme: theme(Brightness.dark),
    themeMode: appearance,
    home: CalendarScreen(prefs: widget.prefs,appearance:appearance,onAppearance:setAppearance),
  );
}

class CalendarScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final ThemeMode appearance;
  final ValueChanged<ThemeMode> onAppearance;
  const CalendarScreen({super.key, required this.prefs,required this.appearance,required this.onAppearance});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> with WidgetsBindingObserver {
  bool get extraLocale=>!['fr','en','es'].contains(Localizations.localeOf(context).languageCode);
  String get localeCode=>Localizations.localeOf(context).languageCode;
  List<String> get months=>extraLocale?[for(var m=1;m<=12;m++)DateFormat.MMMM(localeCode).format(DateTime(2024,m))]:[tr(context,"Janvier"),tr(context,"Février"),tr(context,"Mars"),tr(context,"Avril"),tr(context,"Mai"),tr(context,"Juin"),tr(context,"Juillet"),tr(context,"Août"),tr(context,"Septembre"),tr(context,"Octobre"),tr(context,"Novembre"),tr(context,"Décembre")];
  List<String> get weekdays=>extraLocale?[for(var i=1;i<=7;i++)DateFormat('EEE',localeCode).format(DateTime(2024,1,i))]:[tr(context,"Lun"),tr(context,"Mar"),tr(context,"Mer"),tr(context,"Jeu"),tr(context,"Ven"),tr(context,"Sam"),tr(context,"Dim")];
  int get weekStart=>DisplayPreferences.maybeOf(context)?.weekStart??1;
  late List<Shift> shifts;
  List<WorkContract> contracts=[];
  ExpenseLedger expenses=const ExpenseLedger();
  String? incomeContract;
  bool reminders=false;
  int reminderMinutes=30;
  DateTime selected = DateTime.now();
  bool selectionVisible=true;
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  int page = 0;
  bool saving = false;
  bool loadFailed = false;
  DateTime? activeStart;
  Timer? ticker;
  bool showRecorded = true;
  bool weekView = false;
  bool customDefaultRate=false;
  int defaultRate = 1250, defaultPause = 30, defaultMeal = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    try {
      final raw = widget.prefs.getString('shiftora.v2');
      final state = raw == null
          ? <String, dynamic>{'shifts': jsonDecode(widget.prefs.getString('shifts.v1') ?? '[]')}
          : Map<String, dynamic>.from(jsonDecode(raw) as Map);
      shifts = (state['shifts'] as List).map((e) => Shift.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      contracts=(state['contracts'] as List? ?? []).map((e)=>WorkContract.fromJson(Map<String,dynamic>.from(e as Map))).toList();
      if(contracts.any((c)=>!c.valid)) throw const FormatException('Contrat invalide');
      expenses=ExpenseLedger.fromJson(Map<String,dynamic>.from(state['expenses'] as Map? ?? {}));
      final active = state['activeStart'] as String?;
      activeStart = active == null ? null : DateTime.parse(active).toLocal();
    } catch (_) {
      shifts = [];
      loadFailed = true;
    }
    try {
      final defaults=jsonDecode(widget.prefs.getString('shiftora.defaults') ?? '{}') as Map;
      final rate=defaults['rate']; final pause=defaults['pause']; final meal=defaults['meal'];
      if(meal is int && meal>=0 && meal<=1000000) defaultMeal=meal;
      if(rate is int && rate>=0 && rate<=1000000){defaultRate=rate;customDefaultRate=true;}
      if(pause is int && pause>=0 && pause<480) defaultPause=pause;
    } catch(_) { /* Use safe defaults if only preferences are invalid. */ }
    try{final raw=widget.prefs.getString('shiftora.rulePack');if(raw!=null)installFrenchRules(raw);}catch(_){}
    if(widget.prefs.getBool('shiftora.autoRules')==true){
      final last=widget.prefs.getInt('shiftora.rulesChecked')??0;
      if(DateTime.now().millisecondsSinceEpoch-last>Duration.millisecondsPerDay*7)WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)unawaited(refreshRules(false));});
    }
    reminders=widget.prefs.getBool('shiftora.reminders')??false;
    reminderMinutes=(widget.prefs.getInt('shiftora.reminderMinutes')??30).clamp(5,120).toInt();
    WidgetsBinding.instance.addPostFrameCallback((_){if(mounted&&!loadFailed)unawaited(syncNative());});
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && activeStart != null && page == 2) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if(state==AppLifecycleState.resumed && mounted){setState((){});if(!loadFailed)unawaited(syncNative());}
  }

  Future<bool> persist(List<Shift> next, {DateTime? clockStart, bool changeClock = false, List<WorkContract>? nextContracts, ExpenseLedger? nextExpenses}) async {
    if (saving || loadFailed) return false;
    setState(() => saving = true);
    final nextClock = changeClock ? clockStart : activeStart;
    try {
      final success = await widget.prefs.setString('shiftora.v2', jsonEncode({
        'shifts': next.map((e) => e.toJson()).toList(),
        'activeStart': nextClock?.toUtc().toIso8601String(),
        'contracts': (nextContracts??contracts).map((c)=>c.toJson()).toList(),
        'expenses': (nextExpenses??expenses).toJson(),
      }));
      if (!success) throw StateError('Storage failure');
      if (mounted) setState(() { shifts = next; activeStart = nextClock; contracts=nextContracts??contracts; expenses=nextExpenses??expenses; });
      if(mounted)unawaited(syncNative());
      return true;
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context,"Impossible de sauvegarder. Réessayez."))));
      return false;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> syncNative()async{
    try{
      final now=DateTime.now();
      final times=shifts.where((s)=>!s.recorded&&shiftStart(s).isAfter(now)).map((s)=>shiftStart(s).millisecondsSinceEpoch).toSet().toList()..sort();
      await const MethodChannel('shiftora/schedule').invokeMethod<bool>('sync',{'times':times.take(366).toList(),'enabled':reminders,'minutes':reminderMinutes});
    }catch(_){/* Non-Android platforms still retain the planning locally. */}
  }
  Future<void> reminderSettings()async{
    var enabled=reminders; var minutes=reminderMinutes;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,update)=>AlertDialog(title:Text(tr(context,"Rappels de poste")),content:Column(mainAxisSize:MainAxisSize.min,children:[
      SwitchListTile(title:Text(tr(context,"Activer les rappels")),value:enabled,onChanged:(v)=>update(()=>enabled=v)),
      DropdownButtonFormField<int>(value:[5,15,30,60,120].contains(minutes)?minutes:30,items:[for(final n in [5,15,30,60,120])DropdownMenuItem(value:n,child:Text('$n min'))],onChanged:(v)=>update(()=>minutes=v??30)),
      Text(tr(context,"Les rappels Android sont approximatifs et dépendent des autorisations et de la batterie.")),
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(tr(context,"Annuler"))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(tr(context,"Enregistrer")))])));
    if(ok!=true||!mounted)return;
    await widget.prefs.setBool('shiftora.reminders',enabled);await widget.prefs.setInt('shiftora.reminderMinutes',minutes);
    if(!mounted)return;
    setState((){reminders=enabled;reminderMinutes=minutes;});
    if(enabled){try{await const MethodChannel('shiftora/schedule').invokeMethod<bool>('permission');}catch(_){}}
    await syncNative();
  }
  List<Shift> onDay(DateTime d) => shifts.where((s) => dateKey(s.day) == dateKey(d)).toList()..sort((a,b) => a.start.compareTo(b.start));
  List<Shift> get inMonth => shifts.where((s) => s.day.year == month.year && s.day.month == month.month).toList();

  int rateFor(DateTime date)=>!customDefaultRate&&frenchPayroll(context)?smicReference(date)??(date.year>=2027?1251:defaultRate):defaultRate;
  void moveMonth(int step) => setState(() {
    final target=DateTime(month.year,month.month+step);
    if(target.year<2000||target.year>2100)return;
    month=target;final now=DateTime.now();selected=now.year==month.year&&now.month==month.month?DateUtils.dateOnly(now):month;selectionVisible=false;
  });

  Future<void> edit([Shift? current]) async {
    if(current==null&&!selectionVisible){
      final d=await showDatePicker(context:context,initialDate:selected,firstDate:DateTime(2000),lastDate:DateTime(2100,12,31));
      if(d==null||!mounted)return;
      setState((){selected=d;selectionVisible=true;month=DateTime(d.year,d.month);});
    }
    final result = await showModalBottomSheet<Shift>(
      context: context, isScrollControlled: true,
      builder: (context) => ShiftEditor(day: current?.day ?? selected, current: current, defaultRate:rateFor(current?.day??selected),defaultPause:defaultPause,defaultMeal:defaultMeal,existing:shifts,contracts:contracts),
    );
    if (result != null && mounted) {
      await saveShift(result);
    }
  }

  Future<void> delete(Shift shift) async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(tr(context,"Supprimer ce poste ?")),
      content: Text(tr(context,"Le poste sera retiré du calendrier local.")),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(context,"Annuler"))),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr(context,"Supprimer"))),
      ],
    ));
    if (ok == true) await persist(shifts.where((s) => s.id != shift.id).toList());
  }

  WorkContract? contractOf(Shift s)=>contracts.where((c)=>c.id==s.contractId).firstOrNull;
  List<Shift>? _payShifts;
  List<WorkContract>? _payContracts;
  Map<String,Pay> _payCache={};
  Pay payOf(Shift s){
    if(!identical(_payShifts,shifts)||!identical(_payContracts,contracts)){
      _payShifts=shifts;_payContracts=contracts;_payCache=payroll(shifts,contracts);
    }
    return _payCache[s.id]??estimatePay(s,contractOf(s));
  }
  Pay total(Iterable<Shift> entries)=>entries.fold(const Pay(),(p,s)=>p+payOf(s));
  String payCsv(List<Shift> entries)=>[
    tr(context,"Date;Source;Début;Fin;Minutes payées;Base;Nuit;Froid;Dimanche;Fériés;Supplémentaires;Brut;Panier"),
    for(final s in entries) '${dateKey(s.day)};${s.recorded?tr(context,"Réel"):tr(context,"Prévu")};${clock(s.start)};${clock(s.end)};${s.paidMinutes};${money(context,payOf(s).base)};${money(context,payOf(s).night)};${money(context,payOf(s).cold)};${money(context,payOf(s).sunday)};${money(context,payOf(s).holiday)};${money(context,payOf(s).overtime)};${money(context,payOf(s).gross)};${money(context,payOf(s).meal)}',
  ].join('\n');
  Widget payDetails(Pay p)=>Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(tr(context,"Base : {0} · Nuit : {1} · Froid : {2}\nPaniers séparés : {3}",[money(context,p.base),money(context,p.night),money(context,p.cold),money(context,p.meal)])),
    if(p.sunday+p.holiday+p.overtime>0)Text(tr(context,"Dimanche : {0} · Fériés : {1} · Suppl. : {2}",[money(context,p.sunday),money(context,p.holiday),money(context,p.overtime)])),
  ]));
  Widget salaryCard(DateTime period){
    final actual=total(shifts.where((s)=>s.recorded&&s.day.year==period.year&&s.day.month==period.month));
    final forecast=total(forecastShifts(shifts,period));
    return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('${months[period.month-1]} ${period.year}',style:Theme.of(context).textTheme.titleMedium),
      const SizedBox(height:8),Text(money(context,forecast.gross),style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.bold)),
      Text(tr(context,"Brut projeté (réel + planning non remplacé)")),
      Text(tr(context,"Réel saisi : {0} · {1}",[money(context,actual.gross),hours(actual.minutes)])),
      payDetails(forecast),
    ])));
  }
  Widget paymentCard(WorkContract c){
    final now=DateTime.now();var period=DateTime(now.year,now.month-c.payOffset);
    final first=DateTime(c.start.year,c.start.month);if(period.isBefore(first))period=first;
    var target=c.paymentDate(period);
    if(target.isBefore(now)){period=DateTime(period.year,period.month+1);target=c.paymentDate(period);}
    if(c.end!=null&&period.isAfter(DateTime(c.end!.year,c.end!.month)))return const SizedBox.shrink();
    return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(tr(context,"Prochaine paie · {0}",[c.name]),style:Theme.of(context).textTheme.titleMedium),
      Text(tr(context,"{0} à {1} · indicative",[displayDate(context,target),clock(minutesOf(target))])),
      PayCountdown(key:ValueKey(target),target:target),
      Text(tr(context,"Brut projeté : {0}",[money(context,total(forecastShifts(shifts,period).where((s)=>s.contractId==c.id)).gross)])),
    ])));
  }
  Future<void> editContract([WorkContract? current]) async {
    final result=await showModalBottomSheet<WorkContract>(context:context,isScrollControlled:true,builder:(_)=>ContractEditor(current:current));
    if(result!=null&&mounted)await persist(shifts,nextContracts:[...contracts.where((c)=>c.id!=result.id),result]);
  }
  Future<void> generateContract(WorkContract c)async{
    final from=await showDatePicker(context:context,initialDate:c.start,firstDate:DateTime(2000),lastDate:DateTime(2100,12,31));
    if(!mounted||from==null)return;
    final days=await showDialog<int>(context:context,builder:(ctx)=>SimpleDialog(title:Text(tr(context,"Durée du planning")),children:[for(final n in [30,60,90,180,365])SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,n),child:Text(tr(context,"{0} jours",[n])))]));
    if(days==null||!mounted)return;
    final proposed=planContract(c,from,days,shifts);
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(tr(context,"{0} postes à ajouter",[proposed.length])),content:Text(tr(context,"Les postes existants restent inchangés. Le planning généré reste modifiable.")),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(tr(context,"Annuler"))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(tr(context,"Confirmer")))]));
    if(ok==true&&mounted&&proposed.isNotEmpty)await persist([...shifts,...proposed]);
  }
  Widget contractsPage()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Text(tr(context,"Mes contrats"),style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.bold)),
    Text(tr(context,"Bêta gratuite · aucun abonnement ni compte requis.")),
    const SizedBox(height:12),FilledButton.icon(onPressed:saving||loadFailed?null:()=>editContract(),icon:const Icon(Icons.add),label:Text(tr(context,"Ajouter un contrat"))),
    if(contracts.isEmpty)Padding(padding:EdgeInsets.all(16),child:Text(tr(context,"Ajoutez votre mission ou votre contrat pour préparer le planning et calculer la rémunération."))),
    for(final c in contracts)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(c.name,style:Theme.of(context).textTheme.titleLarge),Text(c.employer),Text('${displayDate(context,c.start)} → ${c.end==null?tr(context,"Sans fin"):displayDate(context,c.end!)}'),Text(tr(context,patternLabel(c.pattern))),Text(tr(context,"{0}/h · {1} taux",[money(context,c.rateOn(DateTime.now())),c.rates.length])),
      if(c.ifmPercent>0||c.iccpPercent>0)Builder(builder:(context){
        final gross=total(shifts.where((s)=>s.recorded&&s.contractId==c.id)).gross;
        final a=interimAllowances(gross,c.ifmPercent,c.iccpPercent);
        return Text('IFM estimée : ${money(context,a.$1)} · ICCP estimée : ${money(context,a.$2)}');
      }),
      OutlinedButton.icon(onPressed:saving||loadFailed?null:()=>editContract(c),icon:const Icon(Icons.edit),label:Text(tr(context,"Modifier / augmenter le taux"))),
      FilledButton.tonalIcon(onPressed:saving||loadFailed?null:()=>generateContract(c),icon:const Icon(Icons.calendar_month),label:Text(tr(context,"Générer le planning"))),
    ]))),
  ]);

  Widget summary({bool recorded = false}) {
    final source = inMonth.where((s) => s.recorded == recorded);
    final minutes = source.fold<int>(0, (v,s) => v + s.paidMinutes);
    final gross = source.fold<int>(0, (v,s) => v + payOf(s).gross);
    return Row(children: [
      Expanded(child: metric(recorded ? tr(context,"Heures pointées") : tr(context,"Heures prévues"), hours(minutes), Icons.schedule)),
      const SizedBox(width: 8),
      Expanded(child: metric(tr(context,"Brut estimé"), money(context,gross), Icons.account_balance_wallet_outlined)),
    ]);
  }

  Widget metric(String caption, String value, IconData icon) => Card(
    child: Padding(padding: const EdgeInsets.all(11), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary,size:19),
        const SizedBox(height: 4),
        Text(caption, style: Theme.of(context).textTheme.labelMedium),
        Text(value, style: Theme.of(context).textTheme.titleLarge),
      ],
    )),
  );

  Widget calendar() {
    final start = DateTime(month.year, month.month);
    final offset = weekOffset(start,weekStart);
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final count = ((offset + days + 6) ~/ 7) * 7;
    final grouped=<String,List<Shift>>{};
    for(final shift in inMonth) { grouped.putIfAbsent(dateKey(shift.day),()=>[]).add(shift); }
    final theme = Theme.of(context);
    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
      Row(children: [
        IconButton(onPressed: () => moveMonth(-1), tooltip: tr(context,"Mois précédent"), icon: const Icon(Icons.chevron_left)),
        Expanded(child: Text('${months[month.month - 1]} ${month.year}', textAlign: TextAlign.center, style: theme.textTheme.titleLarge)),
        IconButton(onPressed: () => moveMonth(1), tooltip: tr(context,"Mois suivant"), icon: const Icon(Icons.chevron_right)),
      ]),
      Row(children: List.generate(7,(i)=>Expanded(child:Center(child:Text(weekdays[(i+weekStart-1)%7],style:Theme.of(context).textTheme.labelSmall))))),
      const SizedBox(height: 8),
      GridView.builder(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: count,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 3, mainAxisSpacing: 3, childAspectRatio: 1.18),
        itemBuilder: (context,index) {
          final n = index - offset + 1;
          final d = DateTime(month.year, month.month, n);
          final outside=n<1||n>days;
          final events = outside?onDay(d):grouped[dateKey(d)] ?? const <Shift>[];
          final today = dateKey(d)==dateKey(DateTime.now());
          final active = selectionVisible && dateKey(d) == dateKey(selected);
          return Semantics(button: true, selected: active, label: tr(context,"{0} {1}, {2} postes",[d.day,months[d.month - 1],events.length]),
            child: InkWell(borderRadius: BorderRadius.circular(9), onTap: () => setState(() {selected = d;selectionVisible=true;if(outside)month=DateTime(d.year,d.month);}),
              child: Ink(decoration: BoxDecoration(color: active ? theme.colorScheme.primary : outside?Colors.transparent:theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(9), border:today&&!active?Border.all(color:theme.colorScheme.primary,width:1.6):null),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('${d.day}', style: TextStyle(fontWeight:today||active?FontWeight.bold:FontWeight.w500,color: active ? theme.colorScheme.onPrimary : outside?theme.colorScheme.onSurfaceVariant.withValues(alpha:.55):theme.colorScheme.onSurface)),
                  if(events.isNotEmpty) Row(mainAxisAlignment:MainAxisAlignment.center,children:[for(final s in events.take(3)) Padding(padding:const EdgeInsets.symmetric(horizontal:1),child:Container(width:7,height:4,decoration:BoxDecoration(color:s.recorded?kindColor(s.kind):Colors.transparent,border:Border.all(color:kindColor(s.kind)),borderRadius:BorderRadius.circular(2))))]),
                ]),
              ),
            ),
          );
        },
      ),
    ])));
  }

  Widget dayDetails() {
    if(!selectionVisible)return Padding(padding:const EdgeInsets.all(8),child:Text(tr(context,"Sélectionnez un jour du calendrier.")));
    final events = onDay(selected);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${selected.day} ${months[selected.month - 1]}', style: Theme.of(context).textTheme.titleLarge),
      if(events.isEmpty) Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text(tr(context,"Aucun poste prévu ou réalisé."))),
      ...events.map(shiftTile),
      OutlinedButton.icon(onPressed:saving||loadFailed?null:()=>recordManual(day:selected),
        icon:const Icon(Icons.edit_calendar),label:Text(tr(context,"Saisir les heures de cette journée"))),
    ]);
  }

  Future<void> applyRotation() async {
    final proposed = await showModalBottomSheet<List<Shift>>(
      context: context, isScrollControlled: true,
      builder: (context) => RotationEditor(day: selected, existing: shifts, defaultRate:rateFor(selected),defaultPause:defaultPause,defaultMeal:defaultMeal),
    );
    if (!mounted || proposed == null || proposed.isEmpty) return;
    if (await persist([...shifts, ...proposed]) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context,"{0} postes ajoutés.",[proposed.length]))));
    }
  }

  Future<void> startClock() async {
    await persist(shifts, clockStart: DateTime.now(), changeClock: true);
  }

  Future<void> finishClock() async {
    final start = activeStart;
    if(start == null) return;
    final end = DateTime.now();
    final elapsed = end.difference(start).inMinutes;
    if(elapsed < 1 || elapsed >= 1440) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context,"Un pointage doit durer entre 1 minute et moins de 24 heures."))));
      return;
    }
    final result = await showModalBottomSheet<Shift>(
      context: context, isScrollControlled:true,
      builder:(context)=>ShiftEditor(day: start, current:Shift(
        id:'clock-${start.microsecondsSinceEpoch}', day:DateTime(start.year,start.month,start.day),
        kind:ShiftKind.other,start:minutesOf(start),end:minutesOf(end),pause:0,rateCents:rateFor(start),
        recorded:true,elapsedMinutes:elapsed,
      ), clocking:true,defaultMeal:defaultMeal,existing:shifts,contracts:contracts),
    );
    if (!mounted || result == null) return;
    await saveShift(result,finishClock:true);
  }

  Future<void> cancelClock() async {
    final ok = await showDialog<bool>(context:context,builder:(context)=>AlertDialog(
      title:Text(tr(context,"Abandonner ce pointage ?")),
      content:Text(tr(context,"Aucun relevé ne sera créé.")),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(context,false),child:Text(tr(context,"Annuler"))),
        FilledButton(onPressed:()=>Navigator.pop(context,true),child:Text(tr(context,"Abandonner"))),
      ],
    ));
    if(ok==true && mounted) await persist(shifts,changeClock:true);
  }

  Widget clockPage() {
    final start = activeStart;
    final elapsed = start == null ? 0 : DateTime.now().difference(start).inSeconds.clamp(0, 999999).toInt();
    String pad(int n) => n.toString().padLeft(2,'0');
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(tr(context,"Mes heures"),style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:8),
      FilledButton.icon(onPressed:saving||loadFailed?null:()=>recordManual(),icon:const Icon(Icons.edit_calendar),label:Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text(tr(context,"Saisir mes heures")))),

      const SizedBox(height:8),
      Card(child:Padding(padding:const EdgeInsets.all(14),child: Column(children:[
        Icon(start==null?Icons.timer_outlined:Icons.timelapse,size:26,color:Theme.of(context).colorScheme.primary),
        const SizedBox(height:12),
        Text(start == null ? tr(context,"Prêt à pointer") : tr(context,"Poste en cours")),
        Text('${pad(elapsed~/3600)}:${pad((elapsed~/60)%60)}:${pad(elapsed%60)}',
          style:Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight:FontWeight.w700)),
        if(start!=null) Text(tr(context,"Début : {0}",[clock(minutesOf(start))])),
        const SizedBox(height:16),
        SizedBox(width:double.infinity,child:FilledButton.icon(
          onPressed:saving||loadFailed?null:(start==null?startClock:finishClock),
          icon:Icon(start==null?Icons.play_arrow:Icons.stop),
          label:Text(start==null?tr(context,"Démarrer le poste"):tr(context,"Terminer et enregistrer")),
        )),
        if(start!=null) TextButton(onPressed:saving?null:cancelClock,child:Text(tr(context,"Abandonner le pointage"))),
      ]))),
      const SizedBox(height:8),
      Row(children:[
        Expanded(child:Text(tr(context,"Historique · {0}",[months[month.month-1]]),style:Theme.of(context).textTheme.titleLarge)),
        IconButton(onPressed:()=>moveMonth(-1),icon:const Icon(Icons.chevron_left),tooltip:tr(context,"Mois précédent")),
        IconButton(onPressed:()=>moveMonth(1),icon:const Icon(Icons.chevron_right),tooltip:tr(context,"Mois suivant")),
      ]),
      summary(recorded:true),
      ...((inMonth.where((s)=>s.recorded).toList()..sort((a,b)=>shiftStart(b).compareTo(shiftStart(a)))).map(shiftTile)),
    ]);
  }

  Future<void> exportIcs()async{
    try{
      final content=calendarIcs(shifts.where((s)=>!s.recorded),title:(s)=>'${kindLabel(context,s.kind)} · ${contractOf(s)?.name??"Shiftora"}');
      final ok=await const MethodChannel('shiftora/export').invokeMethod<bool>('ics',{'name':'Shiftora.ics','text':content});
      if(ok==true&&mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"Calendrier exporté"))));
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"Export ICS indisponible"))));}
  }
  Future<void> exportPdf(List<Shift> entries)async{
    final lines=<String>[tr(context,"Relevé mensuel"),'${months[month.month-1]} ${month.year} · ${showRecorded?tr(context,"Réel"):tr(context,"Prévu")}',tr(context,"Brut estimé"),money(context,total(entries).gross),tr(context,"Panier repas"),money(context,total(entries).meal),'',for(final s in entries)'${dateKey(s.day)}  ${clock(s.start)}–${clock(s.end)}  ${hours(s.paidMinutes)}  ${money(context,payOf(s).gross)}  ${contractOf(s)?.employer??""} ${contractOf(s)?.name??""}'];
    try{
      final ok=await const MethodChannel('shiftora/export').invokeMethod<bool>('pdf',{'name':'Shiftora-${month.year}-${month.month}.pdf','lines':lines});
      if(ok==true&&mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"PDF enregistré"))));
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"Export PDF indisponible"))));}
  }
  void openExpenses(){
    Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ExpensesScreen(shifts:List.unmodifiable(shifts),initial:expenses,contracts:List.unmodifiable(contracts),onSave:(next)=>persist(shifts,nextExpenses:next))));
  }
  Future<void> annualCalendar()async{
    final year=await showDialog<int>(context:context,builder:(_)=>AnnualCalendarDialog(year:month.year,shifts:shifts));
    if(year!=null&&mounted)setState((){month=DateTime(year~/100,year%100);selected=month;selectionVisible=false;weekView=false;});
  }
  Widget incomePage() {
    final entries = inMonth.where((s)=>s.recorded == showRecorded&&(incomeContract==null||s.contractId==incomeContract)).toList();
    final selectedPay=total(entries);

    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[
        IconButton(onPressed:()=>moveMonth(-1),icon:const Icon(Icons.chevron_left),tooltip:tr(context,"Mois précédent")),
        Expanded(child:Text('${months[month.month-1]} ${month.year}',textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge)),
        IconButton(onPressed:()=>moveMonth(1),icon:const Icon(Icons.chevron_right),tooltip:tr(context,"Mois suivant")),
      ]),
      SegmentedButton<bool>(
        segments:[ButtonSegment(value:false,label:Text(tr(context,"Prévu"))),ButtonSegment(value:true,label:Text(tr(context,"Réel")))],
        selected:{showRecorded},
        onSelectionChanged:(v)=>setState(()=>showRecorded=v.first),
      ),
      const SizedBox(height:8),salaryCard(month),
      if(contracts.isNotEmpty)DropdownButtonFormField<String>(value:incomeContract??'',isExpanded:true,decoration:InputDecoration(labelText:tr(context,"Filtrer par contrat")),items:[DropdownMenuItem(value:'',child:Text(tr(context,"Tous les contrats"))),for(final c in contracts)DropdownMenuItem(value:c.id,child:Text('${c.employer} · ${c.name}',overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState(()=>incomeContract=v==''?null:v)),
      const SizedBox(height:8),
      Row(children:[Expanded(child:metric(tr(context,"Heures"),hours(selectedPay.minutes),Icons.schedule)),const SizedBox(width:8),Expanded(child:metric(tr(context,"Brut estimé"),money(context,selectedPay.gross),Icons.payments_outlined))]),
      payDetails(selectedPay),
      if(showRecorded&&entries.isNotEmpty)OutlinedButton.icon(onPressed:()=>showDialog<void>(context:context,builder:(_)=>PayslipCheck(estimated:selectedPay)),icon:const Icon(Icons.fact_check_outlined),label:Text(tr(context,"Comparer mon bulletin"))),
      for(final c in contracts.where((c)=>incomeContract==null&&entries.any((s)=>s.contractId==c.id)))ListTile(dense:true,title:Text(c.employer),subtitle:Text(c.name),trailing:Text(money(context,total(entries.where((s)=>s.contractId==c.id)).gross))),
      if((DisplayPreferences.maybeOf(context)?.currency??'EUR')=='EUR')OutlinedButton.icon(onPressed:saving||loadFailed?null:openExpenses,icon:const Icon(Icons.receipt_long),label:Text(tr(context,"Frais réels · France"))),
      OutlinedButton.icon(onPressed:entries.isEmpty?null:()=>exportPdf(entries),icon:const Icon(Icons.picture_as_pdf_outlined),label:Text(tr(context,"Exporter le relevé PDF"))),
      OutlinedButton.icon(onPressed:entries.isEmpty?null:() async {
        await Clipboard.setData(ClipboardData(text:payCsv(entries)));
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"CSV copié dans le presse-papiers."))));
      },icon:const Icon(Icons.copy),label:Text(tr(context,"Copier le relevé CSV"))),
      TextButton.icon(onPressed:()=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:Text(tr(context,"À propos des estimations")),content:Text(tr(context,"Brut indicatif avec majorations configurées, hors cotisations et règles spécifiques de paie. Heures supplémentaires estimées par contrat et semaine. Le panier est affiché séparément. Les postes sont classés selon leur date de début.")),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr(context,"Fermer")))])),icon:const Icon(Icons.info_outline,size:16),label:Text(tr(context,"Méthode de calcul"))),
      if(entries.isEmpty) Padding(padding:EdgeInsets.all(16),child:Text(tr(context,"Aucun relevé pour ce mois."))),
      ...entries.map((s)=>ListTile(title:Text('${s.day.day} ${months[s.day.month-1]} · ${kindLabel(context,s.kind)}'),subtitle:Text(hours(s.paidMinutes)),trailing:Text(money(context,payOf(s).gross)))),
    ]);
  }

  Future<void> recordManual({DateTime? day, Shift? plan}) async {
    if (saving || loadFailed) return;
    final draft = plan == null ? null : recordFromPlan(plan, 'manual-${DateTime.now().microsecondsSinceEpoch}');
    final result = await showModalBottomSheet<Shift>(
      context: context, isScrollControlled: true,
      builder: (context) => ShiftEditor(
        day: day ?? DateTime.now(), current: draft,
        manual: true, defaultRate: rateFor(day??DateTime.now()), defaultPause: defaultPause,defaultMeal:defaultMeal,existing:shifts,contracts:contracts,
      ),
    );
    if (!mounted || result == null) return;
    if (await saveShift(result) && mounted) {
      setState(() {
        selected = result.day;selectionVisible=true;
        month=DateTime(result.day.year,result.day.month);
        page=2;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context,"Heures réelles enregistrées."))));
    }
  }

  Future<bool> saveShift(Shift result, {bool finishClock = false}) async {
    if (!validShift(result)) return false;
    final conflict = shifts.any((s) => overlaps(s,result));
    if (conflict) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr(context,"Ces horaires chevauchent un relevé du même type. Vérifiez le planning ou les heures réelles.")),
      ));
      return false;
    }
    return persist([...shifts.where((s)=>s.id!=result.id),result],changeClock:finishClock);
  }

  Widget miniValue(String label,String value,{Color? color,Color? labelColor})=>Column(
    crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
      Text(label,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:11,fontWeight:FontWeight.w500,color:labelColor??Theme.of(context).colorScheme.onSurfaceVariant)),
      const SizedBox(height:3),
      Text(value,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:17,fontWeight:FontWeight.w700,color:color??Theme.of(context).colorScheme.onSurface)),
    ]);
  Widget compactCard(Widget child,{VoidCallback? onTap})=>Card(child:InkWell(borderRadius:BorderRadius.circular(15),onTap:onTap,child:Padding(padding:const EdgeInsets.all(10),child:child)));
  Widget compactLink({required IconData icon,required String title,required String detail,required VoidCallback onTap})=>InkWell(
    borderRadius:BorderRadius.circular(10),onTap:onTap,child:Padding(padding:const EdgeInsets.symmetric(vertical:3),child:Row(children:[
    Container(width:32,height:32,decoration:BoxDecoration(color:Theme.of(context).colorScheme.secondaryContainer,borderRadius:BorderRadius.circular(9)),child:Icon(icon,color:Theme.of(context).colorScheme.onSecondaryContainer,size:19)),
    const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(title,style:TextStyle(fontSize:11,fontWeight:FontWeight.w500,color:Theme.of(context).colorScheme.onSurfaceVariant)),
      Text(detail,style:const TextStyle(fontSize:14,fontWeight:FontWeight.w700),maxLines:2,overflow:TextOverflow.ellipsis),
    ])),const Icon(Icons.chevron_right,size:19),
  ])));
  Widget weekOverview(DateTime now){
    final monday=DateTime(now.year,now.month,now.day-weekOffset(now,weekStart));
    final colors=Theme.of(context).colorScheme;
    return Row(children:[
      for(var i=0;i<7;i++)Expanded(child:Builder(builder:(context){
        final day=DateTime(monday.year,monday.month,monday.day+i);
        final today=dateKey(day)==dateKey(now);
        final events=onDay(day);
        return Semantics(button:true,label:tr(context,"{0} {1}, {2} postes",[day.day,months[day.month-1],events.length]),child:InkWell(
          onTap:()=>goTo(1,date:day),borderRadius:BorderRadius.circular(10),
          child:Container(margin:const EdgeInsets.symmetric(horizontal:1),padding:const EdgeInsets.symmetric(vertical:2),decoration:BoxDecoration(color:today?colors.primaryContainer:Colors.transparent,borderRadius:BorderRadius.circular(10)),
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            Text(weekdays[(i+weekStart-1)%7],style:TextStyle(fontSize:10,color:colors.onSurfaceVariant)),
            Text('${day.day}',style:TextStyle(fontSize:14,fontWeight:today?FontWeight.w800:FontWeight.w500,color:colors.onSurface)),
            const SizedBox(height:2),
            Container(width:5,height:5,decoration:BoxDecoration(shape:BoxShape.circle,color:events.isEmpty?Colors.transparent:kindColor(events.first.kind))),
          ])),
        ));
      })),
    ]);
  }
  void goTo(int tab,{DateTime? date})=>setState((){
    page=tab;
    if(date!=null){selected=date;selectionVisible=true;month=DateTime(date.year,date.month);}
  });
  (WorkContract,DateTime)? nextPayment(DateTime now){
    (WorkContract,DateTime)? next;
    for(final c in contracts){
      var period=DateTime(now.year,now.month-c.payOffset);
      final first=DateTime(c.start.year,c.start.month);
      if(period.isBefore(first))period=first;
      var target=c.paymentDate(period);
      if(target.isBefore(now)){period=DateTime(period.year,period.month+1);target=c.paymentDate(period);}
      if(c.end!=null&&period.isAfter(DateTime(c.end!.year,c.end!.month)))continue;
      if(next==null||target.isBefore(next.$2))next=(c,target);
    }
    return next;
  }
  Future<void> showPayments() async {
    await showModalBottomSheet<void>(context:context,isScrollControlled:true,showDragHandle:true,builder:(ctx)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(20,0,20,20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(tr(context,"Prochaines paies"),style:Theme.of(ctx).textTheme.titleLarge),
      const SizedBox(height:8),...contracts.map((c)=>Padding(padding:const EdgeInsets.only(bottom:8),child:paymentCard(c))),
    ]))));
  }
  Widget dashboard() {
    final now=DateTime.now();
    final period=DateTime(now.year,now.month);
    final prev=DateTime(now.year,now.month-1);
    final actual=total(shifts.where((s)=>s.recorded&&s.day.year==now.year&&s.day.month==now.month));
    final forecast=total(forecastShifts(shifts,period));
    final prevPay=total(shifts.where((s)=>s.recorded&&s.day.year==prev.year&&s.day.month==prev.month));
    final planned=shifts.where((s)=>!s.recorded&&shiftEnd(s).isAfter(now)).toList()..sort((a,b)=>shiftStart(a).compareTo(shiftStart(b)));
    final next=planned.isEmpty?null:planned.first;
    final today=onDay(now);
    final todayActual=total(today.where((s)=>s.recorded));
    final payment=nextPayment(now);
    final colors=Theme.of(context).colorScheme;
    const light=Color(0xffd5e9e3);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(tr(context,"Votre journée"),style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800,letterSpacing:-.8)),
          Text('${now.day} ${months[now.month-1]} ${now.year}',style:TextStyle(color:colors.onSurfaceVariant,fontSize:12)),
        ])),
        if(activeStart!=null)TextButton.icon(onPressed:()=>goTo(2),icon:const Icon(Icons.timelapse,size:18),label:Text(tr(context,"Pointage en cours"))),
      ]),
      const SizedBox(height:8),
      Card(color:const Color(0xff163d42),child:InkWell(borderRadius:BorderRadius.circular(15),onTap:()=>goTo(3,date:now),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(tr(context,"{0} · Brut projeté",[months[now.month-1]]),style:const TextStyle(color:light,fontSize:12,fontWeight:FontWeight.w500))),const Icon(Icons.arrow_outward,color:light,size:17)]),
        const SizedBox(height:4),
        Text(money(context,forecast.gross),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:30,height:1.12,fontWeight:FontWeight.w800,letterSpacing:-1.1,color:Colors.white)),
        Text(tr(context,"Réel saisi : {0}",[money(context,actual.gross)]),style:const TextStyle(color:light,fontSize:12)),
        const SizedBox(height:8),
        ClipRRect(borderRadius:BorderRadius.circular(8),child:LinearProgressIndicator(value:forecast.minutes==0?0.0:(actual.minutes/forecast.minutes).clamp(0,1).toDouble(),backgroundColor:const Color(0xff335b5e),color:const Color(0xff9ee4c5),minHeight:5)),
        const SizedBox(height:7),
        Row(children:[
          Expanded(child:miniValue(tr(context,"Heures réelles"),hours(actual.minutes),color:Colors.white,labelColor:light)),
          Expanded(child:miniValue(tr(context,"Total prévu"),hours(forecast.minutes),color:Colors.white,labelColor:light)),
          Expanded(child:miniValue(tr(context,"{0} réel",[months[prev.month-1]]),money(context,prevPay.gross),color:Colors.white,labelColor:light)),
        ]),
      ])))),
      const SizedBox(height:7),
      compactCard(Row(children:[
        Container(width:40,height:40,decoration:BoxDecoration(color:colors.secondaryContainer,borderRadius:BorderRadius.circular(13)),child:Icon(Icons.account_balance_wallet_outlined,color:colors.onSecondaryContainer,size:21)),
        const SizedBox(width:11),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(tr(context,"Prochaine paie"),style:TextStyle(fontSize:12,fontWeight:FontWeight.w600)),
          if(payment==null)Text(tr(context,"Configurer la date dans Contrats"),style:TextStyle(fontSize:13))
          else ...[
            PayCountdown(key:ValueKey(payment.$2),target:payment.$2,compact:true),
            Text('${payment.$2.day} ${months[payment.$2.month-1]} · ${payment.$1.name}',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:11,color:colors.onSurfaceVariant)),
          ],
        ])),const Icon(Icons.chevron_right,size:19),
      ]),onTap:payment==null?()=>goTo(4):showPayments),
      const SizedBox(height:7),
      compactCard(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        weekOverview(now),
        const Divider(height:6),
        compactLink(icon:Icons.calendar_month_outlined,title:next!=null&&shiftStart(next).isBefore(now)?tr(context,"Poste en cours (planning)"):tr(context,"Prochain poste"),detail:next==null?tr(context,"Aucun poste prévu"):'${next.day.day} ${months[next.day.month-1]} · ${clock(next.start)}–${clock(next.end)}',onTap:()=>goTo(1,date:next?.day??now)),
        const Divider(height:5),
        compactLink(icon:Icons.check_circle_outline,title:tr(context,"Aujourd’hui"),detail:todayActual.minutes>0?tr(context,"{0} enregistrées · {1}",[hours(todayActual.minutes),money(context,todayActual.gross)]):today.isEmpty?tr(context,"Aucune heure enregistrée"):tr(context,"{0} poste(s) au planning",[today.length]),onTap:()=>goTo(1,date:now)),
      ])),
      const SizedBox(height:7),
      FilledButton.icon(onPressed:saving||loadFailed?null:()=>recordManual(),icon:const Icon(Icons.edit_calendar_outlined,size:20),label:Text(tr(context,"Saisir mes heures")),style:FilledButton.styleFrom(minimumSize:const Size(0,50),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15)))),
      const SizedBox(height:5),
      Center(child:TextButton.icon(onPressed:()=>goTo(2,date:now),icon:const Icon(Icons.timer_outlined,size:18),label:Text(activeStart!=null?tr(context,"Voir le chronomètre"):tr(context,"Chronomètre")))),
    ]);
  }

  Widget shiftTile(Shift s) {
    final color=kindColor(s.kind);
    return Card(child:ListTile(
      leading:Container(width:6,height:52,decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(4))),
      title:Text('${clock(s.start)} – ${clock(s.end)}',style:const TextStyle(fontWeight:FontWeight.w800)),
      subtitle:Text(tr(context,"{0} · {1} · {2}\n{3} · {4} brut",[s.recorded?tr(context,"Réel"):tr(context,"Prévu"),kindLabel(context,s.kind),hours(s.paidMinutes),displayDate(context,s.day),money(context,payOf(s).gross)])),
      isThreeLine:true,
      onTap:saving||loadFailed?null:()=>edit(s),
      trailing:PopupMenuButton<String>(
        tooltip:tr(context,"Actions du poste"),
        enabled:!saving&&!loadFailed,
        onSelected:(v) {
          if(v=='edit') edit(s);
          if(v=='actual') recordManual(day:s.day,plan:s);
          if(v=='delete') delete(s);
        },
        itemBuilder:(context)=>[
          PopupMenuItem(value:'edit',child:Text(tr(context,"Modifier"))),
          if(!s.recorded) PopupMenuItem(value:'actual',child:Text(tr(context,"Reporter en heures réelles"))),
          PopupMenuItem(value:'delete',child:Text(tr(context,"Supprimer"))),
        ],
      ),
    ));
  }

  Widget weekCalendar() {
    final first=DateTime(selected.year,selected.month,selected.day-weekOffset(selected,weekStart));
    return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
      Row(children:[
        IconButton(icon:const Icon(Icons.chevron_left),tooltip:tr(context,"Semaine précédente"),onPressed:()=>shiftWeek(-1)),
        Expanded(child:Text('${first.day} ${months[first.month-1]}',textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleMedium)),
        IconButton(icon:const Icon(Icons.chevron_right),tooltip:tr(context,"Semaine suivante"),onPressed:()=>shiftWeek(1)),
      ]),
      for(var i=0;i<7;i++)
        Builder(builder:(context){
          final day=DateTime(first.year,first.month,first.day+i);
          final events=onDay(day);
          return ListTile(
            contentPadding:const EdgeInsets.symmetric(horizontal:4),
            title:Text('${weekdays[(i+weekStart-1)%7]} ${day.day} ${months[day.month-1]}'),
            subtitle:Text(events.isEmpty?tr(context,"Repos / non renseigné"):events.map((s)=>'${clock(s.start)}–${clock(s.end)} · ${s.recorded?tr(context,"réel"):tr(context,"prévu")}').join(' / ')),
            selected:selectionVisible&&dateKey(day)==dateKey(selected),
            trailing:const Icon(Icons.chevron_right),
            onTap:()=>setState((){selected=day;selectionVisible=true;month=DateTime(day.year,day.month);}),
          );
        }),
    ])));
  }

  void shiftWeek(int step) => setState((){
    selected=DateTime(selected.year,selected.month,selected.day+7*step);selectionVisible=false;
    month=DateTime(selected.year,selected.month);
  });

  bool updatingRules=false;
  Future<void> refreshRules(bool feedback)async{
    if(updatingRules)return;
    updatingRules=true;
    try{
      final raw=await downloadFrenchRules();
      if(!installFrenchRules(raw))throw const FormatException('Outdated catalog');
      await widget.prefs.setString('shiftora.rulePack',raw);
      await widget.prefs.setInt('shiftora.rulesChecked',DateTime.now().millisecondsSinceEpoch);
      if(mounted){setState((){});if(feedback)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"Barèmes synchronisés : {0}",[frenchRules.published]))));}
    }catch(_){if(feedback&&mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"Barèmes indisponibles. Références locales conservées."))));}
    finally{updatingRules=false;}
  }
  Future<void> ruleSettings()async{
    final current=widget.prefs.getBool('shiftora.autoRules')??false;
    final value=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(tr(context,"Références France")),content:Text(tr(context,"Catalogue daté du {0}. Mise à jour hebdomadaire via le dépôt public Shiftora, sans envoi de données personnelles. Le catalogue est maintenu manuellement à partir des sources officielles.",[frenchRules.published])),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx,!current),child:Text(tr(context,current?"Désactiver les mises à jour":"Activer les mises à jour"))),
      FilledButton(onPressed:()=>Navigator.pop(ctx,current),child:Text(tr(context,"Vérifier maintenant"))),
    ]));
    if(value==null||!mounted)return;
    await widget.prefs.setBool('shiftora.autoRules',value);
    if(value||value==current)await refreshRules(true);
  }
  Future<void> settings()async{
    await Navigator.of(context).push(MaterialPageRoute<void>(builder:(ctx)=>PreferencesScreen(
      currencyLocked:loadFailed||shifts.isNotEmpty||contracts.isNotEmpty||activeStart!=null,
      onWorkDefaults:workSettings,onBackup:backup,onReminders:reminderSettings,onRules:ruleSettings,
    )));
  }

  Future<void> workSettings() async {
    final value=await showModalBottomSheet<List<int>>(
      context:context,isScrollControlled:true,useSafeArea:true,showDragHandle:true,
      builder:(context)=>SettingsEditor(rate:rateFor(DateTime.now()),pause:defaultPause,meal:defaultMeal),
    );
    if(!mounted||value==null)return;
    try {
      final ok=await widget.prefs.setString('shiftora.defaults',jsonEncode({'rate':value[0],'pause':value[1],'meal':value[2]}));
      if(!ok) throw StateError('Storage error');
      if(mounted)setState((){defaultRate=value[0];customDefaultRate=true;defaultPause=value[1];defaultMeal=value[2];});
    } catch(_) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"Impossible de sauvegarder les réglages."))));
    }
  }

  Future<void> backup() async {
    final result=await showModalBottomSheet<BackupResult>(
      context:context,isScrollControlled:true,
      builder:(context)=>BackupEditor(data:jsonEncode({'schema':1,'currency':DisplayPreferences.maybeOf(context)?.currency??'EUR','shifts':shifts.map((s)=>s.toJson()).toList(),'contracts':contracts.map((c)=>c.toJson()).toList(),'expenses':expenses.toJson()})),
    );
    if(!mounted||result==null)return;
    final value=result.data;
    try {
      if(value.length>3000000) throw const FormatException('Archive trop volumineuse');
      final obj=jsonDecode(value) as Map;
      if((obj['currency']??'EUR')!=(DisplayPreferences.maybeOf(context)?.currency??'EUR'))throw const FormatException('Currency mismatch');
      if(obj['schema']!=1||obj['shifts'] is! List) throw const FormatException('Format inconnu');
      final raw=obj['shifts'] as List;
      if(raw.length>10000) throw const FormatException('Archive trop volumineuse');
      final incoming=raw.map((e)=>Shift.fromJson(Map<String,dynamic>.from(e as Map))).toList();
      if(incoming.any((s)=>!validShift(s))) throw const FormatException('Relevé invalide');
      final merged=[...shifts];
      final importedContracts=(obj['contracts'] as List? ?? []).map((e)=>WorkContract.fromJson(Map<String,dynamic>.from(e as Map))).toList();
      if(importedContracts.any((c)=>!c.valid)) throw const FormatException('Contrat invalide');
      final mergedContracts=[...contracts];
      for(final c in importedContracts){if(!mergedContracts.any((x)=>x.id==c.id))mergedContracts.add(c);}
      final incomingExpenses=ExpenseLedger.fromJson(Map<String,dynamic>.from(obj['expenses'] as Map? ?? {}));
      final mergedExpenses=ExpenseLedger(days:{...incomingExpenses.days,...expenses.days},references:{...incomingExpenses.references,...expenses.references});
      var added=0;
      final ids=shifts.map((s)=>s.id).toSet();
      for(final s in incoming){
        if(!ids.contains(s.id)&&!merged.any((x)=>overlaps(x,s))) {merged.add(s);ids.add(s.id);added++;}
      }
      final persisted=await persist(merged,nextContracts:mergedContracts,nextExpenses:mergedExpenses);
      if(result.encrypted){
        if(persisted){
          try{final count=await const MethodChannel('shiftora/archive').invokeMethod<int>('commit');
          if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"{0} photos restaurées",[count??0]))));}
          catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"Relevés restaurés, photos partiellement restaurées ou indisponibles."))));}
        }else{await const MethodChannel('shiftora/archive').invokeMethod<bool>('discard');}
      }
      if(persisted&&mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"{0} relevés importés, les doublons et chevauchements ont été ignorés.",[added]))));
    } catch(_) {
      if(result.encrypted){try{await const MethodChannel('shiftora/archive').invokeMethod<bool>('discard');}catch(_){}}
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"Sauvegarde invalide. Aucune donnée modifiée."))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(children:[
        const ShiftoraMark(size:32),
        const SizedBox(width:8),
        const Flexible(child:FittedBox(fit:BoxFit.scaleDown,alignment:Alignment.centerLeft,child:Text('shiftora',style:TextStyle(fontWeight:FontWeight.w800,letterSpacing:-0.8,fontSize:22)))),
      ]),
      actions: [
        PopupMenuButton<ThemeMode>(
          tooltip:tr(context,"Apparence"),
          icon:Icon(switch(widget.appearance){ThemeMode.system=>Icons.brightness_auto_outlined,ThemeMode.light=>Icons.light_mode_outlined,ThemeMode.dark=>Icons.dark_mode_outlined}),
          initialValue:widget.appearance,onSelected:widget.onAppearance,
          itemBuilder:(context)=>[
            PopupMenuItem(value:ThemeMode.system,child:ListTile(leading:Icon(Icons.brightness_auto_outlined),title:Text(tr(context,"Système")),dense:true)),
            PopupMenuItem(value:ThemeMode.light,child:ListTile(leading:Icon(Icons.light_mode_outlined),title:Text(tr(context,"Clair")),dense:true)),
            PopupMenuItem(value:ThemeMode.dark,child:ListTile(leading:Icon(Icons.dark_mode_outlined),title:Text(tr(context,"Sombre")),dense:true)),
          ],
        ),
        IconButton(tooltip:tr(context,"Sauvegarde"),icon:const Icon(Icons.backup_outlined),onPressed:saving||loadFailed?null:backup),
        IconButton(tooltip:tr(context,"Réglages"),icon:const Icon(Icons.settings_outlined),onPressed:settings),
      ],
    ),
    body: SafeArea(child: GestureDetector(behavior:HitTestBehavior.translucent,onHorizontalDragEnd:(details){final v=details.primaryVelocity??0;if(v.abs()<100)return;final next=(page+(v<0?1:-1)).clamp(0,4).toInt();if(next!=page)setState(()=>page=next);},child:AnimatedSwitcher(duration:motionEnabled(context)?const Duration(milliseconds:220):Duration.zero,
      switchInCurve:Curves.easeOutCubic,switchOutCurve:Curves.easeInCubic,
      transitionBuilder:(child,animation)=>FadeTransition(opacity:animation,child:SlideTransition(position:Tween<Offset>(begin:const Offset(.025,0),end:Offset.zero).animate(animation),child:child)),
      child: ListView(key:ValueKey(page),padding: EdgeInsets.fromLTRB(14, 8, 14, 12), children: [
      if (loadFailed) Card(child: Padding(padding: EdgeInsets.all(16), child: Text(tr(context,"Les données locales sont illisibles. Les modifications sont bloquées pour ne pas écraser les données.")))),
      if(page == 0) dashboard(),
      if (page == 1) ...[
        Row(children:[
          Expanded(child:Text(tr(context,"Planning"),style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800))),
          TextButton.icon(onPressed:()=>setState((){selected=DateTime.now();selectionVisible=true;month=DateTime(selected.year,selected.month);}),icon:const Icon(Icons.today),label:Text(tr(context,"Aujourd’hui"))),
        ]),
        SegmentedButton<bool>(
          segments:[ButtonSegment(value:false,label:Text(tr(context,"Mois"))),ButtonSegment(value:true,label:Text(tr(context,"Semaine")))],
          selected:{weekView},onSelectionChanged:(v)=>setState(()=>weekView=v.first),
        ),
        Row(children:[
          Expanded(child:TextButton.icon(onPressed:annualCalendar,icon:const Icon(Icons.calendar_view_month),label:Text(tr(context,"Vue annuelle"),overflow:TextOverflow.ellipsis))),
          Expanded(child:FilledButton.icon(onPressed:saving||loadFailed?null:()=>edit(),icon:const Icon(Icons.add),label:Text(tr(context,"Poste prévu"),overflow:TextOverflow.ellipsis))),
        ]),
        GestureDetector(onHorizontalDragEnd:(details){final speed=details.primaryVelocity??0;if(speed.abs()<120)return;final step=speed<0?1:-1;if(weekView)shiftWeek(step);else{moveMonth(step);}},
          child:AnimatedSwitcher(duration:motionEnabled(context)?const Duration(milliseconds:180):Duration.zero,
            child:KeyedSubtree(key:ValueKey(weekView?'week-${dateKey(selected)}':'month-${month.year}-${month.month}'),child:weekView?weekCalendar():calendar()))),
        const SizedBox(height:6),
        Row(children:[
          const Icon(Icons.circle_outlined,size:12),const SizedBox(width:4),Expanded(child:Text(tr(context,'Postes prévus'),style:Theme.of(context).textTheme.labelSmall)),
          const Icon(Icons.circle,size:12),const SizedBox(width:4),Expanded(child:Text(tr(context,'Postes enregistrés'),style:Theme.of(context).textTheme.labelSmall)),
        ]),
        Wrap(spacing:12,runSpacing:6,children:[for(final k in ShiftKind.values) Row(mainAxisSize:MainAxisSize.min,children:[
          Icon(Icons.circle,size:10,color:kindColor(k)),const SizedBox(width:4),Text(kindLabel(context,k))
        ])]),
        const SizedBox(height:8),
        summary(),
        OutlinedButton.icon(onPressed:saving||loadFailed?null:applyRotation,icon:const Icon(Icons.repeat),label:Text(tr(context,"Générer un cycle"))),
        OutlinedButton.icon(onPressed:shifts.any((s)=>!s.recorded)?exportIcs:null,icon:const Icon(Icons.ios_share),label:Text(tr(context,"Exporter le calendrier ICS"))),
        const SizedBox(height:12),dayDetails()
      ],
      if(page == 2) clockPage(),
      if(page == 3) incomePage(),
      if(page == 4) contractsPage(),
    ])))),
    bottomNavigationBar: NavigationBar(selectedIndex: page, onDestinationSelected: (i) => setState(() => page=i), destinations: [
      NavigationDestination(icon: Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:tr(context,"Accueil")),
      NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: tr(context,"Planning")),
      NavigationDestination(icon: Icon(Icons.timer_outlined), selectedIcon: Icon(Icons.timer), label: tr(context,"Heures")),
      NavigationDestination(icon: Icon(Icons.wallet_outlined), selectedIcon: Icon(Icons.wallet), label: tr(context,"Revenus")),
      NavigationDestination(icon: Icon(Icons.badge_outlined), selectedIcon: Icon(Icons.badge), label: tr(context,"Contrats")),
    ]),
  );
}

class ShiftEditor extends StatefulWidget {
  final DateTime day;
  final Shift? current;
  final bool clocking, manual;
  final int defaultRate,defaultPause,defaultMeal;
  final List<Shift> existing;
  final List<WorkContract> contracts;
  const ShiftEditor({super.key, required this.day, this.current, this.clocking = false,this.manual=false,this.defaultRate=1250,this.defaultPause=30,this.defaultMeal=0,this.existing=const[],this.contracts=const[]});
  @override
  State<ShiftEditor> createState() => _ShiftEditorState();
}

class _ShiftEditorState extends State<ShiftEditor> {
  late ShiftKind kind;
  late DateTime day;
  late int start, end;
  late TextEditingController pause, rate, meal;
  String? contractId;
  bool overrideRate=false,mealEligible=true,coldEligible=true,contractChoiceMade=false;
  WorkContract? get contract=>widget.contracts.where((c)=>c.id==contractId).firstOrNull;
  void syncRate(){if(contract!=null&&!overrideRate)rate.text=(contract!.rateOn(day)/100).toStringAsFixed(2);}
  void applyKind(ShiftKind value){
    kind=value;
    if(widget.clocking)return; // measured times must remain intact
    final slot=contract?.slots[value]??switch(value){
      ShiftKind.morning=>Slot(300,780,widget.defaultPause),
      ShiftKind.evening=>Slot(780,1260,widget.defaultPause),
      ShiftKind.night=>Slot(1260,300,widget.defaultPause),
      ShiftKind.other=>Slot(540,1020,widget.defaultPause),
    };
    start=slot.start;end=slot.end;pause.text='${slot.pause}';
  }
  void chooseContract(String? id){
    contractId=id;contractChoiceMade=true;overrideRate=false;syncRate();
    final amount=contract?.meal??widget.defaultMeal;
    meal.text=(amount/100).toStringAsFixed(2);mealEligible=amount>0;
    if(contract!=null&&!widget.clocking)applyKind(kind);
  }
  String? error;
  @override
  void initState() {
    super.initState();
    final s = widget.current;
    day = DateUtils.dateOnly(s?.day ?? widget.day);
    kind=s?.kind ?? ShiftKind.morning; start=s?.start ?? 300; end=s?.end ?? 780;
    pause=TextEditingController(text: '${s?.pause ?? widget.defaultPause}');
    rate=TextEditingController(text: ((s?.rateCents ?? widget.defaultRate)/100).toStringAsFixed(2));
    contractId=s?.contractId;overrideRate=s?.rateOverride??false;mealEligible=s?.mealEligible??true;coldEligible=s?.coldEligible??true;
    final active=widget.contracts.where((c)=>c.covers(day)).toList();
    contractChoiceMade=s!=null&&!widget.clocking||active.length<=1;
    if(contractId==null&&(s==null||widget.clocking)&&active.length==1)contractId=active.first.id;
    if(contract?.covers(day)!=true)contractId=null;syncRate();
    final amount=s?.mealCents??contract?.meal??((s==null||widget.clocking)?widget.defaultMeal:0);
    meal=TextEditingController(text:(amount/100).toStringAsFixed(2));
    mealEligible=(s?.mealEligible??true)&&amount>0;
    if(s==null&&contract!=null)applyKind(kindOn(contract!,day)??kind);
  }
  @override
  void dispose() { pause.dispose(); rate.dispose(); meal.dispose(); super.dispose(); }

  Future<void> pick(bool beginning) async {
    final value = beginning ? start : end;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: value~/60, minute: value%60));
    if (t != null && mounted) setState(() { if (beginning) { start=t.hour*60+t.minute; } else { end=t.hour*60+t.minute; } });
  }

  Future<void> pickDate() async {
    final recorded=widget.manual||widget.current?.recorded==true;
    final limit=recorded?DateUtils.dateOnly(DateTime.now()):DateTime(2100,12,31);
    final initial=day.isAfter(limit)?limit:day;
    final picked=await showDatePicker(context:context,initialDate:initial,firstDate:DateTime(2000),lastDate:limit);
    if(picked!=null&&mounted)setState((){day=picked;if(contract?.covers(day)!=true){contractId=null;contractChoiceMade=widget.contracts.where((c)=>c.covers(day)).length<=1;}syncRate();});
  }

  void save() {
    if(!contractChoiceMade&&widget.contracts.where((c)=>c.covers(day)).length>1){setState(()=>error=tr(context,"Choisissez le contrat de ce poste."));return;}
    final p=int.tryParse(pause.text);
    final r=double.tryParse(rate.text.replaceAll(',','.'));
    final m=mealEligible?double.tryParse(meal.text.replaceAll(',','.')):0.0;
    final original = widget.current;
    final elapsed = original != null && original.recorded && dateKey(day)==dateKey(original.day) && start == original.start && end == original.end ? original.elapsedMinutes : null;
    final duration=elapsed ?? (end<start ? end+1440-start : end-start);
    if (p==null || p<0 || p>=duration || r==null || !r.isFinite || r<0 || r>10000 || m==null || !m.isFinite || m<0 || m>10000) {
      setState(() => error=tr(context,"Vérifiez les horaires, la pause et le taux horaire."));
      return;
    }
    final actual=widget.manual || original?.recorded==true;
    final result=Shift(id: widget.current?.id ?? DateTime.now().microsecondsSinceEpoch.toString(), day: day, kind: kind, start: start,end:end,pause:p,rateCents:(r*100).round(), recorded:actual, elapsedMinutes:elapsed,contractId:contractId,rateOverride:overrideRate,mealEligible:mealEligible,mealCents:(m*100).round(),coldEligible:coldEligible);
    // A real record cannot describe a future day or future local end time.
    if(actual && !widget.clocking && shiftEnd(result).isAfter(DateTime.now())) {
      setState(()=>error=tr(context,"Pour les heures futures, utilisez le planning. Sélectionnez une journée terminée."));
      return;
    }
    if(widget.existing.any((s)=>overlaps(s,result))) {
      setState(()=>error=tr(context,"Ce poste chevauche un relevé du même type. Corrigez les heures avant de continuer."));
      return;
    }
    Navigator.pop(context,result);
  }

  @override
  Widget build(BuildContext context) => SafeArea(child: SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(24,16,24,24+MediaQuery.viewInsetsOf(context).bottom),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.clocking ? tr(context,"Valider le pointage") : (widget.manual ? tr(context,"Saisie manuelle des heures") : (widget.current == null ? tr(context,"Nouveau poste prévu") : tr(context,"Modifier le poste"))), style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      OutlinedButton.icon(onPressed:widget.clocking?null:pickDate,icon:const Icon(Icons.calendar_today),label:Text(displayDate(context,day))),
      const SizedBox(height:8),
      DropdownButtonFormField<ShiftKind>(value: kind,
        decoration: InputDecoration(labelText: tr(context,"Type de poste")),
        items: ShiftKind.values.map((k) => DropdownMenuItem(value:k,child:Text(kindLabel(context,k)))).toList(),
        onChanged: (v) { if(v!=null) setState(()=>applyKind(v)); }),
      const SizedBox(height:8),
      Row(children:[Expanded(child:OutlinedButton(onPressed:widget.clocking?null:()=>pick(true),child:Text(tr(context,"Début {0}",[clock(start)])))),
        const SizedBox(width:8), Expanded(child:OutlinedButton(onPressed:widget.clocking?null:()=>pick(false),child:Text(tr(context,"Fin {0}",[clock(end)]))))]),
      const SizedBox(height:8),
      TextField(controller:pause,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:tr(context,"Pause non rémunérée (min)"))),
      if(widget.contracts.isNotEmpty)...[
        DropdownButtonFormField<String>(value:contractChoiceMade?(contractId??''):null,isExpanded:true,decoration:InputDecoration(labelText:tr(context,"Contrat")),items:[DropdownMenuItem(value:'',child:Text(tr(context,"Sans contrat"))),for(final c in widget.contracts.where((c)=>c.covers(day)))DropdownMenuItem(value:c.id,child:Text('${c.employer} · ${c.name}',overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState(()=>chooseContract(v==''?null:v))),
        if(contract!=null)...[
          if(!widget.clocking)OutlinedButton(onPressed:()=>setState((){kind=kindOn(contract!,day)??kind;final slot=contract!.slots[kind]!;start=slot.start;end=slot.end;pause.text='${slot.pause}';}),child:Text(tr(context,"Reprendre les horaires du contrat"))),
          SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(tr(context,"Taux exceptionnel pour ce poste")),value:overrideRate,onChanged:(v)=>setState((){overrideRate=v;syncRate();})),
          SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(tr(context,"Prime froid")),value:coldEligible,onChanged:(v)=>setState(()=>coldEligible=v)),
        ],
      ],
      const SizedBox(height:8),
      TextField(controller:rate,enabled:contract==null||overrideRate,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:tr(context,"Taux brut horaire (€)"))),
      const SizedBox(height:8),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(tr(context,"Panier repas")),value:mealEligible,onChanged:(v)=>setState(()=>mealEligible=v)),
      if(mealEligible)TextField(controller:meal,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:tr(context,"Montant du panier (€)"))),
      if(frenchPayroll(context))...[
        if(smicReference(day)!=null)Text('SMIC France : ${money(context,smicReference(day)!)} / h · référence brute'),
        if(smicReference(day)==null)const Text('SMIC de cette période à vérifier.'),
        if(!widget.clocking&&(contract==null||overrideRate)&&smicReference(day)!=null)TextButton(onPressed:()=>setState(()=>rate.text=(smicReference(day)!/100).toStringAsFixed(2)),child:const Text('Utiliser le SMIC de cette date')),
      ],
      if(end<start) Text(tr(context,"Fin du poste le lendemain.")),
      if(error!=null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      const SizedBox(height:16), FilledButton(onPressed:save,child:Text(tr(context,"Enregistrer"))),
    ]),
  ));
}

class RotationEditor extends StatefulWidget {
  final DateTime day;
  final List<Shift> existing;
  final int defaultRate,defaultPause,defaultMeal;
  const RotationEditor({super.key,required this.day,required this.existing,this.defaultRate=1250,this.defaultPause=30,this.defaultMeal=0});
  @override
  State<RotationEditor> createState()=>_RotationEditorState();
}

class _RotationEditorState extends State<RotationEditor> {
  int choice=0, days=30;
  late final rate=TextEditingController(text:(widget.defaultRate/100).toStringAsFixed(2));
  late final pause=TextEditingController(text:'${widget.defaultPause}');
  String? error;
  List<Shift>? preview;
  @override
  void dispose(){rate.dispose();pause.dispose();super.dispose();}
  void calculate(){
    final r=double.tryParse(rate.text.replaceAll(',','.'));
    final p=int.tryParse(pause.text);
    if(r==null||!r.isFinite||r<0||r>10000||p==null||p<0||p>=480){
      setState(() { error=tr(context,"Vérifiez le taux et la pause."); preview=null; });return;
    }
    setState((){
      error=null;
      preview=generateRotation(start:widget.day,days:days,rotation:rotations[choice],rateCents:(r*100).round(),pause:p,existing:widget.existing,mealCents:widget.defaultMeal);
    });
  }
  @override
  Widget build(BuildContext context)=>SafeArea(child:SingleChildScrollView(
    padding:EdgeInsets.fromLTRB(24,16,24,24+MediaQuery.viewInsetsOf(context).bottom),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      Text(tr(context,"Générer un cycle"),style:Theme.of(context).textTheme.headlineSmall),
      Text(tr(context,"À partir du {0}. Les postes planifiés existants sont conservés. Horaires types : 06–14 h, 14–22 h, 22–06 h.",[dateKey(widget.day)])),
      const SizedBox(height:8),
      DropdownButtonFormField<int>(value:choice,isExpanded:true,decoration:InputDecoration(labelText:tr(context,"Cycle")),
        items:[for(var i=0;i<rotations.length;i++) DropdownMenuItem(value:i,child:Text(tr(context,rotations[i].name),overflow:TextOverflow.ellipsis))],
        onChanged:(v){if(v!=null)setState((){choice=v;preview=null;});}),
      DropdownButtonFormField<int>(value:days,decoration:InputDecoration(labelText:tr(context,"Période")),
        items:[for(final n in [30,60,90,180,365]) DropdownMenuItem(value:n,child:Text(tr(context,"{0} jours",[n])))],
        onChanged:(v){if(v!=null)setState((){days=v;preview=null;});}),
      TextField(controller:rate,onChanged:(_)=>setState(()=>preview=null),keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:tr(context,"Taux brut horaire (€)"))),
      TextField(controller:pause,onChanged:(_)=>setState(()=>preview=null),keyboardType:TextInputType.number,decoration:InputDecoration(labelText:tr(context,"Pause non rémunérée (min)"))),
      if(error!=null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      const SizedBox(height:12),
      if(preview!=null) Text(tr(context,"{0} postes à ajouter · {1} prévues",[preview!.length,hours(preview!.fold<int>(0,(n,s)=>n+s.paidMinutes))])),
      FilledButton(onPressed:preview==null?calculate:(preview!.isEmpty?null:()=>Navigator.pop(context,preview)),child:Text(preview==null?tr(context,"Prévisualiser"):tr(context,"Confirmer les postes"))),
    ]),
  ));
}


class SettingsEditor extends StatefulWidget {
  final int rate,pause,meal;
  const SettingsEditor({super.key,required this.rate,required this.pause,this.meal=0});
  @override
  State<SettingsEditor> createState()=>_SettingsEditorState();
}
class _SettingsEditorState extends State<SettingsEditor>{
  late final TextEditingController rate=TextEditingController(text:(widget.rate/100).toStringAsFixed(2));
  late final TextEditingController pause=TextEditingController(text:'${widget.pause}');
  late final TextEditingController meal=TextEditingController(text:(widget.meal/100).toStringAsFixed(2));
  String? error;
  @override
  void dispose(){rate.dispose();pause.dispose();meal.dispose();super.dispose();}
  bool localized=false;
  @override
  void didChangeDependencies(){
    super.didChangeDependencies();
    if(localized)return;
    localized=true;
    final separator=NumberFormat.decimalPattern(Localizations.localeOf(context).languageCode).symbols.DECIMAL_SEP;
    if(separator==','){
      rate.text=rate.text.replaceAll('.',',');
      meal.text=meal.text.replaceAll('.',',');
    }
  }
  Widget numberField(String label,TextEditingController controller,{bool decimal=true})=>Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(tr(context,label),style:Theme.of(context).textTheme.labelLarge),
      const SizedBox(height:6),
      Semantics(label:tr(context,label),child:TextField(
        controller:controller,keyboardType:TextInputType.numberWithOptions(decimal:decimal),
        decoration:const InputDecoration(contentPadding:EdgeInsets.symmetric(horizontal:14,vertical:15)),
      )),
    ]);
  @override
  Widget build(BuildContext context)=>SafeArea(top:false,child:SingleChildScrollView(
    padding:EdgeInsets.fromLTRB(24,20,24,24+MediaQuery.viewInsetsOf(context).bottom),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      Text(tr(context,"Réglages de travail"),style:Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height:8),
      Text(tr(context,"Valeurs proposées pour les nouveaux postes et les saisies manuelles. Les anciens relevés ne changent pas."),style:Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height:20),
      numberField("Taux brut horaire (€)",rate),
      const SizedBox(height:16),
      numberField("Pause non rémunérée (min)",pause,decimal:false),
      const SizedBox(height:16),
      numberField("Panier repas par poste (€)",meal),
      if(error!=null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      const SizedBox(height:16),
      FilledButton(onPressed:(){
        final r=double.tryParse(rate.text.replaceAll(',','.'));final p=int.tryParse(pause.text);final m=double.tryParse(meal.text.replaceAll(',','.'));
        if(m==null||!m.isFinite||m<0||m>10000||r==null||!r.isFinite||r<0||r>10000||p==null||p<0||p>=480){setState(()=>error=tr(context,"Vérifiez les deux valeurs."));return;}
        Navigator.pop(context,[(r*100).round(),p,(m*100).round()]);
      },child:Text(tr(context,"Enregistrer les réglages"))),
    ]),
  ));
}
class BackupResult {
  final String data;final bool encrypted;
  const BackupResult(this.data,{this.encrypted=false});
}
class BackupEditor extends StatefulWidget {
  final String data;
  const BackupEditor({super.key,required this.data});
  @override
  State<BackupEditor> createState()=>_BackupEditorState();
}
class _BackupEditorState extends State<BackupEditor> {
  final value=TextEditingController(),password=TextEditingController(),confirmation=TextEditingController();
  bool busy=false;
  String? error;
  Future<void> secured(bool exporting)async{
    if(password.text.length<12||password.text.length>256||(exporting&&confirmation.text!=password.text)){
      setState(()=>error=tr(context,"Mot de passe : 12 caractères minimum, confirmation identique pour exporter."));return;
    }
    setState((){busy=true;error=null;});
    try{
      final channel=const MethodChannel('shiftora/archive');
      final args={'password':password.text,if(exporting)'state':widget.data};
      if(exporting){final ok=await channel.invokeMethod<bool>('export',args);if(ok==true&&mounted)setState(()=>error=tr(context,"Archive chiffrée enregistrée."));}
      else{final data=await channel.invokeMethod<String>('import',args);if(data!=null&&mounted){Navigator.pop(context,BackupResult(data,encrypted:true));return;}}
    }catch(_){if(mounted)setState(()=>error=tr(context,"Archive indisponible, trop volumineuse ou mot de passe incorrect."));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  void dispose(){value.dispose();password.dispose();confirmation.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>SafeArea(child:SingleChildScrollView(
    padding:EdgeInsets.fromLTRB(24,16,24,24+MediaQuery.viewInsetsOf(context).bottom),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      Text(tr(context,"Sauvegarde locale"),style:Theme.of(context).textTheme.headlineSmall),
      Text(tr(context,"Archive chiffrée : contrats, relevés, frais et photos (24 Mo au maximum). Android 8 ou plus. Conservez votre mot de passe et les originaux.")),
      TextField(controller:password,obscureText:true,decoration:InputDecoration(labelText:tr(context,"Mot de passe"))),
      TextField(controller:confirmation,obscureText:true,decoration:InputDecoration(labelText:tr(context,"Confirmer pour exporter"))),
      FilledButton.icon(onPressed:busy?null:()=>secured(true),icon:const Icon(Icons.lock_outline),label:Text(tr(context,"Exporter archive chiffrée"))),
      OutlinedButton.icon(onPressed:busy?null:()=>secured(false),icon:const Icon(Icons.file_open),label:Text(tr(context,"Restaurer archive chiffrée"))),
      if(error!=null)Text(error!),
      if(busy)const LinearProgressIndicator(),
      const Divider(),

      Text(tr(context,"Copiez vos postes dans un fichier texte privé avant de désinstaller l’application. Le presse-papiers contient vos données personnelles. Les contrats sont inclus. Le pointage en cours et les réglages ne sont pas inclus.")),
      OutlinedButton.icon(onPressed:() async {
        await Clipboard.setData(ClipboardData(text:widget.data));
        if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr(context,"Sauvegarde JSON copiée."))));
      },icon:const Icon(Icons.copy),label:Text(tr(context,"Copier ma sauvegarde"))),
      const SizedBox(height:12),
      TextField(controller:value,maxLines:4,decoration:InputDecoration(labelText:tr(context,"Coller une sauvegarde JSON"))),
      const SizedBox(height:8),
      FilledButton(onPressed:busy?null:()=>Navigator.pop(context,BackupResult(value.text)),child:Text(tr(context,"Importer sans effacer mes postes"))),
    ]),
  ));
}

class LanguagePickerScreen extends StatefulWidget {
  final String selected;
  const LanguagePickerScreen({super.key,required this.selected});
  @override State<LanguagePickerScreen> createState()=>_LanguagePickerScreenState();
}
class _LanguagePickerScreenState extends State<LanguagePickerScreen>{
  final search=TextEditingController();
  String query='';
  @override void dispose(){search.dispose();super.dispose();}
  String normalized(String s){
    var result=s.toLowerCase();
    // Common accent variants; native scripts and codes are preserved.
    const groups={'a':'àáâäãå','c':'çćč','e':'èéêë','i':'ìíîï','n':'ñ','o':'òóôöõø','u':'ùúûü','y':'ýÿ','s':'š','z':'ž','l':'ł'};
    for(final e in groups.entries){for(final rune in e.value.runes){result=result.replaceAll(String.fromCharCode(rune),e.key);}}
    return result;
  }
  @override Widget build(BuildContext context){
    final aliases=<String,String>{
      'fr':'français french','en':'anglais english','es':'espagnol spanish','de':'allemand german',
      'it':'italien italian','pt':'portugais portuguese','nl':'néerlandais dutch','pl':'polonais polish',
      'ro':'roumain romanian','sv':'suédois swedish','da':'danois danish','fi':'finnois finnish',
      'nb':'norvégien norwegian','cs':'tchèque czech','tr':'turc turkish','uk':'ukrainien ukrainian',
      'ru':'russe russian','ar':'arabe arabic','zh':'chinois chinese','ja':'japonais japanese',
    };
    final options=[('system',tr(context,'Langue du téléphone')),...languageNames.entries.map((e)=>(e.key,e.value))];
    final filtered=options.where((e)=>normalized('${e.$1} ${e.$2} ${aliases[e.$1]??''}').contains(normalized(query.trim()))).toList();
    return Scaffold(
      appBar:AppBar(title:Text(tr(context,'Langue'))),
      body:SafeArea(child:Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(16,12,16,10),child:TextField(
          controller:search,onChanged:(value)=>setState(()=>query=value),
          textInputAction:TextInputAction.search,
          decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:tr(context,'Rechercher une langue'),
            suffixIcon:query.isEmpty?null:IconButton(tooltip:tr(context,'Effacer'),onPressed:(){search.clear();setState(()=>query='');},icon:const Icon(Icons.close))),
        )),
        Padding(padding:const EdgeInsets.fromLTRB(16,0,16,12),child:Align(alignment:AlignmentDirectional.centerStart,
          child:Text(tr(context,'20 langues disponibles. Les traductions partielles peuvent afficher des textes en anglais.'),style:Theme.of(context).textTheme.bodySmall))),
        Expanded(child:filtered.isEmpty?Center(child:Text(tr(context,'Aucun résultat'))):ListView.separated(
          keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,
          padding:const EdgeInsets.fromLTRB(14,0,14,18),itemCount:filtered.length,
          separatorBuilder:(_,__)=>const SizedBox(height:3),
          itemBuilder:(context,index){
            final (code,name)=filtered[index];
            final selected=code==widget.selected;
            final percent=catalogCoverage(code);
            return Card(child:ListTile(
              contentPadding:const EdgeInsetsDirectional.fromSTEB(16,0,14,0),
              leading:Icon(code=='system'?Icons.smartphone:Icons.language,size:20),
              title:Text(name),subtitle:code=='system'?null:Text(tr(context,'Catalogue : {0} %',[percent])),
              selected:selected,selectedColor:Theme.of(context).colorScheme.primary,
              trailing:selected?Icon(Icons.check_circle,color:Theme.of(context).colorScheme.primary):null,
              onTap:()=>Navigator.pop(context,code),
            ));
          },
        )),
      ])),
    );
  }
}

class PreferencesScreen extends StatelessWidget{
  final bool currencyLocked;
  final VoidCallback onWorkDefaults,onBackup,onReminders;
  final VoidCallback? onRules;
  const PreferencesScreen({super.key,required this.currencyLocked,required this.onWorkDefaults,required this.onBackup,required this.onReminders,this.onRules});
  @override
  Widget build(BuildContext context){
    final p=DisplayPreferences.maybeOf(context)!;
    Widget heading(String s)=>Padding(padding:const EdgeInsets.fromLTRB(2,16,2,6),child:Text(tr(context,s),style:Theme.of(context).textTheme.labelLarge));
    Widget choice<T>(String title,IconData icon,T value,List<(T,String)> choices,ValueChanged<T>? change)=>ListTile(
      leading:Icon(icon),title:Text(tr(context,title)),
      subtitle:Text(choices.firstWhere((pair)=>pair.$1==value).$2),
      trailing:change==null?const Icon(Icons.lock_outline,size:18):const Icon(Icons.chevron_right),
      onTap:change==null?null:()async{
        final next=await showDialog<T>(context:context,builder:(ctx)=>SimpleDialog(title:Text(tr(context,title)),children:[
          for(final option in choices)RadioListTile<T>(value:option.$1,groupValue:value,title:Text(option.$2),onChanged:(v)=>Navigator.pop(ctx,v))
        ]));
        if(next!=null)change(next);
      });
    return Scaffold(appBar:AppBar(title:Text(tr(context,'Réglages'))),body:SafeArea(child:ListView(padding:const EdgeInsets.all(14),children:[
      heading('Préférences'),
      Card(child:Column(children:[
        choice<ThemeMode>('Apparence',Icons.contrast,p.appearance,[(ThemeMode.system,tr(context,'Système')),(ThemeMode.light,tr(context,'Clair')),(ThemeMode.dark,tr(context,'Sombre'))],p.setAppearance),
        const Divider(height:1,indent:54),
        ListTile(leading:const Icon(Icons.language),title:Text(tr(context,'Langue')),
          subtitle:Text(p.language=='system'?tr(context,'Langue du téléphone'):languageNames[p.language]??p.language),
          trailing:const Icon(Icons.chevron_right),
          onTap:()async{
            final next=await Navigator.of(context).push<String>(MaterialPageRoute(builder:(_)=>LanguagePickerScreen(selected:p.language)));
            if(next!=null)p.setLanguage(next);
          }),

        const Divider(height:1,indent:54),
        SwitchListTile(secondary:const Icon(Icons.animation),title:Text(tr(context,'Animations')),subtitle:Text(tr(context,'Transitions douces')),value:p.motion,onChanged:p.setMotion),
      ])),
      heading('Calendrier'),
      Card(child:Column(children:[
        choice<int>('Début de semaine',Icons.calendar_view_week,p.weekStart,[(1,tr(context,'Lundi')),(7,tr(context,'Dimanche'))],p.setWeekStart),
        const Divider(height:1,indent:54),
        ListTile(leading:const Icon(Icons.schedule),title:Text(tr(context,'Réglages de travail')),trailing:const Icon(Icons.chevron_right),onTap:onWorkDefaults),
        ListTile(leading:const Icon(Icons.notifications_outlined),title:Text(tr(context,'Rappels de poste')),trailing:const Icon(Icons.chevron_right),onTap:onReminders),
        const Divider(height:1,indent:54),
        choice<String>('Devise',Icons.payments_outlined,p.currency,[for(final c in currencies)(c,c)],currencyLocked?null:p.setCurrency),
        Padding(padding:const EdgeInsets.fromLTRB(16,0,16,12),child:Text(tr(context,currencyLocked?'Devise définie avant le premier contrat ou relevé.':'Les montants ne sont pas convertis.'),style:Theme.of(context).textTheme.bodySmall)),
      ])),
      heading('Formats régionaux'),
      Card(child:choice<String>('Pays de référence',Icons.public,p.region,[for(final e in regions.entries)(e.key,e.key=='system'?tr(context,'Système'):e.value)],p.setRegion)),
      if(onRules!=null)Card(child:ListTile(leading:const Icon(Icons.sync),title:Text(tr(context,'Références France')),subtitle:Text(frenchRules.published),onTap:onRules)),
      heading('Données personnelles'),
      Card(child:ListTile(leading:const Icon(Icons.backup_outlined),title:Text(tr(context,'Sauvegarder et restaurer')),trailing:const Icon(Icons.chevron_right),onTap:onBackup)),
      heading('À propos'),
      Card(child:ListTile(leading:const ShiftoraMark(size:38),title:Text(tr(context,'Version bêta 0.12')),subtitle:Text(tr(context,'Les données sont stockées sur cet appareil.')))),
    ])));
  }
}


class AnnualCalendarDialog extends StatefulWidget {
  final int year;
  final List<Shift> shifts;
  const AnnualCalendarDialog({super.key,required this.year,required this.shifts});
  @override State<AnnualCalendarDialog> createState()=>_AnnualCalendarDialogState();
}
class _AnnualCalendarDialogState extends State<AnnualCalendarDialog>{
  late int year=widget.year;
  @override Widget build(BuildContext context){
    final locale=Localizations.localeOf(context).languageCode;
    return AlertDialog(title:Row(children:[IconButton(onPressed:year<=2000?null:()=>setState(()=>year--),icon:const Icon(Icons.chevron_left)),Expanded(child:Text('$year',textAlign:TextAlign.center)),IconButton(onPressed:year>=2100?null:()=>setState(()=>year++),icon:const Icon(Icons.chevron_right))]),
      content:SizedBox(width:340,child:GridView.count(shrinkWrap:true,crossAxisCount:3,childAspectRatio:1.13,mainAxisSpacing:5,crossAxisSpacing:5,children:[
        for(var m=1;m<=12;m++)Builder(builder:(context){
          final entries=widget.shifts.where((s)=>s.day.year==year&&s.day.month==m).toList();
          final days={for(final s in entries.where((s)=>s.recorded))dateKey(s.day)}.length;
          return OutlinedButton(onPressed:()=>Navigator.pop(context,year*100+m),style:OutlinedButton.styleFrom(padding:const EdgeInsets.all(4)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text(DateFormat.MMM(locale).format(DateTime(year,m)),maxLines:1),Text('$days / ${entries.where((s)=>!s.recorded).length}',style:Theme.of(context).textTheme.labelSmall)]));
        })
      ])),actions:[Text(tr(context,"Jours réels / postes prévus")),TextButton(onPressed:()=>Navigator.pop(context),child:Text(tr(context,"Fermer")))]);
  }
}
