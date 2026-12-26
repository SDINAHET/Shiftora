import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'shift.dart';
import 'contract.dart';
import 'contracts_ui.dart';
import 'brand.dart';

const brand = Color(0xff24675e);
const months = ['Janvier','Février','Mars','Avril','Mai','Juin','Juillet','Août','Septembre','Octobre','Novembre','Décembre'];
const weekdays = ['L','M','M','J','V','S','D'];

String kindLabel(ShiftKind kind) => switch (kind) {
  ShiftKind.morning => 'Matin',
  ShiftKind.evening => 'Après-midi',
  ShiftKind.night => 'Nuit',
  ShiftKind.other => 'Autre',
};

Color kindColor(ShiftKind kind) => switch (kind) {
  ShiftKind.morning => const Color(0xff38bdf8),
  ShiftKind.evening => const Color(0xfffbbf24),
  ShiftKind.night => const Color(0xffa78bfa),
  ShiftKind.other => const Color(0xff2dd4bf),
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  @override
  void initState(){
    super.initState();
    appearance=ThemeMode.values.where((m)=>m.name==widget.prefs.getString('shiftora.theme')).firstOrNull??ThemeMode.system;
  }
  Future<void> setAppearance(ThemeMode mode)async{
    if(!mounted)return;
    setState(()=>appearance=mode);
    await widget.prefs.setString('shiftora.theme',mode.name);
  }

  ThemeData theme(Brightness brightness) {
    final dark=brightness==Brightness.dark;
    final colors = ColorScheme.fromSeed(seedColor: brand, brightness: brightness);
    final base=ThemeData(useMaterial3:true,colorScheme:colors,fontFamily:'Roboto');
    return base.copyWith(
      scaffoldBackgroundColor: dark ? const Color(0xff111c20) : const Color(0xfff3f5f6),
      appBarTheme: AppBarTheme(backgroundColor:dark?const Color(0xff111c20):const Color(0xfff3f5f6),surfaceTintColor:Colors.transparent,elevation:0,toolbarHeight:52),
      cardTheme: CardThemeData(color:dark?const Color(0xff1d2b30):Colors.white,elevation:0,margin:EdgeInsets.zero,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15))),
      inputDecorationTheme: InputDecorationTheme(filled:true,contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:12),border:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:BorderSide.none)),
      navigationBarTheme: NavigationBarThemeData(height:68,backgroundColor:dark?const Color(0xff1d2b30):Colors.white,indicatorColor:colors.secondaryContainer,indicatorShape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)),labelTextStyle:WidgetStateProperty.all(const TextStyle(fontSize:11,fontWeight:FontWeight.w600))),
      dividerTheme: DividerThemeData(color:colors.outlineVariant.withValues(alpha:.5),space:16),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Shiftora',
    debugShowCheckedModeBanner: false,
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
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
  late List<Shift> shifts;
  List<WorkContract> contracts=[];
  DateTime selected = DateTime.now();
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  int page = 0;
  bool saving = false;
  bool loadFailed = false;
  DateTime? activeStart;
  Timer? ticker;
  bool showRecorded = true;
  bool weekView = false;
  int defaultRate = 1250, defaultPause = 30;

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
      final active = state['activeStart'] as String?;
      activeStart = active == null ? null : DateTime.parse(active).toLocal();
    } catch (_) {
      shifts = [];
      loadFailed = true;
    }
    try {
      final defaults=jsonDecode(widget.prefs.getString('shiftora.defaults') ?? '{}') as Map;
      final rate=defaults['rate']; final pause=defaults['pause'];
      if(rate is int && rate>=0 && rate<=1000000) defaultRate=rate;
      if(pause is int && pause>=0 && pause<480) defaultPause=pause;
    } catch(_) { /* Use safe defaults if only preferences are invalid. */ }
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
    if(state==AppLifecycleState.resumed && mounted) setState((){});
  }

  Future<bool> persist(List<Shift> next, {DateTime? clockStart, bool changeClock = false, List<WorkContract>? nextContracts}) async {
    if (saving || loadFailed) return false;
    setState(() => saving = true);
    final nextClock = changeClock ? clockStart : activeStart;
    try {
      final success = await widget.prefs.setString('shiftora.v2', jsonEncode({
        'shifts': next.map((e) => e.toJson()).toList(),
        'activeStart': nextClock?.toUtc().toIso8601String(),
        'contracts': (nextContracts??contracts).map((c)=>c.toJson()).toList(),
      }));
      if (!success) throw StateError('Storage failure');
      if (mounted) setState(() { shifts = next; activeStart = nextClock; contracts=nextContracts??contracts; });
      return true;
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible de sauvegarder. Réessayez.')));
      return false;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  List<Shift> onDay(DateTime d) => shifts.where((s) => dateKey(s.day) == dateKey(d)).toList()..sort((a,b) => a.start.compareTo(b.start));
  List<Shift> get inMonth => shifts.where((s) => s.day.year == month.year && s.day.month == month.month).toList();

  void moveMonth(int step) => setState(() {
    month = DateTime(month.year, month.month + step);
    selected = month;
  });

  Future<void> edit([Shift? current]) async {
    final result = await showModalBottomSheet<Shift>(
      context: context, isScrollControlled: true,
      builder: (context) => ShiftEditor(day: current?.day ?? selected, current: current, defaultRate:defaultRate,defaultPause:defaultPause,existing:shifts,contracts:contracts),
    );
    if (result != null && mounted) {
      await saveShift(result);
    }
  }

  Future<void> delete(Shift shift) async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Supprimer ce poste ?'),
      content: const Text('Le poste sera retiré du calendrier local.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer')),
      ],
    ));
    if (ok == true) await persist(shifts.where((s) => s.id != shift.id).toList());
  }

  WorkContract? contractOf(Shift s)=>contracts.where((c)=>c.id==s.contractId).firstOrNull;
  Pay payOf(Shift s)=>estimatePay(s,contractOf(s));
  Pay total(Iterable<Shift> entries)=>entries.fold(const Pay(),(p,s)=>p+payOf(s));
  String payCsv(List<Shift> entries)=>[
    'Date;Source;Début;Fin;Minutes payées;Base;Nuit;Froid;Brut;Panier',
    for(final s in entries) '${dateKey(s.day)};${s.recorded?"Réel":"Prévu"};${clock(s.start)};${clock(s.end)};${s.paidMinutes};${euros(payOf(s).base)};${euros(payOf(s).night)};${euros(payOf(s).cold)};${euros(payOf(s).gross)};${euros(payOf(s).meal)}',
  ].join('\n');
  Widget payDetails(Pay p)=>Padding(padding:const EdgeInsets.all(8),child:Text('Base : ${euros(p.base)} · Nuit : ${euros(p.night)} · Froid : ${euros(p.cold)}\nPaniers séparés : ${euros(p.meal)}'));
  Widget salaryCard(DateTime period){
    final actual=total(shifts.where((s)=>s.recorded&&s.day.year==period.year&&s.day.month==period.month));
    final forecast=total(forecastShifts(shifts,period));
    return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('${months[period.month-1]} ${period.year}',style:Theme.of(context).textTheme.titleMedium),
      const SizedBox(height:8),Text(euros(forecast.gross),style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.bold)),
      const Text('Brut projeté (réel + planning non remplacé)'),
      Text('Réel saisi : ${euros(actual.gross)} · ${hours(actual.minutes)}'),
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
      Text('Prochaine paie · ${c.name}',style:Theme.of(context).textTheme.titleMedium),
      Text('${dateKey(target)} à ${clock(minutesOf(target))} · indicative'),
      PayCountdown(key:ValueKey(target),target:target),
      Text('Brut projeté : ${euros(total(forecastShifts(shifts,period).where((s)=>s.contractId==c.id)).gross)}'),
    ])));
  }
  Future<void> editContract([WorkContract? current]) async {
    final result=await showModalBottomSheet<WorkContract>(context:context,isScrollControlled:true,builder:(_)=>ContractEditor(current:current));
    if(result!=null&&mounted)await persist(shifts,nextContracts:[...contracts.where((c)=>c.id!=result.id),result]);
  }
  Future<void> generateContract(WorkContract c)async{
    final from=await showDatePicker(context:context,initialDate:c.start,firstDate:DateTime(2000),lastDate:DateTime(2100,12,31));
    if(!mounted||from==null)return;
    final days=await showDialog<int>(context:context,builder:(ctx)=>SimpleDialog(title:const Text('Durée du planning'),children:[for(final n in [30,60,90,180,365])SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,n),child:Text('$n jours'))]));
    if(days==null||!mounted)return;
    final proposed=planContract(c,from,days,shifts);
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text('${proposed.length} postes à ajouter'),content:const Text('Les postes existants restent inchangés. Le planning généré reste modifiable.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirmer'))]));
    if(ok==true&&mounted&&proposed.isNotEmpty)await persist([...shifts,...proposed]);
  }
  Widget contractsPage()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Text('Mes contrats',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.bold)),
    const Text('Bêta gratuite · aucun abonnement ni compte requis.'),
    const SizedBox(height:12),FilledButton.icon(onPressed:saving||loadFailed?null:()=>editContract(),icon:const Icon(Icons.add),label:const Text('Ajouter un contrat')),
    if(contracts.isEmpty)const Padding(padding:EdgeInsets.all(16),child:Text('Ajoutez votre mission ou votre contrat pour préparer le planning et calculer la rémunération.')),
    for(final c in contracts)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(c.name,style:Theme.of(context).textTheme.titleLarge),Text(c.employer),Text('${dateKey(c.start)} → ${c.end==null?"Sans fin":dateKey(c.end!)}'),Text(patternLabel(c.pattern)),Text('${euros(c.rateOn(DateTime.now()))}/h · ${c.rates.length} taux'),
      OutlinedButton.icon(onPressed:saving||loadFailed?null:()=>editContract(c),icon:const Icon(Icons.edit),label:const Text('Modifier / augmenter le taux')),
      FilledButton.tonalIcon(onPressed:saving||loadFailed?null:()=>generateContract(c),icon:const Icon(Icons.calendar_month),label:const Text('Générer le planning')),
    ]))),
  ]);

  Widget summary({bool recorded = false}) {
    final source = inMonth.where((s) => s.recorded == recorded);
    final minutes = source.fold<int>(0, (v,s) => v + s.paidMinutes);
    final gross = source.fold<int>(0, (v,s) => v + payOf(s).gross);
    return Row(children: [
      Expanded(child: metric(recorded ? 'Heures pointées' : 'Heures prévues', hours(minutes), Icons.schedule)),
      const SizedBox(width: 8),
      Expanded(child: metric('Brut estimé', euros(gross), Icons.account_balance_wallet_outlined)),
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
    final offset = start.weekday - 1;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final count = ((offset + days + 6) ~/ 7) * 7;
    final grouped=<String,List<Shift>>{};
    for(final shift in inMonth) { grouped.putIfAbsent(dateKey(shift.day),()=>[]).add(shift); }
    final theme = Theme.of(context);
    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
      Row(children: [
        IconButton(onPressed: () => moveMonth(-1), tooltip: 'Mois précédent', icon: const Icon(Icons.chevron_left)),
        Expanded(child: Text('${months[month.month - 1]} ${month.year}', textAlign: TextAlign.center, style: theme.textTheme.titleLarge)),
        IconButton(onPressed: () => moveMonth(1), tooltip: 'Mois suivant', icon: const Icon(Icons.chevron_right)),
      ]),
      Row(children: weekdays.map((d) => Expanded(child: Center(child: Text(d)))).toList()),
      const SizedBox(height: 8),
      GridView.builder(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: count,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 3, mainAxisSpacing: 3, childAspectRatio: 1.18),
        itemBuilder: (context,index) {
          final n = index - offset + 1;
          if (n < 1 || n > days) return const SizedBox.shrink();
          final d = DateTime(month.year, month.month, n);
          final events = grouped[dateKey(d)] ?? const <Shift>[];
          final today = dateKey(d)==dateKey(DateTime.now());
          final active = dateKey(d) == dateKey(selected);
          return Semantics(button: true, selected: active, label: '$n ${months[month.month - 1]}, ${events.length} postes',
            child: InkWell(borderRadius: BorderRadius.circular(9), onTap: () => setState(() => selected = d),
              child: Ink(decoration: BoxDecoration(color: active ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(9), border:today&&!active?Border.all(color:theme.colorScheme.primary,width:1.6):null),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('$n', style: TextStyle(color: active ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface)),
                  if(events.isNotEmpty) Row(mainAxisAlignment:MainAxisAlignment.center,children:[for(final s in events.take(3)) Padding(padding:const EdgeInsets.symmetric(horizontal:1),child:Container(width:7,height:4,decoration:BoxDecoration(color:kindColor(s.kind),borderRadius:BorderRadius.circular(2))))]),
                ]),
              ),
            ),
          );
        },
      ),
    ])));
  }

  Widget dayDetails() {
    final events = onDay(selected);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${selected.day} ${months[selected.month - 1]}', style: Theme.of(context).textTheme.titleLarge),
      if(events.isEmpty) const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('Aucun poste prévu ou réalisé.')),
      ...events.map(shiftTile),
      OutlinedButton.icon(onPressed:saving||loadFailed?null:()=>recordManual(day:selected),
        icon:const Icon(Icons.edit_calendar),label:const Text('Saisir les heures de cette journée')),
    ]);
  }

  Future<void> applyRotation() async {
    final proposed = await showModalBottomSheet<List<Shift>>(
      context: context, isScrollControlled: true,
      builder: (context) => RotationEditor(day: selected, existing: shifts, defaultRate:defaultRate,defaultPause:defaultPause),
    );
    if (!mounted || proposed == null || proposed.isEmpty) return;
    if (await persist([...shifts, ...proposed]) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${proposed.length} postes ajoutés.')));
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Un pointage doit durer entre 1 minute et moins de 24 heures.')));
      return;
    }
    final result = await showModalBottomSheet<Shift>(
      context: context, isScrollControlled:true,
      builder:(context)=>ShiftEditor(day: start, current:Shift(
        id:'clock-${start.microsecondsSinceEpoch}', day:DateTime(start.year,start.month,start.day),
        kind:ShiftKind.other,start:minutesOf(start),end:minutesOf(end),pause:0,rateCents:defaultRate,
        recorded:true,elapsedMinutes:elapsed,
      ), clocking:true,existing:shifts,contracts:contracts),
    );
    if (!mounted || result == null) return;
    await saveShift(result,finishClock:true);
  }

  Future<void> cancelClock() async {
    final ok = await showDialog<bool>(context:context,builder:(context)=>AlertDialog(
      title:const Text('Abandonner ce pointage ?'),
      content:const Text('Aucun relevé ne sera créé.'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Annuler')),
        FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Abandonner')),
      ],
    ));
    if(ok==true && mounted) await persist(shifts,changeClock:true);
  }

  Widget clockPage() {
    final start = activeStart;
    final elapsed = start == null ? 0 : DateTime.now().difference(start).inSeconds.clamp(0, 999999).toInt();
    String pad(int n) => n.toString().padLeft(2,'0');
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text('Mes heures',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:8),
      FilledButton.icon(onPressed:saving||loadFailed?null:()=>recordManual(),icon:const Icon(Icons.edit_calendar),label:const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('Saisir mes heures'))),

      const SizedBox(height:8),
      Card(child:Padding(padding:const EdgeInsets.all(14),child: Column(children:[
        Icon(start==null?Icons.timer_outlined:Icons.timelapse,size:26,color:Theme.of(context).colorScheme.primary),
        const SizedBox(height:12),
        Text(start == null ? 'Prêt à pointer' : 'Poste en cours'),
        Text('${pad(elapsed~/3600)}:${pad((elapsed~/60)%60)}:${pad(elapsed%60)}',
          style:Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight:FontWeight.w700)),
        if(start!=null) Text('Début : ${clock(minutesOf(start))}'),
        const SizedBox(height:16),
        SizedBox(width:double.infinity,child:FilledButton.icon(
          onPressed:saving||loadFailed?null:(start==null?startClock:finishClock),
          icon:Icon(start==null?Icons.play_arrow:Icons.stop),
          label:Text(start==null?'Démarrer le poste':'Terminer et enregistrer'),
        )),
        if(start!=null) TextButton(onPressed:saving?null:cancelClock,child:const Text('Abandonner le pointage')),
      ]))),
      const SizedBox(height:8),
      Row(children:[
        Expanded(child:Text('Historique · ${months[month.month-1]}',style:Theme.of(context).textTheme.titleLarge)),
        IconButton(onPressed:()=>moveMonth(-1),icon:const Icon(Icons.chevron_left),tooltip:'Mois précédent'),
        IconButton(onPressed:()=>moveMonth(1),icon:const Icon(Icons.chevron_right),tooltip:'Mois suivant'),
      ]),
      summary(recorded:true),
      ...((inMonth.where((s)=>s.recorded).toList()..sort((a,b)=>shiftStart(b).compareTo(shiftStart(a)))).map(shiftTile)),
    ]);
  }

  Widget incomePage() {
    final entries = inMonth.where((s)=>s.recorded == showRecorded).toList();
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[
        IconButton(onPressed:()=>moveMonth(-1),icon:const Icon(Icons.chevron_left),tooltip:'Mois précédent'),
        Expanded(child:Text('${months[month.month-1]} ${month.year}',textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge)),
        IconButton(onPressed:()=>moveMonth(1),icon:const Icon(Icons.chevron_right),tooltip:'Mois suivant'),
      ]),
      SegmentedButton<bool>(
        segments:const [ButtonSegment(value:false,label:Text('Prévu')),ButtonSegment(value:true,label:Text('Réel'))],
        selected:{showRecorded},
        onSelectionChanged:(v)=>setState(()=>showRecorded=v.first),
      ),
      const SizedBox(height:8),salaryCard(month),
      const SizedBox(height:8),summary(recorded:showRecorded),
      payDetails(total(entries)),
      OutlinedButton.icon(onPressed:entries.isEmpty?null:() async {
        await Clipboard.setData(ClipboardData(text:payCsv(entries)));
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('CSV copié dans le presse-papiers.')));
      },icon:const Icon(Icons.copy),label:const Text('Copier le relevé CSV')),
      TextButton.icon(onPressed:()=>showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('À propos des estimations'),content:const Text('Brut indicatif avec primes configurées, hors cotisations, heures supplémentaires légales et règles spécifiques de paie. Le panier est affiché séparément. Les postes sont classés selon leur date de début.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Fermer'))])),icon:const Icon(Icons.info_outline,size:16),label:const Text('Méthode de calcul')),
      if(entries.isEmpty) const Padding(padding:EdgeInsets.all(16),child:Text('Aucun relevé pour ce mois.')),
      ...entries.map((s)=>ListTile(title:Text('${s.day.day} ${months[s.day.month-1]} · ${kindLabel(s.kind)}'),subtitle:Text(hours(s.paidMinutes)),trailing:Text(euros(payOf(s).gross)))),
    ]);
  }

  Future<void> recordManual({DateTime? day, Shift? plan}) async {
    if (saving || loadFailed) return;
    final draft = plan == null ? null : recordFromPlan(plan, 'manual-${DateTime.now().microsecondsSinceEpoch}');
    final result = await showModalBottomSheet<Shift>(
      context: context, isScrollControlled: true,
      builder: (context) => ShiftEditor(
        day: day ?? DateTime.now(), current: draft,
        manual: true, defaultRate: defaultRate, defaultPause: defaultPause,existing:shifts,contracts:contracts,
      ),
    );
    if (!mounted || result == null) return;
    if (await saveShift(result) && mounted) {
      setState(() {
        selected = result.day;
        month=DateTime(result.day.year,result.day.month);
        page=2;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Heures réelles enregistrées.')));
    }
  }

  Future<bool> saveShift(Shift result, {bool finishClock = false}) async {
    if (!validShift(result)) return false;
    final conflict = shifts.any((s) => overlaps(s,result));
    if (conflict) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Ces horaires chevauchent un relevé du même type. Vérifiez le planning ou les heures réelles.'),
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
    final monday=DateTime(now.year,now.month,now.day-now.weekday+1);
    final colors=Theme.of(context).colorScheme;
    return Row(children:[
      for(var i=0;i<7;i++)Expanded(child:Builder(builder:(context){
        final day=DateTime(monday.year,monday.month,monday.day+i);
        final today=dateKey(day)==dateKey(now);
        final events=onDay(day);
        return Semantics(button:true,label:'${day.day} ${months[day.month-1]}, ${events.length} postes',child:InkWell(
          onTap:()=>goTo(1,date:day),borderRadius:BorderRadius.circular(10),
          child:Container(margin:const EdgeInsets.symmetric(horizontal:1),padding:const EdgeInsets.symmetric(vertical:2),decoration:BoxDecoration(color:today?colors.primaryContainer:Colors.transparent,borderRadius:BorderRadius.circular(10)),
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            Text(['L','M','M','J','V','S','D'][i],style:TextStyle(fontSize:10,color:colors.onSurfaceVariant)),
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
    if(date!=null){selected=date;month=DateTime(date.year,date.month);}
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
      Text('Prochaines paies',style:Theme.of(ctx).textTheme.titleLarge),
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
          Text('Votre journée',style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800,letterSpacing:-.8)),
          Text('${now.day} ${months[now.month-1]} ${now.year}',style:TextStyle(color:colors.onSurfaceVariant,fontSize:12)),
        ])),
        if(activeStart!=null)TextButton.icon(onPressed:()=>goTo(2),icon:const Icon(Icons.timelapse,size:18),label:const Text('Pointage en cours')),
      ]),
      const SizedBox(height:8),
      Card(color:const Color(0xff163d42),child:InkWell(borderRadius:BorderRadius.circular(15),onTap:()=>goTo(3,date:now),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text('${months[now.month-1]} · Brut projeté',style:const TextStyle(color:light,fontSize:12,fontWeight:FontWeight.w500))),const Icon(Icons.arrow_outward,color:light,size:17)]),
        const SizedBox(height:4),
        Text(euros(forecast.gross),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:30,height:1.12,fontWeight:FontWeight.w800,letterSpacing:-1.1,color:Colors.white)),
        Text('Réel saisi : ${euros(actual.gross)}',style:const TextStyle(color:light,fontSize:12)),
        const SizedBox(height:8),
        ClipRRect(borderRadius:BorderRadius.circular(8),child:LinearProgressIndicator(value:forecast.minutes==0?0.0:(actual.minutes/forecast.minutes).clamp(0,1).toDouble(),backgroundColor:const Color(0xff335b5e),color:const Color(0xff9ee4c5),minHeight:5)),
        const SizedBox(height:7),
        Row(children:[
          Expanded(child:miniValue('Heures réelles',hours(actual.minutes),color:Colors.white,labelColor:light)),
          Expanded(child:miniValue('Total prévu',hours(forecast.minutes),color:Colors.white,labelColor:light)),
          Expanded(child:miniValue('${months[prev.month-1]} réel',euros(prevPay.gross),color:Colors.white,labelColor:light)),
        ]),
      ])))),
      const SizedBox(height:7),
      compactCard(Row(children:[
        Container(width:40,height:40,decoration:BoxDecoration(color:colors.secondaryContainer,borderRadius:BorderRadius.circular(13)),child:Icon(Icons.account_balance_wallet_outlined,color:colors.onSecondaryContainer,size:21)),
        const SizedBox(width:11),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Prochaine paie',style:TextStyle(fontSize:12,fontWeight:FontWeight.w600)),
          if(payment==null)const Text('Configurer la date dans Contrats',style:TextStyle(fontSize:13))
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
        compactLink(icon:Icons.calendar_month_outlined,title:next!=null&&shiftStart(next).isBefore(now)?'Poste en cours (planning)':'Prochain poste',detail:next==null?'Aucun poste prévu':'${next.day.day} ${months[next.day.month-1]} · ${clock(next.start)}–${clock(next.end)}',onTap:()=>goTo(1,date:next?.day??now)),
        const Divider(height:5),
        compactLink(icon:Icons.check_circle_outline,title:'Aujourd’hui',detail:todayActual.minutes>0?'${hours(todayActual.minutes)} enregistrées · ${euros(todayActual.gross)}':today.isEmpty?'Aucune heure enregistrée':'${today.length} poste(s) au planning',onTap:()=>goTo(1,date:now)),
      ])),
      const SizedBox(height:7),
      FilledButton.icon(onPressed:saving||loadFailed?null:()=>recordManual(),icon:const Icon(Icons.edit_calendar_outlined,size:20),label:const Text('Saisir mes heures'),style:FilledButton.styleFrom(minimumSize:const Size(0,50),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15)))),
      const SizedBox(height:5),
      Center(child:TextButton.icon(onPressed:()=>goTo(2,date:now),icon:const Icon(Icons.timer_outlined,size:18),label:Text(activeStart!=null?'Voir le chronomètre':'Chronomètre'))),
    ]);
  }

  Widget shiftTile(Shift s) {
    final color=kindColor(s.kind);
    return Card(child:ListTile(
      leading:Container(width:6,height:52,decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(4))),
      title:Text('${clock(s.start)} – ${clock(s.end)}',style:const TextStyle(fontWeight:FontWeight.w800)),
      subtitle:Text('${s.recorded?"Réel":"Prévu"} · ${kindLabel(s.kind)} · ${hours(s.paidMinutes)}\n${dateKey(s.day)} · ${euros(payOf(s).gross)} brut'),
      isThreeLine:true,
      onTap:saving||loadFailed?null:()=>edit(s),
      trailing:PopupMenuButton<String>(
        tooltip:'Actions du poste',
        enabled:!saving&&!loadFailed,
        onSelected:(v) {
          if(v=='edit') edit(s);
          if(v=='actual') recordManual(day:s.day,plan:s);
          if(v=='delete') delete(s);
        },
        itemBuilder:(context)=>[
          const PopupMenuItem(value:'edit',child:Text('Modifier')),
          if(!s.recorded) const PopupMenuItem(value:'actual',child:Text('Reporter en heures réelles')),
          const PopupMenuItem(value:'delete',child:Text('Supprimer')),
        ],
      ),
    ));
  }

  Widget weekCalendar() {
    final first=DateTime(selected.year,selected.month,selected.day-(selected.weekday-1));
    return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
      Row(children:[
        IconButton(icon:const Icon(Icons.chevron_left),tooltip:'Semaine précédente',onPressed:()=>shiftWeek(-1)),
        Expanded(child:Text('${first.day} ${months[first.month-1]}',textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleMedium)),
        IconButton(icon:const Icon(Icons.chevron_right),tooltip:'Semaine suivante',onPressed:()=>shiftWeek(1)),
      ]),
      for(var i=0;i<7;i++)
        Builder(builder:(context){
          final day=DateTime(first.year,first.month,first.day+i);
          final events=onDay(day);
          return ListTile(
            contentPadding:const EdgeInsets.symmetric(horizontal:4),
            title:Text('${weekdays[i]} ${day.day} ${months[day.month-1]}'),
            subtitle:Text(events.isEmpty?'Repos / non renseigné':events.map((s)=>'${clock(s.start)}–${clock(s.end)} · ${s.recorded?"réel":"prévu"}').join(' / ')),
            selected:dateKey(day)==dateKey(selected),
            trailing:const Icon(Icons.chevron_right),
            onTap:()=>setState((){selected=day;month=DateTime(day.year,day.month);}),
          );
        }),
    ])));
  }

  void shiftWeek(int step) => setState((){
    selected=DateTime(selected.year,selected.month,selected.day+7*step);
    month=DateTime(selected.year,selected.month);
  });

  Future<void> settings() async {
    final value=await showModalBottomSheet<List<int>>(
      context:context,isScrollControlled:true,
      builder:(context)=>SettingsEditor(rate:defaultRate,pause:defaultPause),
    );
    if(!mounted||value==null)return;
    try {
      final ok=await widget.prefs.setString('shiftora.defaults',jsonEncode({'rate':value[0],'pause':value[1]}));
      if(!ok) throw StateError('Storage error');
      if(mounted)setState((){defaultRate=value[0];defaultPause=value[1];});
    } catch(_) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Impossible de sauvegarder les réglages.')));
    }
  }

  Future<void> backup() async {
    final value=await showModalBottomSheet<String>(
      context:context,isScrollControlled:true,
      builder:(context)=>BackupEditor(data:jsonEncode({'schema':1,'shifts':shifts.map((s)=>s.toJson()).toList(),'contracts':contracts.map((c)=>c.toJson()).toList()})),
    );
    if(!mounted||value==null)return;
    try {
      if(value.length>3000000) throw const FormatException('Archive trop volumineuse');
      final obj=jsonDecode(value) as Map;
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
      var added=0;
      final ids=shifts.map((s)=>s.id).toSet();
      for(final s in incoming){
        if(!ids.contains(s.id)&&!merged.any((x)=>overlaps(x,s))) {merged.add(s);ids.add(s.id);added++;}
      }
      if(await persist(merged,nextContracts:mergedContracts)&&mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$added relevés importés, les doublons et chevauchements ont été ignorés.')));
    } catch(_) {
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sauvegarde invalide. Aucune donnée modifiée.')));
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
          tooltip:'Apparence',
          icon:Icon(switch(widget.appearance){ThemeMode.system=>Icons.brightness_auto_outlined,ThemeMode.light=>Icons.light_mode_outlined,ThemeMode.dark=>Icons.dark_mode_outlined}),
          initialValue:widget.appearance,onSelected:widget.onAppearance,
          itemBuilder:(context)=>const [
            PopupMenuItem(value:ThemeMode.system,child:ListTile(leading:Icon(Icons.brightness_auto_outlined),title:Text('Système'),dense:true)),
            PopupMenuItem(value:ThemeMode.light,child:ListTile(leading:Icon(Icons.light_mode_outlined),title:Text('Clair'),dense:true)),
            PopupMenuItem(value:ThemeMode.dark,child:ListTile(leading:Icon(Icons.dark_mode_outlined),title:Text('Sombre'),dense:true)),
          ],
        ),
        IconButton(tooltip:'Sauvegarde',icon:const Icon(Icons.backup_outlined),onPressed:saving||loadFailed?null:backup),
        IconButton(tooltip:'Réglages',icon:const Icon(Icons.settings_outlined),onPressed:settings),
      ],
    ),
    body: SafeArea(child: ListView(key:ValueKey(page),padding: EdgeInsets.fromLTRB(14, 8, 14, page==1?80:12), children: [
      if (loadFailed) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Les données locales sont illisibles. Les modifications sont bloquées pour ne pas écraser les données.'))),
      if(page == 0) dashboard(),
      if (page == 1) ...[
        Row(children:[
          Expanded(child:Text('Planning',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800))),
          TextButton.icon(onPressed:()=>setState((){selected=DateTime.now();month=DateTime(selected.year,selected.month);}),icon:const Icon(Icons.today),label:const Text('Aujourd’hui')),
        ]),
        SegmentedButton<bool>(
          segments:const[ButtonSegment(value:false,label:Text('Mois')),ButtonSegment(value:true,label:Text('Semaine'))],
          selected:{weekView},onSelectionChanged:(v)=>setState(()=>weekView=v.first),
        ),
        const SizedBox(height:8),
        if(weekView) weekCalendar() else calendar(),
        Wrap(spacing:12,runSpacing:6,children:[for(final k in ShiftKind.values) Row(mainAxisSize:MainAxisSize.min,children:[
          Icon(Icons.circle,size:10,color:kindColor(k)),const SizedBox(width:4),Text(kindLabel(k))
        ])]),
        const SizedBox(height:8),
        summary(),
        OutlinedButton.icon(onPressed:saving||loadFailed?null:applyRotation,icon:const Icon(Icons.repeat),label:const Text('Générer un cycle')),
        const SizedBox(height:12),dayDetails()
      ],
      if(page == 2) clockPage(),
      if(page == 3) incomePage(),
      if(page == 4) contractsPage(),
    ])),
    floatingActionButton: page == 1 ? FloatingActionButton.extended(
      onPressed: saving || loadFailed ? null : () => edit(), icon: const Icon(Icons.add), label: const Text('Poste prévu')) : null,
    bottomNavigationBar: NavigationBar(selectedIndex: page, onDestinationSelected: (i) => setState(() => page=i), destinations: const [
      NavigationDestination(icon: Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'Accueil'),
      NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Planning'),
      NavigationDestination(icon: Icon(Icons.timer_outlined), selectedIcon: Icon(Icons.timer), label: 'Heures'),
      NavigationDestination(icon: Icon(Icons.wallet_outlined), selectedIcon: Icon(Icons.wallet), label: 'Revenus'),
      NavigationDestination(icon: Icon(Icons.badge_outlined), selectedIcon: Icon(Icons.badge), label: 'Contrats'),
    ]),
  );
}

class ShiftEditor extends StatefulWidget {
  final DateTime day;
  final Shift? current;
  final bool clocking, manual;
  final int defaultRate,defaultPause;
  final List<Shift> existing;
  final List<WorkContract> contracts;
  const ShiftEditor({super.key, required this.day, this.current, this.clocking = false,this.manual=false,this.defaultRate=1250,this.defaultPause=30,this.existing=const[],this.contracts=const[]});
  @override
  State<ShiftEditor> createState() => _ShiftEditorState();
}

class _ShiftEditorState extends State<ShiftEditor> {
  late ShiftKind kind;
  late DateTime day;
  late int start, end;
  late TextEditingController pause, rate;
  String? contractId;
  bool overrideRate=false,mealEligible=true,coldEligible=true;
  WorkContract? get contract=>widget.contracts.where((c)=>c.id==contractId).firstOrNull;
  void syncRate(){if(contract!=null&&!overrideRate)rate.text=(contract!.rateOn(day)/100).toStringAsFixed(2);}
  void chooseContract(String? id){contractId=id;overrideRate=false;syncRate();}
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
    if(contractId==null&&(s==null||widget.clocking)&&active.length==1)contractId=active.first.id;
    if(contract?.covers(day)!=true)contractId=null;syncRate();
  }
  @override
  void dispose() { pause.dispose(); rate.dispose(); super.dispose(); }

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
    if(picked!=null&&mounted)setState((){day=picked;if(contract?.covers(day)!=true)contractId=null;syncRate();});
  }

  void save() {
    final p=int.tryParse(pause.text);
    final r=double.tryParse(rate.text.replaceAll(',','.'));
    final original = widget.current;
    final elapsed = original != null && original.recorded && dateKey(day)==dateKey(original.day) && start == original.start && end == original.end ? original.elapsedMinutes : null;
    final duration=elapsed ?? (end<start ? end+1440-start : end-start);
    if (p==null || p<0 || p>=duration || r==null || !r.isFinite || r<0 || r>10000) {
      setState(() => error='Vérifiez les horaires, la pause et le taux horaire.');
      return;
    }
    final actual=widget.manual || original?.recorded==true;
    final result=Shift(id: widget.current?.id ?? DateTime.now().microsecondsSinceEpoch.toString(), day: day, kind: kind, start: start,end:end,pause:p,rateCents:(r*100).round(), recorded:actual, elapsedMinutes:elapsed,contractId:contractId,rateOverride:overrideRate,mealEligible:mealEligible,coldEligible:coldEligible);
    // A real record cannot describe a future day or future local end time.
    if(actual && !widget.clocking && shiftEnd(result).isAfter(DateTime.now())) {
      setState(()=>error='Pour les heures futures, utilisez le planning. Sélectionnez une journée terminée.');
      return;
    }
    if(widget.existing.any((s)=>overlaps(s,result))) {
      setState(()=>error='Ce poste chevauche un relevé du même type. Corrigez les heures avant de continuer.');
      return;
    }
    Navigator.pop(context,result);
  }

  @override
  Widget build(BuildContext context) => SafeArea(child: SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(24,16,24,24+MediaQuery.viewInsetsOf(context).bottom),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.clocking ? 'Valider le pointage' : (widget.manual ? 'Saisie manuelle des heures' : (widget.current == null ? 'Nouveau poste prévu' : 'Modifier le poste')), style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      OutlinedButton.icon(onPressed:widget.clocking?null:pickDate,icon:const Icon(Icons.calendar_today),label:Text(dateKey(day))),
      const SizedBox(height:8),
      DropdownButtonFormField<ShiftKind>(value: kind,
        decoration: const InputDecoration(labelText: 'Type de poste'),
        items: ShiftKind.values.map((k) => DropdownMenuItem(value:k,child:Text(kindLabel(k)))).toList(),
        onChanged: (v) { if(v!=null) setState(()=>kind=v); }),
      Row(children:[Expanded(child:OutlinedButton(onPressed:widget.clocking?null:()=>pick(true),child:Text('Début ${clock(start)}'))),
        const SizedBox(width:8), Expanded(child:OutlinedButton(onPressed:widget.clocking?null:()=>pick(false),child:Text('Fin ${clock(end)}')))]),
      TextField(controller:pause,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Pause non rémunérée (min)')),
      if(widget.contracts.isNotEmpty)...[
        DropdownButtonFormField<String>(value:contractId??'',isExpanded:true,decoration:const InputDecoration(labelText:'Contrat'),items:[const DropdownMenuItem(value:'',child:Text('Sans contrat')),for(final c in widget.contracts.where((c)=>c.covers(day)))DropdownMenuItem(value:c.id,child:Text(c.name))],onChanged:(v)=>setState(()=>chooseContract(v==''?null:v))),
        if(contract!=null)...[
          if(!widget.clocking)OutlinedButton(onPressed:()=>setState((){kind=kindOn(contract!,day)??kind;final slot=contract!.slots[kind]!;start=slot.start;end=slot.end;pause.text='${slot.pause}';}),child:const Text('Reprendre les horaires du contrat')),
          SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Taux exceptionnel pour ce poste'),value:overrideRate,onChanged:(v)=>setState((){overrideRate=v;syncRate();})),
          SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Panier repas'),value:mealEligible,onChanged:(v)=>setState(()=>mealEligible=v)),
          SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Prime froid'),value:coldEligible,onChanged:(v)=>setState(()=>coldEligible=v)),
        ],
      ],
      TextField(controller:rate,enabled:contract==null||overrideRate,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Taux brut horaire (€)')),
      if(end<start) const Text('Fin du poste le lendemain.'),
      if(error!=null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      const SizedBox(height:16), FilledButton(onPressed:save,child:const Text('Enregistrer')),
    ]),
  ));
}

class RotationEditor extends StatefulWidget {
  final DateTime day;
  final List<Shift> existing;
  final int defaultRate,defaultPause;
  const RotationEditor({super.key,required this.day,required this.existing,this.defaultRate=1250,this.defaultPause=30});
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
      setState(() { error='Vérifiez le taux et la pause.'; preview=null; });return;
    }
    setState((){
      error=null;
      preview=generateRotation(start:widget.day,days:days,rotation:rotations[choice],rateCents:(r*100).round(),pause:p,existing:widget.existing);
    });
  }
  @override
  Widget build(BuildContext context)=>SafeArea(child:SingleChildScrollView(
    padding:EdgeInsets.fromLTRB(24,16,24,24+MediaQuery.viewInsetsOf(context).bottom),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      Text('Générer un cycle',style:Theme.of(context).textTheme.headlineSmall),
      Text('À partir du ${dateKey(widget.day)}. Les postes planifiés existants sont conservés. Horaires types : 06–14 h, 14–22 h, 22–06 h.'),
      const SizedBox(height:8),
      DropdownButtonFormField<int>(value:choice,isExpanded:true,decoration:const InputDecoration(labelText:'Cycle'),
        items:[for(var i=0;i<rotations.length;i++) DropdownMenuItem(value:i,child:Text(rotations[i].name,overflow:TextOverflow.ellipsis))],
        onChanged:(v){if(v!=null)setState((){choice=v;preview=null;});}),
      DropdownButtonFormField<int>(value:days,decoration:const InputDecoration(labelText:'Période'),
        items:[for(final n in [30,60,90,180,365]) DropdownMenuItem(value:n,child:Text('$n jours'))],
        onChanged:(v){if(v!=null)setState((){days=v;preview=null;});}),
      TextField(controller:rate,onChanged:(_)=>setState(()=>preview=null),keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Taux brut horaire (€)')),
      TextField(controller:pause,onChanged:(_)=>setState(()=>preview=null),keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Pause non rémunérée (min)')),
      if(error!=null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      const SizedBox(height:12),
      if(preview!=null) Text('${preview!.length} postes à ajouter · ${hours(preview!.fold<int>(0,(n,s)=>n+s.paidMinutes))} prévues'),
      FilledButton(onPressed:preview==null?calculate:(preview!.isEmpty?null:()=>Navigator.pop(context,preview)),child:Text(preview==null?'Prévisualiser':'Confirmer les postes')),
    ]),
  ));
}


class SettingsEditor extends StatefulWidget {
  final int rate,pause;
  const SettingsEditor({super.key,required this.rate,required this.pause});
  @override
  State<SettingsEditor> createState()=>_SettingsEditorState();
}
class _SettingsEditorState extends State<SettingsEditor>{
  late final TextEditingController rate=TextEditingController(text:(widget.rate/100).toStringAsFixed(2));
  late final TextEditingController pause=TextEditingController(text:'${widget.pause}');
  String? error;
  @override
  void dispose(){rate.dispose();pause.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>SafeArea(child:SingleChildScrollView(
    padding:EdgeInsets.fromLTRB(24,16,24,24+MediaQuery.viewInsetsOf(context).bottom),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      Text('Réglages de travail',style:Theme.of(context).textTheme.headlineSmall),
      const Text('Valeurs proposées pour les nouveaux postes et les saisies manuelles. Les anciens relevés ne changent pas.'),
      TextField(controller:rate,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Taux brut horaire (€)')),
      TextField(controller:pause,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Pause non rémunérée (min)')),
      if(error!=null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      const SizedBox(height:16),
      FilledButton(onPressed:(){
        final r=double.tryParse(rate.text.replaceAll(',','.'));final p=int.tryParse(pause.text);
        if(r==null||!r.isFinite||r<0||r>10000||p==null||p<0||p>=480){setState(()=>error='Vérifiez les deux valeurs.');return;}
        Navigator.pop(context,[(r*100).round(),p]);
      },child:const Text('Enregistrer les réglages')),
    ]),
  ));
}
class BackupEditor extends StatefulWidget {
  final String data;
  const BackupEditor({super.key,required this.data});
  @override
  State<BackupEditor> createState()=>_BackupEditorState();
}
class _BackupEditorState extends State<BackupEditor> {
  final value=TextEditingController();
  @override
  void dispose(){value.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>SafeArea(child:SingleChildScrollView(
    padding:EdgeInsets.fromLTRB(24,16,24,24+MediaQuery.viewInsetsOf(context).bottom),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      Text('Sauvegarde locale',style:Theme.of(context).textTheme.headlineSmall),
      const Text('Copiez vos postes dans un fichier texte privé avant de désinstaller l’application. Le presse-papiers contient vos données personnelles. Les contrats sont inclus. Le pointage en cours et les réglages ne sont pas inclus.'),
      OutlinedButton.icon(onPressed:() async {
        await Clipboard.setData(ClipboardData(text:widget.data));
        if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sauvegarde JSON copiée.')));
      },icon:const Icon(Icons.copy),label:const Text('Copier ma sauvegarde')),
      const SizedBox(height:12),
      TextField(controller:value,maxLines:4,decoration:const InputDecoration(labelText:'Coller une sauvegarde JSON')),
      const SizedBox(height:8),
      FilledButton(onPressed:()=>Navigator.pop(context,value.text),child:const Text('Importer sans effacer mes postes')),
    ]),
  ));
}
