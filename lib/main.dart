import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'shift.dart';

const brand = Color(0xff5665e8);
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

class Shiftora extends StatelessWidget {
  final SharedPreferences prefs;
  const Shiftora({super.key, required this.prefs});

  ThemeData theme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(seedColor: brand, brightness: brightness);
    return ThemeData(useMaterial3: true, colorScheme: colors,
      scaffoldBackgroundColor: brightness == Brightness.dark ? const Color(0xff101827) : const Color(0xfff5f6fb));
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
    home: CalendarScreen(prefs: prefs),
  );
}

class CalendarScreen extends StatefulWidget {
  final SharedPreferences prefs;
  const CalendarScreen({super.key, required this.prefs});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late List<Shift> shifts;
  DateTime selected = DateTime.now();
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  int page = 0;
  bool saving = false;
  bool loadFailed = false;
  DateTime? activeStart;
  Timer? ticker;
  bool showRecorded = false;

  @override
  void initState() {
    super.initState();
    try {
      final raw = widget.prefs.getString('shiftora.v2');
      final state = raw == null
          ? <String, dynamic>{'shifts': jsonDecode(widget.prefs.getString('shifts.v1') ?? '[]')}
          : Map<String, dynamic>.from(jsonDecode(raw) as Map);
      shifts = (state['shifts'] as List).map((e) => Shift.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      final active = state['activeStart'] as String?;
      activeStart = active == null ? null : DateTime.parse(active).toLocal();
    } catch (_) {
      shifts = [];
      loadFailed = true;
    }
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && activeStart != null && page == 1) setState(() {});
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    super.dispose();
  }

  Future<bool> persist(List<Shift> next, {DateTime? clockStart, bool changeClock = false}) async {
    if (saving || loadFailed) return false;
    setState(() => saving = true);
    final nextClock = changeClock ? clockStart : activeStart;
    try {
      final success = await widget.prefs.setString('shiftora.v2', jsonEncode({
        'shifts': next.map((e) => e.toJson()).toList(),
        'activeStart': nextClock?.toUtc().toIso8601String(),
      }));
      if (!success) throw StateError('Storage failure');
      if (mounted) setState(() { shifts = next; activeStart = nextClock; });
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
      builder: (context) => ShiftEditor(day: current?.day ?? selected, current: current),
    );
    if (result != null && mounted) {
      await persist([...shifts.where((s) => s.id != result.id), result]);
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

  Widget summary({bool recorded = false}) {
    final source = inMonth.where((s) => s.recorded == recorded);
    final minutes = source.fold<int>(0, (v,s) => v + s.paidMinutes);
    final gross = source.fold<int>(0, (v,s) => v + s.grossCents);
    return Row(children: [
      Expanded(child: metric(recorded ? 'Heures pointées' : 'Heures prévues', hours(minutes), Icons.schedule)),
      const SizedBox(width: 8),
      Expanded(child: metric('Brut estimé', euros(gross), Icons.account_balance_wallet_outlined)),
    ]);
  }

  Widget metric(String caption, String value, IconData icon) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 8),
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
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 4, mainAxisSpacing: 4),
        itemBuilder: (context,index) {
          final n = index - offset + 1;
          if (n < 1 || n > days) return const SizedBox.shrink();
          final d = DateTime(month.year, month.month, n);
          final events = onDay(d);
          final active = dateKey(d) == dateKey(selected);
          return Semantics(button: true, selected: active, label: '$n ${months[month.month - 1]}, ${events.length} postes',
            child: InkWell(borderRadius: BorderRadius.circular(9), onTap: () => setState(() => selected = d),
              child: Ink(decoration: BoxDecoration(color: active ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(9)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('$n', style: TextStyle(color: active ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface)),
                  if (events.isNotEmpty) Container(width: 16, height: 4, decoration: BoxDecoration(color: kindColor(events.first.kind), borderRadius: BorderRadius.circular(2))),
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
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${selected.day} ${months[selected.month - 1]}', style: Theme.of(context).textTheme.titleLarge),
      if (events.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Aucun poste prévu.')),
      ...events.map((s) => Card(child: ListTile(
        leading: Icon(Icons.circle, color: kindColor(s.kind)),
        title: Text('${kindLabel(s.kind)} · ${clock(s.start)} – ${clock(s.end)}'),
        subtitle: Text('${s.recorded ? "Pointage" : "Planning"} · ${hours(s.paidMinutes)} · ${euros(s.grossCents)} brut'),
        onTap: saving || loadFailed ? null : () => edit(s),
        trailing: IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.delete_outline), onPressed: saving || loadFailed ? null : () => delete(s)),
      ))),
    ]);
  }

  Widget nextShiftCard() {
    final now = DateTime.now();
    final planned = shifts.where((s) => !s.recorded &&
      DateTime(s.day.year,s.day.month,s.day.day,s.start~/60,s.start%60).isAfter(now)).toList()
      ..sort((a,b) => DateTime(a.day.year,a.day.month,a.day.day,a.start~/60,a.start%60)
          .compareTo(DateTime(b.day.year,b.day.month,b.day.day,b.start~/60,b.start%60)));
    final next = planned.isEmpty ? null : planned.first;
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.primaryContainer,
      child: Padding(padding: const EdgeInsets.all(20), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Prochain poste', style: TextStyle(color: colors.onPrimaryContainer)),
          const SizedBox(height:8),
          Text(next == null ? 'Votre planning est prêt' : '${clock(next.start)} — ${clock(next.end)}',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: colors.onPrimaryContainer, fontWeight: FontWeight.bold)),
          const SizedBox(height:4),
          Text(next == null ? 'Ajoutez un poste ou générez un cycle.' :
            '${next.day.day} ${months[next.day.month-1]} · ${kindLabel(next.kind)}',
            style: TextStyle(color: colors.onPrimaryContainer)),
        ],
      )),
    );
  }

  Future<void> applyRotation() async {
    final proposed = await showModalBottomSheet<List<Shift>>(
      context: context, isScrollControlled: true,
      builder: (context) => RotationEditor(day: selected, existing: shifts),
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
        kind:ShiftKind.other,start:minutesOf(start),end:minutesOf(end),pause:0,rateCents:1250,
        recorded:true,elapsedMinutes:elapsed,
      ), clocking:true),
    );
    if (!mounted || result == null) return;
    await persist([...shifts.where((s)=>s.id != result.id),result],changeClock:true);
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
      Text('Pointage',style:Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height:12),
      Card(child:Padding(padding:const EdgeInsets.all(24),child: Column(children:[
        Icon(start==null?Icons.timer_outlined:Icons.timelapse,size:44,color:Theme.of(context).colorScheme.primary),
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
      const Padding(padding:EdgeInsets.all(8),child:Text('Le pointage reste actif après fermeture de l’application. Les pauses non rémunérées sont saisies à la fin. Les pointages sont séparés du planning.')),
      Text('Ce mois-ci',style:Theme.of(context).textTheme.titleLarge),
      summary(recorded:true),
      ...inMonth.where((s)=>s.recorded).map((s)=>Card(child:ListTile(
        title:Text('${dateKey(s.day)} · ${hours(s.paidMinutes)}'),subtitle:Text(euros(s.grossCents)),
        onTap:saving||loadFailed?null:()=>edit(s),
      ))),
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
        segments:const [ButtonSegment(value:false,label:Text('Prévu')),ButtonSegment(value:true,label:Text('Pointé'))],
        selected:{showRecorded},
        onSelectionChanged:(v)=>setState(()=>showRecorded=v.first),
      ),
      const SizedBox(height:8),summary(recorded:showRecorded),
      OutlinedButton.icon(onPressed:entries.isEmpty?null:() async {
        await Clipboard.setData(ClipboardData(text:shiftsCsv(entries)));
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('CSV copié dans le presse-papiers.')));
      },icon:const Icon(Icons.copy),label:const Text('Copier le relevé CSV')),
      const Padding(padding:EdgeInsets.all(8),child:Text('Estimation brute selon le taux saisi, hors majorations, cotisations et règles de paie. Les postes sont classés selon leur date de début. Utilisez le filtre pour éviter de comptabiliser deux fois les mêmes heures.')),
      if(entries.isEmpty) const Padding(padding:EdgeInsets.all(16),child:Text('Aucun relevé pour ce mois.')),
      ...entries.map((s)=>ListTile(title:Text('${s.day.day} ${months[s.day.month-1]} · ${kindLabel(s.kind)}'),subtitle:Text(hours(s.paidMinutes)),trailing:Text(euros(s.grossCents)))),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('shiftora', style: TextStyle(fontWeight: FontWeight.w800)),
      actions: [IconButton(tooltip: 'Aujourd’hui', icon: const Icon(Icons.today), onPressed: () => setState(() {
        selected = DateTime.now(); month = DateTime(selected.year,selected.month); page = 0;
      }))]),
    body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 92), children: [
      if (loadFailed) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Les données locales sont illisibles. Les modifications sont bloquées pour ne pas écraser les données.'))),
      if (page == 0) ...[
        nextShiftCard(),summary(),calendar(),
        OutlinedButton.icon(onPressed:saving||loadFailed?null:applyRotation,icon:const Icon(Icons.repeat),label:const Text('Générer un cycle')),
        const SizedBox(height:12),dayDetails()
      ],
      if(page == 1) clockPage(),
      if(page == 2) incomePage(),
    ])),
    floatingActionButton: page == 0 ? FloatingActionButton.extended(
      onPressed: saving || loadFailed ? null : () => edit(), icon: const Icon(Icons.add), label: const Text('Poste')) : null,
    bottomNavigationBar: NavigationBar(selectedIndex: page, onDestinationSelected: (i) => setState(() => page=i), destinations: const [
      NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Planning'),
      NavigationDestination(icon: Icon(Icons.timer_outlined), selectedIcon: Icon(Icons.timer), label: 'Pointage'),
      NavigationDestination(icon: Icon(Icons.wallet_outlined), selectedIcon: Icon(Icons.wallet), label: 'Revenus'),
    ]),
  );
}

class ShiftEditor extends StatefulWidget {
  final DateTime day;
  final Shift? current;
  final bool clocking;
  const ShiftEditor({super.key, required this.day, this.current, this.clocking = false});
  @override
  State<ShiftEditor> createState() => _ShiftEditorState();
}

class _ShiftEditorState extends State<ShiftEditor> {
  late ShiftKind kind;
  late int start, end;
  late TextEditingController pause, rate;
  String? error;
  @override
  void initState() {
    super.initState();
    final s = widget.current;
    kind=s?.kind ?? ShiftKind.morning; start=s?.start ?? 300; end=s?.end ?? 780;
    pause=TextEditingController(text: '${s?.pause ?? 30}');
    rate=TextEditingController(text: ((s?.rateCents ?? 1250)/100).toStringAsFixed(2));
  }
  @override
  void dispose() { pause.dispose(); rate.dispose(); super.dispose(); }

  Future<void> pick(bool beginning) async {
    final value = beginning ? start : end;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: value~/60, minute: value%60));
    if (t != null && mounted) setState(() { if (beginning) { start=t.hour*60+t.minute; } else { end=t.hour*60+t.minute; } });
  }

  void save() {
    final p=int.tryParse(pause.text);
    final r=double.tryParse(rate.text.replaceAll(',','.'));
    final original = widget.current;
    final elapsed = original != null && original.recorded && start == original.start && end == original.end ? original.elapsedMinutes : null;
    final duration=elapsed ?? (end<start ? end+1440-start : end-start);
    if (p==null || p<0 || p>=duration || r==null || !r.isFinite || r<0 || r>10000) {
      setState(() => error='Vérifiez les horaires, la pause et le taux horaire.');
      return;
    }
    Navigator.pop(context, Shift(id: widget.current?.id ?? DateTime.now().microsecondsSinceEpoch.toString(), day: widget.day, kind: kind, start: start,end:end,pause:p,rateCents:(r*100).round(), recorded:original?.recorded ?? false, elapsedMinutes:elapsed));
  }

  @override
  Widget build(BuildContext context) => SafeArea(child: SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(24,16,24,24+MediaQuery.viewInsetsOf(context).bottom),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.clocking ? 'Valider le pointage' : (widget.current == null ? 'Nouveau poste' : 'Modifier le poste'), style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      DropdownButtonFormField<ShiftKind>(value: kind,
        decoration: const InputDecoration(labelText: 'Type de poste'),
        items: ShiftKind.values.map((k) => DropdownMenuItem(value:k,child:Text(kindLabel(k)))).toList(),
        onChanged: (v) { if(v!=null) setState(()=>kind=v); }),
      Row(children:[Expanded(child:OutlinedButton(onPressed:widget.clocking?null:()=>pick(true),child:Text('Début ${clock(start)}'))),
        const SizedBox(width:8), Expanded(child:OutlinedButton(onPressed:widget.clocking?null:()=>pick(false),child:Text('Fin ${clock(end)}')))]),
      TextField(controller:pause,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Pause non rémunérée (min)')),
      TextField(controller:rate,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Taux brut horaire (€)')),
      if(end<start) const Text('Fin du poste le lendemain.'),
      if(error!=null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      const SizedBox(height:16), FilledButton(onPressed:save,child:const Text('Enregistrer')),
    ]),
  ));
}

class RotationEditor extends StatefulWidget {
  final DateTime day;
  final List<Shift> existing;
  const RotationEditor({super.key,required this.day,required this.existing});
  @override
  State<RotationEditor> createState()=>_RotationEditorState();
}

class _RotationEditorState extends State<RotationEditor> {
  int choice=0, days=30;
  final rate=TextEditingController(text:'12,50');
  final pause=TextEditingController(text:'30');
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
