// GPL-3.0. One-off expenses using the same Cashew components as services.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/pageFramework.dart';
import 'cashew/textInput.dart';
import 'cashew/textWidgets.dart';
import 'cashew/categoryIcon.dart';
import 'cashew/saveBottomButton.dart';
import 'serviceAppearance.dart';
import 'serviceEditor.dart' show iconLabels,ask;
import 'domain.dart';
import 'periodPicker.dart';
import 'ui.dart';

const expenseMethods={'fixed':'Фиксированный вычет','target':'Фиксированный итог','percent':'Процент','parts':'Равными частями','full':'Полный зачёт','direct':'Прямой возврат','custom':'По месяцам'};
String expenseSubtitle(Ledger l,Expense e){
 if(e.status=='none')return 'За свой счёт';
 if(e.status=='pending')return 'На согласовании';
 if(l.remaining(e)==0)return 'Возмещено';
 if(e.paused)return 'Приостановлено';
 return 'Остаток '+money(l.remaining(e));
}
class ExpenseList extends StatefulWidget{
 const ExpenseList({super.key,required this.ledger,required this.onChange});
 final Ledger ledger;
 final VoidCallback onChange;
 @override State<ExpenseList> createState()=>ExpenseListState();
}
class ExpenseListState extends State<ExpenseList>{
 String search='';
 Future<void> edit()async{
  final e=await Navigator.of(context).push<Expense>(MaterialPageRoute(builder:(_)=>ExpenseEditor(ledger:widget.ledger)));
  if(e!=null&&mounted){widget.ledger.putExpense(e,recalculatePeriod:duePeriod());widget.onChange();setState((){});}
 }
 @override Widget build(BuildContext context){
  final l=widget.ledger,items=l.expenses.where((e)=>e.name.toLowerCase().contains(search.toLowerCase())).toList()..sort((a,b)=>b.date.compareTo(a.date));
  final remaining=l.expenses.fold<int>(0,(a,e)=>a+l.remaining(e));
  return Column(children:[
   TextInput(labelText:'Поиск расходов',icon:Symbols.search_rounded,onChanged:(v)=>setState(()=>search=v)),
   if(remaining>0)Padding(padding:const EdgeInsets.fromLTRB(18,8,18,8),child:Row(children:[const Expanded(child:Caption('Остаток компенсаций')),TextFont(text:money(remaining),fontSize:20,fontWeight:FontWeight.bold)])),
   if(items.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:40,horizontal:24),child:Column(children:[Icon(Symbols.receipt_long_rounded,size:38),SizedBox(height:12),TextFont(text:'Нет расходов',fontSize:17)])),
   for(final e in items)LedgerRow(leading:ServiceGlyph(icon:e.icon,color:e.color),title:e.name,subtitle:dateLabel(DateTime.parse(e.date)),value:money(e.amount),trailingSubtitle:expenseSubtitle(l,e),onTap:()async{
    await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>ExpenseDetail(ledger:l,id:e.id,onChange:widget.onChange)));
    if(mounted)setState((){});
   }),
  ]);
 }
}
class ExpenseEditor extends StatefulWidget{
 const ExpenseEditor({super.key,required this.ledger,this.original});
 final Ledger ledger;
 final Expense? original;
 @override State<ExpenseEditor> createState()=>_ExpenseEditorState();
}
class _ExpenseEditorState extends State<ExpenseEditor>{
 Expense? get old=>widget.original;
 late String name=old?.name??'',amount=old==null?'':decimal(old!.amount,2),icon=old?.icon??'repair',status=old?.status??'none',method=old?.method??'fixed',start=old?.start??duePeriod(),note=old?.note??'';
 late int color=old?.color??0xffb78952;
 late DateTime date=old==null?DateTime.now():DateTime.parse(old!.date);
 late bool partial=old!=null&&old!.approved!=old!.amount;
 late String approved=old==null?'':decimal(old!.approved,2);
 late final values=<String,String>{'fixed':'','target':'','percent':'','parts':'',if(old!=null)old!.method:old!.method=='parts'?old!.parameter.toString():decimal(old!.parameter,2)};
 late final schedule=Map<String,int>.of(old?.schedule??{});
 String? error;
 bool allowPop=false,closing=false;
 bool get dirty=>name!=(old?.name??'')||amount!=(old==null?'':decimal(old!.amount,2))||icon!=(old?.icon??'repair')||color!=(old?.color??0xffb78952)||status!=(old?.status??'none')||note!=(old?.note??'')||old!=null&&(date.toIso8601String()!=old!.date||method!=old!.method||start!=old!.start||approval!=old!.approved||parameter!=old!.parameter||schedule.toString()!=old!.schedule.toString());
 void finish(Expense? result){if(!mounted)return;setState(()=>allowPop=true);WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)Navigator.pop(context,result);});}
 Future<void> back()async{if(closing)return;if(!dirty){finish(null);return;}closing=true;final ok=await ask(context,'Отменить изменения?','Несохранённые изменения будут потеряны.','Отменить');closing=false;if(ok==true&&mounted)finish(null);}
 int get minimum=>old==null?0:widget.ledger.credited(old!.id)+old!.returned;
 int? get costValue=>scaled(amount,2);
 int? get approval=>status!='approved'?0:partial?scaled(approved,2):costValue;
 int? get parameter=>['full','direct','custom'].contains(method)?0:method=='parts'?int.tryParse(values[method]??''):scaled(values[method]??'',2);
 Future<void> chooseIcon()async{
  final v=await cashewSheet<String>(context,'Иконка',(_)=>ServiceIconPicker(initial:icon,labels:iconLabels));
  if(v!=null&&mounted)setState(()=>icon=v);
 }
 Future<void> chooseStart()async{final v=await pickPeriod(context,start);if(v!=null&&mounted)setState(()=>start=v);}
 Future<void> chooseDate()async{final v=await showDatePicker(context:context,initialDate:date,firstDate:DateTime(1900),lastDate:DateTime(9998));if(v!=null&&mounted)setState(()=>date=v);}
 Future<void> addSchedule()async{
  final p=await pickPeriod(context,start);if(p==null||!mounted)return;
  String value=schedule[p]==null?'':decimal(schedule[p]!,2);
  final v=await cashewSheet<int>(context,monthName(p),(s)=>Column(children:[
   NumericField(label:'Вычет',value:value,onChanged:(v)=>value=v),
   Primary('Сохранить',(){final n=scaled(value,2);if(n!=null)Navigator.pop(s,n);}),
  ]));
  if(v!=null&&mounted)setState(()=>schedule[p]=v);
 }
 void save(){
  final a=costValue,b=approval,p=parameter;
  if(name.trim().isEmpty||a==null||a<=0||b==null||b>a||b<minimum||
    (status=='approved'&&(b<=0||p==null||p<0||(method=='percent'&&(p<=0||p>10000))||(method=='parts'&&(p<=0||p>120))||(method=='fixed'&&p==0)||(method=='custom'&&schedule.values.every((v)=>v==0))))){
   setState(()=>error='Проверьте сумму и условия');return;
  }
  finish(Expense(id:old?.id??'expense-'+DateTime.now().microsecondsSinceEpoch.toString(),name:name.trim(),date:date.toIso8601String(),amount:a,icon:icon,color:color,status:status,approved:b,method:method,start:start,parameter:p??0,paused:old?.paused??false,note:note.trim(),returns:List.of(old?.returns??[]),schedule:Map.of(schedule)));
 }
 @override Widget build(BuildContext context){
  return PopScope<Expense>(canPop:allowPop||!dirty,onPopInvokedWithResult:(didPop,_) {if(!didPop)back();},child:Scaffold(body:CashewPage(largeHeader:false,title:old==null?'Новый расход':'Расход',backButton:true,onBack:back,allowDismiss:true,onDismiss:back,footer:SaveBottomButton(label:'Сохранить',onTap:save),children:[
   Row(children:[
    Padding(padding:const EdgeInsetsDirectional.only(start:13,end:18),child:SizedBox(height:96,child:Center(child:Tooltip(message:'Выбрать иконку',child:CategoryIcon(icon:serviceIcon(icon),color:Color(color),size:50,sizePadding:30,onTap:chooseIcon))))),
    Expanded(child:Padding(padding:const EdgeInsetsDirectional.only(end:20),child:TextInput(labelText:'Название',initialValue:name,padding:EdgeInsetsDirectional.zero,bubbly:false,fontSize:21,fontWeight:FontWeight.w600,onChanged:(v)=>setState(()=>name=v)))),
   ]),
   ServiceColorStrip(color:color,themeColor:widget.ledger.accent,icon:icon,onChanged:(v)=>setState(()=>color=v)),
   const SizedBox(height:16),
   Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:NumericField(label:'Сумма, ₽',value:amount,onChanged:(v)=>setState(()=>amount=v))),
   const SizedBox(height:8),
   SettingsRow(title:'Дата',icon:Symbols.calendar_month_rounded,value:dateLabel(date),onTap:chooseDate),
   Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    DropdownButtonFormField<String>(value:status,decoration:const InputDecoration(labelText:'Компенсация'),items:const [
     DropdownMenuItem(value:'none',child:Text('Нет')),DropdownMenuItem(value:'pending',child:Text('На согласовании')),DropdownMenuItem(value:'approved',child:Text('Согласована'))],
     onChanged:minimum>0?null:(v)=>setState(()=>status=v!)),
    if(status=='approved')...[
     SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Частичная'),value:partial,onChanged:(v)=>setState(()=>partial=v)),
     if(partial)NumericField(label:'Сумма компенсации',value:approved,onChanged:(v)=>setState(()=>approved=v)),
     const SizedBox(height:12),
     DropdownButtonFormField<String>(value:method,isExpanded:true,decoration:const InputDecoration(labelText:'Способ'),items:[for(final e in expenseMethods.entries)DropdownMenuItem(value:e.key,child:Text(e.value))],onChanged:(v)=>setState(()=>method=v!)),
     if(method!='direct')...[

      const SizedBox(height:16),
      if(['fixed','target','percent','parts'].contains(method))NumericField(key:ValueKey(method),label:method=='fixed'?'Вычет в месяц, ₽':method=='target'?'Итого в месяц, ₽':method=='percent'?'Процент':'Месяцев',value:values[method]??'',onChanged:(v)=>setState(()=>values[method]=v)),
      if(method=='custom')...[
       for(final entry in schedule.entries)SettingsRow(title:monthName(entry.key),icon:Symbols.calendar_month_rounded,value:money(entry.value),onTap:()=>setState(()=>schedule.remove(entry.key))),
       TextButton(onPressed:addSchedule,child:const Text('Добавить месяц')),
      ],
      SettingsRow(title:'Начало',icon:Symbols.calendar_month_rounded,value:monthName(start),onTap:chooseStart),
     ],
    ],
   ])),
   const SizedBox(height:4),
   TextInput(labelText:'Заметка',initialValue:note,onChanged:(v)=>setState(()=>note=v)),
   if(error!=null)Padding(padding:const EdgeInsets.all(18),child:Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
  ])));
 }
}
class ExpenseDetail extends StatefulWidget{
 const ExpenseDetail({super.key,required this.ledger,required this.id,required this.onChange});
 final Ledger ledger;final String id;final VoidCallback onChange;
 @override State<ExpenseDetail> createState()=>_ExpenseDetailState();
}
class _ExpenseDetailState extends State<ExpenseDetail>{
 Ledger get l=>widget.ledger;
 Expense get e=>l.expenses.firstWhere((x)=>x.id==widget.id);
 void changed(){l.refreshCredits();widget.onChange();setState((){});}
 Future<void> edit()async{
  final result=await Navigator.of(context).push<Expense>(MaterialPageRoute(builder:(_)=>ExpenseEditor(ledger:l,original:e)));
  if(result!=null&&mounted){l.putExpense(result,recalculatePeriod:duePeriod());changed();}
 }
 Future<void> returnMoney()async{
  String value='';
  final result=await cashewSheet<int>(context,'Возврат',(s)=>StatefulBuilder(builder:(s,local)=>Column(children:[
   NumericField(label:'Сумма',value:value,onChanged:(v)=>local(()=>value=v)),
   Primary('Сохранить',()=>Navigator.pop(s,scaled(value,2)),disabled:(scaled(value,2)??0)<=0||(scaled(value,2)??0)>l.remaining(e)),
  ])));
  if(result!=null&&mounted&&result<=l.remaining(e)){e.returns.add(ExpenseReturn(DateTime.now().toIso8601String(),result));changed();}
 }
 @override Widget build(BuildContext context){
  final credits=l.periods.values.toList()..sort((a,b)=>b.period.compareTo(a.period));
  final remaining=l.remaining(e);
  final forecast=l.forecastCredits(e.start.compareTo(duePeriod())>0?e.start:duePeriod()).entries.where((entry)=>entry.value.any((x)=>x.expenseId==e.id)).toList();
  return Scaffold(body:CashewPage(largeHeader:false,title:e.name,backButton:true,actions:[IconButton(tooltip:'Изменить',onPressed:edit,icon:const Icon(Symbols.edit_rounded)),if(l.credited(e.id)==0&&e.returns.isEmpty)IconButton(tooltip:'Удалить',icon:const Icon(Symbols.delete_rounded),onPressed:()async{if(await ask(context,'Удалить расход?','Расход и незачтённая компенсация будут удалены.','Удалить')==true&&mounted){l.expenses.removeWhere((x)=>x.id==widget.id);l.refreshCredits();widget.onChange();Navigator.pop(context);}})],children:[
   LedgerSummary(amount:money(e.amount),subtitle:dateLabel(DateTime.parse(e.date)),trailing:ServiceGlyph(icon:e.icon,color:e.color,size:38)),
   if(e.status=='approved')...[
    const SectionTitle('Компенсация'),
    LedgerSurface(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Caption('Остаток'),const SizedBox(height:6),
     TextFont(text:money(remaining),fontSize:27,fontWeight:FontWeight.bold),
     const SizedBox(height:12),ClipRRect(borderRadius:BorderRadius.circular(6),child:LinearProgressIndicator(minHeight:7,value:e.approved==0?0:((e.approved-remaining)/e.approved).clamp(0.0,1.0).toDouble())),
     const SizedBox(height:8),Caption(money(e.approved-remaining)+' / '+money(e.approved)),
    ])),
    SettingsRow(title:expenseMethods[e.method]!,icon:Symbols.receipt_long_rounded,value:e.method=='fixed'||e.method=='target'?money(e.parameter):e.method=='percent'?decimal(e.parameter,2)+'%':e.method=='parts'?e.parameter.toString():null,onTap:edit),
    if(e.method!='direct'&&remaining>0)SettingsRow(title:e.paused?'Возобновить':'Приостановить',icon:e.paused?Symbols.play_arrow_rounded:Symbols.pause_rounded,onTap:(){e.paused=!e.paused;changed();}),
    if(remaining>0)SettingsRow(title:'Добавить возврат',icon:Symbols.add_rounded,onTap:returnMoney),
    if(e.returns.isNotEmpty||credits.any((c)=>c.credits.any((x)=>x.expenseId==e.id)))const SectionTitle('История'),
    for(final c in credits)for(final cr in c.credits.where((x)=>x.expenseId==e.id))SettingsRow(title:monthName(c.period),icon:Symbols.receipt_long_rounded,value:money(cr.amount)),
    for(final r in e.returns)SettingsRow(title:dateLabel(DateTime.parse(r.date)),icon:Symbols.undo_rounded,value:money(r.amount)),
    if(e.method!='direct'&&remaining>0&&forecast.isNotEmpty)SettingsRow(title:'График',icon:Symbols.calendar_month_rounded,onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>Scaffold(body:CashewPage(largeHeader:false,title:'График',backButton:true,children:[
     for(final entry in forecast)LedgerRow(leading:const Icon(Symbols.calendar_month_rounded),title:monthName(entry.key),value:money(entry.value.where((x)=>x.expenseId==e.id).fold<int>(0,(a,b)=>a+b.amount))),
    ]))))),
   ]else Center(child:Caption(expenseSubtitle(l,e))),
   if(e.note.isNotEmpty)Padding(padding:const EdgeInsets.all(18),child:Caption(e.note)),
  ]));
 }
}
