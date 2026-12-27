import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'expenses.dart';
import 'shift.dart';

/// French fiscal module remains in French because it targets French declarations.
class ExpensesScreen extends StatefulWidget {
  final List<Shift> shifts;
  final ExpenseLedger initial;
  final Future<bool> Function(ExpenseLedger) onSave;
  const ExpensesScreen({super.key,required this.shifts,required this.initial,required this.onSave});
  @override
  State<ExpensesScreen> createState()=>_ExpensesScreenState();
}
class _ExpensesScreenState extends State<ExpensesScreen>{
  late ExpenseLedger ledger=widget.initial;
  int year=DateTime.now().year;
  int month=DateTime.now().month;
  bool busy=false;
  String euros(int cents)=>'${(cents/100).toStringAsFixed(2).replaceAll('.',',')} €';
  Future<void> save(ExpenseLedger next)async{
    if(busy)return;
    setState(()=>busy=true);
    final ok=await widget.onSave(next);
    if(!mounted)return;
    setState((){if(ok)ledger=next;busy=false;});
    if(!ok)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Enregistrement impossible.')));
  }
  Future<void> reference()async{
    final c=TextEditingController(text:ledger.reference(year)==null?'':(ledger.reference(year)!/100).toStringAsFixed(2));
    final value=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(title:Text('Valeur fiscale du repas – $year'),content:TextField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Valeur officielle (€)')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Annuler')),FilledButton(onPressed:(){final v=parseMoney(c.text);if(v!=null)Navigator.pop(ctx,v);},child:const Text('Valider'))]));
    c.dispose();if(value!=null&&mounted)await save(ledger.withReference(year,value));
  }
  Future<void> edit(String day)async{
    final result=await showModalBottomSheet<DailyExpense>(context:context,isScrollControlled:true,builder:(_)=>DailyExpenseEditor(day:day,current:ledger.days[day],reference:ledger.reference(year)));
    if(result!=null&&mounted)await save(ledger.withDay(result));
  }
  Future<void> applyMonth(List<String> days)async{
    final empty=days.where((d)=>!ledger.days.containsKey(d)).toList();
    if(empty.isEmpty)return;
    final template=await showModalBottomSheet<DailyExpense>(context:context,isScrollControlled:true,builder:(_)=>DailyExpenseEditor(day:empty.first,reference:ledger.reference(year)));
    if(template==null||!mounted)return;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text('Appliquer à ${empty.length} jours ?'),content:const Text('Uniquement les journées réellement travaillées non renseignées. Confirmez que les mêmes frais et conditions sont applicables à chacune.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirmer'))]));
    if(ok!=true||!mounted)return;
    var next=ledger;
    for(final d in empty){next=next.withDay(DailyExpense(day:d,mode:template.mode,price:template.price,employer:template.employer,cap:template.cap,manual:template.manual,travel:template.travel,other:template.other));}
    await save(next);
  }
  @override
  Widget build(BuildContext context){
    final worked=ledger.workedDays(widget.shifts,year);
    final totals=ledger.totals(widget.shifts,year);
    final visible=worked.where((d)=>DateTime.parse(d).month==month).toList();
    final ref=ledger.reference(year);
    return Scaffold(appBar:AppBar(title:const Text('Frais réels · France')),body:SafeArea(child:ListView(padding:const EdgeInsets.all(14),children:[
      Row(children:[IconButton(onPressed:busy||year<=2000?null:()=>setState(()=>year--),icon:const Icon(Icons.chevron_left)),Expanded(child:Text('$year',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineSmall)),IconButton(onPressed:busy||year>=2100?null:()=>setState(()=>year++),icon:const Icon(Icons.chevron_right))]),
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Estimation annuelle confirmée'),Text(euros(totals.total),style:Theme.of(context).textTheme.headlineMedium),
        Text('Repas : ${euros(totals.meals)} · Trajets : ${euros(totals.travel)} · Autres : ${euros(totals.other)}'),
        Text('${worked.length} jours réellement travaillés · ${totals.confirmed} validés · ${totals.unresolved} repas sans barème'),
        const Text('Montant indicatif à vérifier. Les postes prévus et les jours non confirmés ne sont pas inclus.'),
      ]))),
      const SizedBox(height:8),
      ListTile(title:const Text('Valeur fiscale du repas à domicile'),subtitle:Text(ref==null?'À renseigner pour cette année':euros(ref)),trailing:const Icon(Icons.edit),onTap:busy?null:reference),
      const Text('Source : impots.gouv.fr/particulier/frais-de-repas. Barème 2025 intégré (5,45 €). Les autres années doivent être vérifiées et renseignées manuellement.'),
      const SizedBox(height:8),
      DropdownButtonFormField<int>(value:month,items:[for(var m=1;m<=12;m++)DropdownMenuItem(value:m,child:Text('Mois ${m.toString().padLeft(2,'0')}'))],onChanged:(v)=>setState(()=>month=v??month),decoration:const InputDecoration(labelText:'Filtrer le mois')),
      OutlinedButton.icon(onPressed:busy||!visible.any((d)=>!ledger.days.containsKey(d))?null:()=>applyMonth(visible),icon:const Icon(Icons.playlist_add_check),label:const Text('Appliquer les mêmes frais aux jours non saisis')),
      if(visible.isEmpty)const Padding(padding:EdgeInsets.all(16),child:Text('Aucune journée réelle ce mois.')),
      for(final day in visible)ListTile(leading:Icon(ledger.days.containsKey(day)?Icons.check_circle_outline:Icons.receipt_long),title:Text(day),subtitle:Text(ledger.days.containsKey(day)?'Frais saisis':'À vérifier'),trailing:Text(ledger.days[day]?.meal(ref)==null?'—':euros((ledger.days[day]?.meal(ref)??0)+(ledger.days[day]?.travel??0)+(ledger.days[day]?.other??0))),onTap:busy?null:()=>edit(day)),
      OutlinedButton.icon(onPressed:worked.isEmpty?null:()async{
        final lines=['Date;Repas estimé (EUR);Trajet (EUR);Autres (EUR)',for(final d in worked)if(ledger.days[d]!=null)'$d;${ledger.days[d]!.meal(ref)==null?'À vérifier':(ledger.days[d]!.meal(ref)!/100).toStringAsFixed(2)};${(ledger.days[d]!.travel/100).toStringAsFixed(2)};${(ledger.days[d]!.other/100).toStringAsFixed(2)}'];
        await Clipboard.setData(ClipboardData(text:lines.join('\n')));
        if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Relevé des frais copié.')));
      },icon:const Icon(Icons.copy),label:const Text('Copier le relevé annuel CSV')),
      const Text('Vérifier les remboursements, la cantine et les justificatifs. Ce module ne calcule pas l’impôt ni le barème kilométrique officiel.'),
    ])));
  }
}
class DailyExpenseEditor extends StatefulWidget{
  final String day;
  final DailyExpense? current;
  final int? reference;
  const DailyExpenseEditor({super.key,required this.day,this.current,this.reference});
  @override
  State<DailyExpenseEditor> createState()=>_DailyExpenseEditorState();
}
class _DailyExpenseEditorState extends State<DailyExpenseEditor>{
  late MealMode mode=widget.current?.mode??MealMode.none;
  TextEditingController ctl(int? n)=>TextEditingController(text:((n??0)/100).toStringAsFixed(2));
  late final price=ctl(widget.current?.price),employer=ctl(widget.current?.employer),cap=ctl(widget.current?.cap),manual=ctl(widget.current?.manual),travel=ctl(widget.current?.travel),other=ctl(widget.current?.other);
  bool confirmed=false;
  String? error;
  List<TextEditingController> get fields=>[price,employer,cap,manual,travel,other];
  @override void dispose(){for(final c in fields)c.dispose();super.dispose();}
  DailyExpense? draft(){
    final v=fields.map((c)=>parseMoney(c.text)).toList();
    if(v.any((x)=>x==null))return null;
    return DailyExpense(day:widget.day,mode:mode,price:v[0]!,employer:v[1]!,cap:v[2]!,manual:v[3]!,travel:v[4]!,other:v[5]!);
  }
  Widget field(TextEditingController c,String label)=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:c,onChanged:(_)=>setState(()=>error=null),keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:label)));
  @override Widget build(BuildContext context){
    final m=draft()?.meal(widget.reference);
    return SafeArea(child:SingleChildScrollView(padding:EdgeInsets.fromLTRB(20,16,20,20+MediaQuery.viewInsetsOf(context).bottom),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      Text('Frais du ${widget.day}',style:Theme.of(context).textTheme.headlineSmall),
      DropdownButtonFormField<MealMode>(value:mode,isExpanded:true,items:[for(final v in MealMode.values)DropdownMenuItem(value:v,child:Text(switch(v){MealMode.none=>'Aucun repas déductible',MealMode.receipt=>'Repas justifié (prix réel)',MealMode.noCanteenNoReceipt=>'Sans cantine ni justificatif détaillé',MealMode.canteenCap=>'Restaurant, plafond cantine',MealMode.manual=>'Montant déductible saisi manuellement'},overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState(()=>mode=v??mode)),
      const SizedBox(height:10),
      if(mode==MealMode.receipt||mode==MealMode.canteenCap)field(price,'Prix du repas (€)'),
      if(mode==MealMode.canteenCap)field(cap,'Coût moyen cantine (€)'),
      if(mode!=MealMode.none&&mode!=MealMode.manual)field(employer,'Participation employeur à déduire (€)'),
      if(mode==MealMode.manual)field(manual,'Montant éligible net déjà calculé (€)'),
      field(travel,'Frais de trajet éligibles (€)'),
      field(other,'Autres frais éligibles (€)'),
      Text(m==null?'Repas : barème ou saisie à vérifier':'Repas estimé : ${(m/100).toStringAsFixed(2)} €'),
      CheckboxListTile(contentPadding:EdgeInsets.zero,value:confirmed,onChanged:(v)=>setState(()=>confirmed=v??false),title:const Text('Je confirme les dépenses et vérifie leur éligibilité et les remboursements.')),
      if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      FilledButton(onPressed:!confirmed?null:(){final d=draft();if(d==null||!d.valid){setState(()=>error='Vérifiez les montants.');return;}Navigator.pop(context,d);},child:const Text('Enregistrer les frais')),
    ])));
  }
}
