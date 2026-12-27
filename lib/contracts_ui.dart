import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'contract.dart';
import 'shift.dart';
import 'i18n.dart';
import 'preferences.dart';
import 'french_rules.dart';

class ContractEditor extends StatefulWidget {
  final WorkContract? current;
  const ContractEditor({super.key,this.current});
  @override
  State<ContractEditor> createState()=>_ContractEditorState();
}
class _ContractEditorState extends State<ContractEditor>{
  late DateTime start;
  DateTime? end;
  late WorkPattern pattern;
  late Map<ShiftKind,Slot> slots;
  late List<int> days;
  late List<RateChange> raises;
  late TextEditingController name,employer,rate,meal,cold,night,percent,cycle,payDay,ocr,ifm,iccp,sunday,holiday,otFrom,otSecond,otPercent,otSecondPercent,commute;
  bool frenchHolidays=false;
  late int nightStart,nightEnd,payTime,payOffset;
  bool reading=false;
  int sectionIndex=0;
  String? error;
  String amount(int n)=>(n/100).toStringAsFixed(2);
  TextEditingController ctl(String v)=>TextEditingController(text:v);
  @override
  void initState(){
    super.initState();
    final c=widget.current;
    start=c?.start??DateUtils.dateOnly(DateTime.now());end=c?.end;pattern=c?.pattern??WorkPattern.weekday;
    slots={...defaultSlots,...?c?.slots};days=[...(c?.weekdays??[1,2,3,4,5])];
    raises=c==null?[]:c.rates.where((r)=>dateKey(r.from)!=dateKey(c.start)).toList();
    name=ctl(c?.name??'');employer=ctl(c?.employer??'');rate=ctl(amount(c?.rateOn(start)??1250));
    meal=ctl(amount(c?.meal??0));cold=ctl(amount(c?.coldPerHour??0));night=ctl(amount(c?.nightPerHour??0));
    percent=ctl('${c?.nightPercent??0}');payDay=ctl('${c?.payDay??12}');ocr=ctl('');
    ifm=ctl('${c?.ifmPercent??0}');iccp=ctl('${c?.iccpPercent??0}');
    sunday=ctl('${c?.sundayPercent??0}');holiday=ctl('${c?.holidayPercent??0}');otFrom=ctl('${c?.overtimeFrom??35}');otSecond=ctl('${c?.overtimeSecond??43}');otPercent=ctl('${c?.overtimePercent??0}');otSecondPercent=ctl('${c?.overtimeSecondPercent??0}');commute=ctl(((c?.commuteMeters??0)/1000).toString());frenchHolidays=c?.frenchHolidays??false;
    cycle=ctl((c?.custom??[ShiftKind.morning,ShiftKind.morning,null]).map((k)=>switch(k){ShiftKind.morning=>'M',ShiftKind.evening=>'S',ShiftKind.night=>'N',ShiftKind.other=>'J',null=>'R'}).join(','));
    nightStart=c?.nightStart??1260;nightEnd=c?.nightEnd??360;payTime=c?.payTime??540;payOffset=c?.payOffset??1;
  }
  bool initializedRegion=false;
  @override void didChangeDependencies(){
    super.didChangeDependencies();
    if(!initializedRegion){initializedRegion=true;if(widget.current==null&&frenchPayroll(context)&&smicReference(start)!=null)rate.text=amount(smicReference(start)!);}
  }
  @override
  void dispose(){for(final c in [name,employer,rate,meal,cold,night,percent,cycle,payDay,ocr,ifm,iccp,sunday,holiday,otFrom,otSecond,otPercent,otSecondPercent,commute]){c.dispose();}super.dispose();}
  int cents(TextEditingController c){final n=double.tryParse(c.text.trim().replaceAll(',','.'));return n==null||!n.isFinite||n<0||n>10000?-1:(n*100).round();}
  Future<DateTime?> date(DateTime day)=>showDatePicker(context:context,initialDate:day,firstDate:DateTime(2000),lastDate:DateTime(2100,12,31));
  Future<int?> time(int value) async {final t=await showTimePicker(context:context,initialTime:TimeOfDay(hour:value~/60,minute:value%60));return t==null?null:t.hour*60+t.minute;}
  void prefill(){final r=parseHourlyRate(ocr.text);final a=parseContractDate(ocr.text,ending:false);final b=parseContractDate(ocr.text,ending:true);setState((){if(r!=null)rate.text=amount(r);if(a!=null)start=a;if(b!=null)end=b;error=tr(context,"Vérifiez les dates et le taux détectés, puis complétez les informations.");});}
  Future<void> read() async {
    setState(()=>reading=true);
    try{
      final result=await const MethodChannel('shiftora/contract').invokeMethod<String>('readContract');
      if(!mounted||result==null)return;
      ocr.text=result;prefill();
    }catch(_){if(mounted)setState(()=>error=tr(context,"Lecture indisponible ou document illisible. Vous pouvez coller le texte ou saisir le contrat."));}
    finally{if(mounted)setState(()=>reading=false);}
  }
  Future<void> addRate() async {
    final d=await date(start);if(!mounted||d==null)return;
    final r=ctl(rate.text);
    final value=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(title:Text(tr(context,"Nouveau taux au {0}",[displayDate(context,d)])),content:TextField(controller:r,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:tr(context,"Taux brut €/h"))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr(context,"Annuler"))),FilledButton(onPressed:(){if(cents(r)>=0)Navigator.pop(ctx,cents(r));},child:Text(tr(context,"Valider")))]));
    r.dispose();
    if(value!=null&&mounted)setState((){raises.removeWhere((x)=>dateKey(x.from)==dateKey(d));raises.add(RateChange(d,value));raises.sort((a,b)=>a.from.compareTo(b.from));});
  }
  int commuteValue(){final v=double.tryParse(commute.text.replaceAll(",", "."));return v==null||!v.isFinite||v<0||v>2000?-1:(v*1000).round();}
  void save(){
    const keys={'M':ShiftKind.morning,'S':ShiftKind.evening,'N':ShiftKind.night,'J':ShiftKind.other,'R':null};
    final tokens=cycle.text.toUpperCase().split(',').map((x)=>x.trim()).toList();
    if(tokens.any((x)=>!keys.containsKey(x))){setState(()=>error=tr(context,"Cycle : utilisez M,S,N,J,R séparés par des virgules."));return;}
    final c=WorkContract(id:widget.current?.id??DateTime.now().microsecondsSinceEpoch.toString(),name:name.text.trim(),employer:employer.text.trim(),start:start,end:end,pattern:pattern,rates:[RateChange(start,cents(rate)),...raises],slots:slots,weekdays:days,custom:tokens.map((x)=>keys[x]).toList(),meal:cents(meal),coldPerHour:cents(cold),nightPerHour:cents(night),nightPercent:int.tryParse(percent.text)??-1,nightStart:nightStart,nightEnd:nightEnd,payDay:int.tryParse(payDay.text)??0,payTime:payTime,payOffset:payOffset,ifmPercent:int.tryParse(ifm.text)??-1,iccpPercent:int.tryParse(iccp.text)??-1,sundayPercent:int.tryParse(sunday.text)??-1,holidayPercent:int.tryParse(holiday.text)??-1,overtimeFrom:int.tryParse(otFrom.text)??-1,overtimeSecond:int.tryParse(otSecond.text)??-1,overtimePercent:int.tryParse(otPercent.text)??-1,overtimeSecondPercent:int.tryParse(otSecondPercent.text)??-1,commuteMeters:commuteValue(),frenchHolidays:frenchHolidays);
    if(!c.valid){setState(()=>error=tr(context,"Vérifiez les dates, les taux (dates distinctes dans le contrat), horaires, pauses, cycle et date de paie."));return;}
    Navigator.pop(context,c);
  }
  Widget field(TextEditingController c,String label,{bool number=false})=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:c,keyboardType:number?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,decoration:InputDecoration(labelText:label)));
  Widget section(String s)=>Padding(padding:const EdgeInsets.only(top:18,bottom:8),child:Text(s,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.bold)));
  Widget slot(ShiftKind k){
    final s=slots[k]!;
    final label=switch(k){ShiftKind.morning=>tr(context,"Matin"),ShiftKind.evening=>tr(context,"Après-midi"),ShiftKind.night=>tr(context,"Nuit"),ShiftKind.other=>tr(context,"Journée")};
    return Card(child:ListTile(title:Text(label),subtitle:Text(tr(context,"{0} – {1} · pause {2} min",[clock(s.start),clock(s.end),s.pause])),trailing:const Icon(Icons.edit),onTap:()async{
      final a=await time(s.start);if(a==null||!mounted)return;final b=await time(s.end);if(b==null||!mounted)return;
      final p=await showDialog<int>(context:context,builder:(ctx)=>SimpleDialog(title:Text(tr(context,"Pause non rémunérée")),children:[for(final n in [0,15,20,30,45,60,90,120])SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,n),child:Text('$n min'))]));
      if(p!=null&&mounted)setState(()=>slots[k]=Slot(a,b,p));
    }));
  }
  @override
  Widget build(BuildContext context)=>SafeArea(child:SingleChildScrollView(padding:EdgeInsets.fromLTRB(20,16,20,24+MediaQuery.viewInsetsOf(context).bottom),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
    Text(widget.current==null?tr(context,"Nouveau contrat"):tr(context,"Modifier le contrat"),style:Theme.of(context).textTheme.headlineSmall),
    const SizedBox(height:8),
    Wrap(spacing:6,runSpacing:2,children:[
      for(var i=0;i<4;i++)ChoiceChip(label:Text([tr(context,"Contrat"),tr(context,"Horaires"),tr(context,"Salaire"),tr(context,"Paie")][i]),selected:sectionIndex==i,onSelected:reading?null:(_)=>setState(()=>sectionIndex=i)),
    ]),
    const SizedBox(height:8),
    if(sectionIndex==0)...[
    ExpansionTile(title:Text(tr(context,"Importer un PDF ou une photo")),leading:const Icon(Icons.document_scanner_outlined),children:[
      OutlinedButton.icon(onPressed:reading?null:read,icon:const Icon(Icons.upload_file),label:Text(reading?tr(context,"Lecture en cours…"):tr(context,"Choisir PDF / image"))),
      TextField(controller:ocr,maxLines:4,decoration:InputDecoration(labelText:tr(context,"Texte détecté ou collé"))),
      TextButton(onPressed:prefill,child:Text(tr(context,"Détecter le taux horaire"))),
      Text(tr(context,"Le texte reste sur le téléphone. Vérifiez et complétez les champs ci-dessous.")),
    ]),
    section(tr(context,"Contrat")),field(name,tr(context,"Nom du contrat / mission")),field(employer,tr(context,"Employeur / agence")),
    OutlinedButton(onPressed:()async{final d=await date(start);if(d!=null&&mounted)setState(()=>start=d);},child:Text(tr(context,"Début : {0}",[displayDate(context,start)]))),
    Row(children:[Expanded(child:OutlinedButton(onPressed:()async{final d=await date(end??start);if(d!=null&&mounted)setState(()=>end=d);},child:Text(end==null?tr(context,"Fin : non renseignée"):tr(context,"Fin : {0}",[displayDate(context,end!)])))),if(end!=null)IconButton(onPressed:()=>setState(()=>end=null),icon:const Icon(Icons.clear))]),
    ],
    if(sectionIndex==1)...[
    section(tr(context,"Horaires")),DropdownButtonFormField<WorkPattern>(value:pattern,isExpanded:true,items:[for(final p in WorkPattern.values)DropdownMenuItem(value:p,child:Text(tr(context,patternLabel(p))))],onChanged:(v){if(v!=null)setState(()=>pattern=v);}),
    if(pattern==WorkPattern.weekday)Wrap(spacing:4,children:[for(var i=1;i<=7;i++)FilterChip(label:Text([tr(context,"Lun"),tr(context,"Mar"),tr(context,"Mer"),tr(context,"Jeu"),tr(context,"Ven"),tr(context,"Sam"),tr(context,"Dim")][i-1]),selected:days.contains(i),onSelected:(v)=>setState(()=>v?days.add(i):days.remove(i)))]),
    if(pattern==WorkPattern.custom)...[field(cycle,tr(context,"Cycle (M,S,N,J,R)")),Text(tr(context,"M matin · S après-midi · N nuit · J journée · R repos"))],
    for(final k in ShiftKind.values)slot(k),
    ],
    if(sectionIndex==2)...[
    section(tr(context,"Rémunération brute")),field(rate,tr(context,"Taux initial €/h"),number:true),
    if(frenchPayroll(context)&&smicReference(start)!=null)TextButton(onPressed:()=>setState(()=>rate.text=amount(smicReference(start)!)),child:Text('SMIC : ${money(context,smicReference(start)!)} / h')),
    if(frenchPayroll(context))...[
      OutlinedButton(onPressed:()=>setState((){ifm.text='10';iccp.text='10';}),child:const Text('Intérim : proposer IFM / ICCP 10 %')),
      field(ifm,'IFM (%)',number:true),field(iccp,'ICCP (%)',number:true),
      const Text('À vérifier selon le contrat et les exceptions. Estimation de fin de mission, hors rémunération mensuelle.'),
    ],
    for(final r in raises)ListTile(title:Text('${money(context,r.cents)}/h'),subtitle:Text(tr(context,"À partir du {0}",[displayDate(context,r.from)])),trailing:IconButton(onPressed:()=>setState(()=>raises.remove(r)),icon:const Icon(Icons.delete_outline))),
    OutlinedButton.icon(onPressed:addRate,icon:const Icon(Icons.add),label:Text(tr(context,"Augmentation / nouveau taux daté"))),
    field(meal,tr(context,"Panier repas par poste (€)"),number:true),field(cold,tr(context,"Prime froid par heure (€)"),number:true),field(night,tr(context,"Prime nuit par heure (€)"),number:true),field(percent,tr(context,"Majoration nuit (%)"),number:true),
    section(tr(context,"Majorations configurables")),
    field(sunday,tr(context,"Majoration dimanche (%)"),number:true),
    SwitchListTile(value:frenchHolidays,onChanged:(v)=>setState(()=>frenchHolidays=v),title:Text(tr(context,"Jours fériés nationaux France"))),
    if(frenchHolidays)field(holiday,tr(context,"Majoration jour férié (%)"),number:true),
    field(otFrom,tr(context,"Premier seuil hebdomadaire (h)"),number:true),field(otPercent,tr(context,"Première majoration (%)"),number:true),
    field(otSecond,tr(context,"Second seuil hebdomadaire (h)"),number:true),field(otSecondPercent,tr(context,"Seconde majoration (%)"),number:true),
    Text(tr(context,"Estimations par contrat et semaine, majorations cumulées. Vérifier la convention.")),
    Row(children:[Expanded(child:OutlinedButton(onPressed:()async{final t=await time(nightStart);if(t!=null&&mounted)setState(()=>nightStart=t);},child:Text(tr(context,"Nuit {0}",[clock(nightStart)])))),Expanded(child:OutlinedButton(onPressed:()async{final t=await time(nightEnd);if(t!=null&&mounted)setState(()=>nightEnd=t);},child:Text(tr(context,"à {0}",[clock(nightEnd)]))))]),
    ],
    if(sectionIndex==3)...[
    section(tr(context,"Trajet domicile-travail")),field(commute,tr(context,"Distance aller (km)"),number:true),
    Text(tr(context,"Un aller-retour proposé par jour travaillé, à vérifier.")),

    section(tr(context,"Versement attendu")),field(payDay,tr(context,"Jour du mois (1–31)"),number:true),
    DropdownButtonFormField<int>(value:payOffset,items:[DropdownMenuItem(value:0,child:Text(tr(context,"Mois travaillé"))),DropdownMenuItem(value:1,child:Text(tr(context,"Mois suivant")))],onChanged:(v){if(v!=null)setState(()=>payOffset=v);}),
    OutlinedButton(onPressed:()async{final t=await time(payTime);if(t!=null&&mounted)setState(()=>payTime=t);},child:Text(tr(context,"Heure indicative : {0}",[clock(payTime)]))),
    ],
    if(error!=null)Padding(padding:const EdgeInsets.all(8),child:Text(error!)),
    const SizedBox(height:12),
    if(sectionIndex<3)FilledButton.tonal(onPressed:reading?null:()=>setState(()=>sectionIndex++),child:Text(tr(context,"Continuer"))),
    FilledButton(onPressed:reading?null:save,child:Text(tr(context,"Enregistrer le contrat"))),
  ])));
}

class PayCountdown extends StatefulWidget {
  final DateTime target;
  final bool compact;
  const PayCountdown({super.key,required this.target,this.compact=false});
  @override
  State<PayCountdown> createState()=>_PayCountdownState();
}
class _PayCountdownState extends State<PayCountdown>{
  @override
  Widget build(BuildContext context)=>StreamBuilder<int>(stream:Stream.periodic(const Duration(seconds:1),(i)=>i),builder:(context,snapshot){
    final d=widget.target.difference(DateTime.now());
    if(d.isNegative)return Text(tr(context,"Date indicative atteinte"));
    String pad(int n)=>n.toString().padLeft(2,'0');
    return Text(tr(context,'{0} j  {1}:{2}:{3}',[d.inDays,pad(d.inHours%24),pad(d.inMinutes%60),pad(d.inSeconds%60)]),style:(widget.compact?Theme.of(context).textTheme.titleMedium:Theme.of(context).textTheme.headlineSmall)?.copyWith(fontWeight:FontWeight.bold));
  });
}

class PayslipCheck extends StatefulWidget {
  final Pay estimated;
  const PayslipCheck({super.key,required this.estimated});
  @override State<PayslipCheck> createState()=>_PayslipCheckState();
}
class _PayslipCheckState extends State<PayslipCheck>{
  final gross=TextEditingController(),hoursValue=TextEditingController();
  @override void dispose(){gross.dispose();hoursValue.dispose();super.dispose();}
  double? parse(String s){final n=double.tryParse(s.replaceAll(',','.'));return n!=null&&n.isFinite&&n>=0&&n<=1000000?n:null;}
  @override Widget build(BuildContext context){
    final actual=parse(gross.text),h=parse(hoursValue.text);
    return AlertDialog(title:Text(tr(context,"Comparer mon bulletin")),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(tr(context,"Brut estimé : {0}",[money(context,widget.estimated.gross)])),
      TextField(controller:gross,onChanged:(_)=>setState((){}),keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:tr(context,"Brut sur le bulletin"))),
      TextField(controller:hoursValue,onChanged:(_)=>setState((){}),keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:tr(context,"Heures décimales du bulletin"))),
      if(actual!=null)Text(tr(context,"Écart brut : {0}",[money(context,(actual*100).round()-widget.estimated.gross)])),
      if(h!=null)Text(tr(context,"Écart heures : {0}",[(h-widget.estimated.minutes/60).toStringAsFixed(2)])),
      Text(tr(context,"Comparaison indicative, saisir la même période et le même contrat. Les indemnités de fin de mission et retenues peuvent expliquer un écart. Saisie non conservée.")),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:Text(tr(context,"Fermer")))]); 
  }
}
