// GPL-3.0. Utility history adapted from Cashew TransactionsListPage,
// TransactionsSearchPage and AppliedFilterChips, pinned revision 9cfbe50.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard,ClipboardData,HapticFeedback;
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/pageFramework.dart';
import 'cashew/textInput.dart';
import 'cashew/textWidgets.dart';
import 'cashew/tappable.dart';
import 'domain.dart';
import 'statistics.dart' show exactMoney;
import 'ui.dart';

int monthIndex(String p)=>(int.parse(p.substring(0,4))-1900)*12+int.parse(p.substring(5))-1;
String monthAt(int i)=>(1900+i~/12).toString()+'-'+(i%12+1).toString().padLeft(2,'0');
const historyMonthCount=(9999-1900+1)*12-1;
class HistoryFilters {
 const HistoryFilters({this.status='all',this.service});
 final String status;
 final String? service;
 bool get active=>status!='all'||service!=null;
 bool matches(Calculation c)=>c.hasInput&&(status=='all'||(status=='complete')==c.complete)&&(service==null||c.lines.any((l)=>l.id==service));
}
Map<String,String> historicalServices(Ledger l)=>{for(final c in l.periods.values)for(final line in c.lines)line.id:line.name};
String statusName(String status)=>status=='complete'?'Завершённые':status=='draft'?'Черновики':'Все расчёты';
Future<HistoryFilters?> selectHistoryFilters(BuildContext context,Ledger ledger,HistoryFilters initial)async{
 String status=initial.status;String? service=initial.service;
 final names=historicalServices(ledger);
 return cashewSheet<HistoryFilters>(context,'Фильтры',(ctx)=>StatefulBuilder(builder:(ctx,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  const TextFont(text:'Состояние расчёта',fontSize:17,fontWeight:FontWeight.bold),
  const SizedBox(height:8),
  Wrap(spacing:8,children:[for(final v in ['all','complete','draft'])ChoiceChip(label:Text(statusName(v)),selected:status==v,onSelected:(_)=>local(()=>status=v))]),
  const SizedBox(height:16),const TextFont(text:'Услуга',fontSize:17,fontWeight:FontWeight.bold),const SizedBox(height:8),
  Wrap(spacing:8,runSpacing:4,children:[ChoiceChip(label:const Text('Все услуги'),selected:service==null,onSelected:(_)=>local(()=>service=null)),
   for(final e in names.entries)ChoiceChip(label:Text(e.value),selected:service==e.key,onSelected:(_)=>local(()=>service=e.key))]),
  const SizedBox(height:16),Primary('Применить',()=>Navigator.pop(ctx,HistoryFilters(status:status,service:service))),
  TextButton(onPressed:()=>Navigator.pop(ctx,const HistoryFilters()),child:const Text('Сбросить фильтры')),
 ])));
}
class FilterChips extends StatelessWidget{
 const FilterChips({super.key,required this.filters,required this.ledger,required this.onChanged});
 final HistoryFilters filters;final Ledger ledger;final ValueChanged<HistoryFilters> onChanged;
 @override Widget build(BuildContext context)=>!filters.active?const SizedBox.shrink():Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),child:Wrap(spacing:8,children:[
  if(filters.status!='all')InputChip(label:Text(statusName(filters.status)),onDeleted:()=>onChanged(HistoryFilters(service:filters.service))),
  if(filters.service!=null)InputChip(label:Text(historicalServices(ledger)[filters.service]??'Услуга'),onDeleted:()=>onChanged(HistoryFilters(status:filters.status))),
 ]));
}
String historyDescription(Charge l)=>l.kind=='meter'?(l.previous.isEmpty?'—':l.previous)+' → '+(l.current.isEmpty?'—':l.current)+' '+l.unit+
  (l.usage==null?'':' · '+quantity(l.usage)+' '+l.unit):l.kind=='fixed'?'Фиксированная сумма':l.kind=='manual'?'Из квитанции':quantity(l.usage)+' '+l.unit;
String historyMoney(int? value)=>value==null?'—':exactMoney(BigInt.from(value));
String historyReport(Calculation c)=>[
 'Квартплата за '+monthName(c.period),dateLabel(c.start)+' — '+dateLabel(c.end),
 for(final l in c.lines)l.name+': '+historyMoney(l.amount),
 for(final a in c.adjustments)a.name+': '+historyMoney(a.kopecks),
 if(c.note.isNotEmpty)c.note,
 (c.complete?'Итого: ':'Предварительный итог: ')+historyMoney(c.total),
].join('\n');

class HistoryPage extends StatefulWidget{
 const HistoryPage({super.key,required this.ledger,required this.selectedPeriod,required this.onOpen,required this.actions,this.onMessage,this.pageKey});
 final Ledger ledger;final String selectedPeriod;final ValueChanged<String> onOpen;final List<Widget> actions;final ValueChanged<String>? onMessage;final GlobalKey<CashewPageState>? pageKey;
 @override State<HistoryPage> createState()=>_HistoryPageState();
}
class _HistoryPageState extends State<HistoryPage>{
 HistoryFilters filters=const HistoryFilters();
 String? year;
 Future<void> chooseFilters()async{
  final result=await selectHistoryFilters(context,widget.ledger,filters);
  if(result!=null&&mounted)setState(()=>filters=result);
 }
 Future<void> chooseYear()async{
  final years=widget.ledger.periods.values.where((c)=>c.hasInput).map((c)=>c.period.substring(0,4)).toSet().toList()..sort((a,b)=>b.compareTo(a));
  await cashewSheet<void>(context,'Год расчёта',(ctx)=>Column(children:[
   SettingsRow(title:'Все годы',icon:Symbols.calendar_month_rounded,value:year==null?'Выбран':null,onTap:(){setState(()=>year=null);Navigator.pop(ctx);}),
   for(final y in years)SettingsRow(title:y,icon:Symbols.calendar_month_rounded,value:year==y?'Выбран':null,onTap:(){setState(()=>year=y);Navigator.pop(ctx);}),
  ]));
 }
 Future<void> contextActions(Calculation c)async{
  HapticFeedback.selectionClick();
  final result=await cashewSheet<String>(context,monthName(c.period),(ctx)=>Column(children:[
   SettingsRow(title:'Открыть расчёт',icon:Symbols.receipt_long_rounded,onTap:()=>Navigator.pop(ctx,'open')),
   SettingsRow(title:'Копировать расчёт',icon:Symbols.content_copy_rounded,onTap:()=>Navigator.pop(ctx,'copy')),
  ]));
  if(!mounted)return;
  if(result=='open')openDetails(c);
  if(result=='copy'){await Clipboard.setData(ClipboardData(text:historyReport(c)));if(mounted)widget.onMessage?.call('Расчёт скопирован');}
 }
 void openDetails(Calculation c){
  Navigator.of(context).push(MaterialPageRoute(builder:(_)=>HistoryDetail(
   calculation:c,onEdit:()=>widget.onOpen(c.period),onMessage:widget.onMessage,
  )));
 }
 @override Widget build(BuildContext context){
  final all=widget.ledger.periods.values.where((c)=>c.hasInput).toList();
  final records=all.where((c)=>filters.matches(c)&&(year==null||c.period.startsWith(year!+'-'))).toList()..sort((a,b)=>b.period.compareTo(a.period));
  final groups=<String,List<Calculation>>{};
  for(final c in records){groups.putIfAbsent(c.period.substring(0,4),()=>[]).add(c);}
  return CashewPage(key:widget.pageKey,title:'История',actions:[
   IconButton(tooltip:'Выбрать год',isSelected:year!=null,onPressed:chooseYear,icon:const Icon(Symbols.calendar_month_rounded)),
   IconButton(tooltip:'Фильтры',isSelected:filters.active,onPressed:chooseFilters,icon:const Icon(Symbols.filter_list_rounded)),
   IconButton(tooltip:'Поиск расчётов',onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>HistorySearch(
    ledger:widget.ledger,initial:filters,onOpen:(p){final c=widget.ledger.periods[p];if(c!=null)openDetails(c);}
   ))),icon:const Icon(Symbols.search_rounded)),
  ],children:[
   FilterChips(filters:filters,ledger:widget.ledger,onChanged:(v)=>setState(()=>filters=v)),
   if(year!=null)Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:Align(alignment:Alignment.centerLeft,child:InputChip(label:Text(year!),onDeleted:()=>setState(()=>year=null)))),
   if(records.isEmpty)Padding(padding:const EdgeInsets.all(24),child:Column(children:[
    const Icon(Symbols.history_rounded,size:52),const SizedBox(height:12),
    TextFont(text:all.isEmpty?'Пока нет расчётов':'Нет расчётов по выбранным фильтрам',fontSize:23,textAlign:TextAlign.center),
    const SizedBox(height:10),
    if(all.isEmpty)...[const Caption('Здесь появятся сохранённые расчёты.'),const SizedBox(height:14),Primary('Открыть расчёт',()=>widget.onOpen(widget.selectedPeriod))]
    else TextButton(onPressed:()=>setState((){filters=const HistoryFilters();year=null;}),child:const Text('Сбросить фильтры')),
   ]))
   else for(final group in groups.entries)...[
    Padding(padding:const EdgeInsetsDirectional.fromSTEB(20,18,20,7),child:Row(children:[
     Expanded(child:TextFont(text:group.key,fontSize:19,fontWeight:FontWeight.bold)),
     Caption(group.value.length.toString()+' / 12 мес.'),
    ])),
    for(final c in group.value)HistoryEntry(calculation:c,onTap:()=>openDetails(c),onLongPress:()=>contextActions(c),showYear:false),
   ],
   const SizedBox(height:24),
  ]);
 }
}
class HistoryEntry extends StatelessWidget{
 const HistoryEntry({super.key,required this.calculation,required this.onTap,this.onLongPress,this.showYear=true});
 final Calculation calculation;
 final VoidCallback onTap;
 final VoidCallback? onLongPress;
 final bool showYear;
 @override Widget build(BuildContext context){
  final c=calculation;
  final title=showYear?monthName(c.period):monthNames[int.parse(c.period.substring(5))-1];
  return Padding(padding:const EdgeInsets.symmetric(horizontal:13,vertical:2),child:Tappable(
   borderRadius:12,color:Colors.transparent,onTap:onTap,onLongPress:onLongPress,
   child:Padding(padding:const EdgeInsetsDirectional.fromSTEB(8,10,8,10),child:Row(children:[
    Container(width:44,height:44,decoration:BoxDecoration(
     color:Theme.of(context).colorScheme.secondaryContainer.withOpacity(.65),borderRadius:BorderRadius.circular(14)),
     child:Icon(c.complete?Symbols.receipt_long_rounded:Symbols.edit_note_rounded,size:24,color:Theme.of(context).colorScheme.onSecondaryContainer)),
    const SizedBox(width:13),
    Expanded(child:LayoutBuilder(builder:(ctx,constraints)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(child:TextFont(text:title,fontSize:17,fontWeight:FontWeight.bold,maxLines:2)),
      const SizedBox(width:8),
      ConstrainedBox(constraints:BoxConstraints(maxWidth:constraints.maxWidth*.52),child:TextFont(text:historyMoney(c.total),
       fontSize:18,fontWeight:FontWeight.bold,autoSizeText:true,minFontSize:10,maxFontSize:18,maxLines:1,textAlign:TextAlign.end)),
     ]),
     const SizedBox(height:3),
     Caption(dateLabel(c.start)+' — '+dateLabel(c.end),size:12),
     if(!c.complete)const Caption('Черновик · предварительная сумма',size:12),
    ]))),
   ])),
  ));
 }
}
class HistoryDetail extends StatelessWidget{
 const HistoryDetail({super.key,required this.calculation,required this.onEdit,this.onMessage});
 final Calculation calculation;
 final VoidCallback onEdit;
 final ValueChanged<String>? onMessage;
 @override Widget build(BuildContext context){
  final c=calculation;
  return Scaffold(body:CashewPage(title:monthName(c.period),backButton:true,allowDismiss:true,actions:[
   IconButton(tooltip:'Копировать расчёт',icon:const Icon(Symbols.content_copy_rounded),onPressed:()async{
    await Clipboard.setData(ClipboardData(text:historyReport(c)));
    if(context.mounted)onMessage?.call('Расчёт скопирован');
   }),
   IconButton(tooltip:'Редактировать расчёт',icon:const Icon(Symbols.edit_rounded),onPressed:(){
    Navigator.of(context).popUntil((route)=>route.isFirst);
    onEdit();
   }),
  ],children:[
   Padding(padding:const EdgeInsets.fromLTRB(20,4,20,14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Caption(dateLabel(c.start)+' — '+dateLabel(c.end)),
    const SizedBox(height:8),
    TextFont(text:historyMoney(c.total),fontSize:32,fontWeight:FontWeight.bold,autoSizeText:true,minFontSize:16,maxFontSize:32,maxLines:1),
    Caption(c.complete?'Расчёт сформирован':'Предварительный итог'),
   ])),
   const SectionTitle('Начисления'),
   for(final l in c.lines)ChargeRow(line:l,subtitle:historyDescription(l),value:historyMoney(l.amount)),
   if(c.adjustments.isNotEmpty)...[
    const SectionTitle('Корректировки'),
    for(final a in c.adjustments)SettingsRow(title:a.name,icon:Symbols.receipt_long_rounded,value:historyMoney(a.kopecks)),
   ],
   if(c.note.isNotEmpty)...[
    const SectionTitle('Заметка'),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Caption(c.note)),
   ],
   if(c.unusedCredit>0)Padding(padding:const EdgeInsets.all(20),child:Caption('Неиспользованный зачёт: '+historyMoney(c.unusedCredit))),
   const SizedBox(height:24),
  ]));
 }
}
class HistorySearch extends StatefulWidget{
 const HistorySearch({super.key,required this.ledger,required this.initial,required this.onOpen});
 final Ledger ledger;final HistoryFilters initial;final ValueChanged<String> onOpen;
 @override State<HistorySearch> createState()=>_HistorySearchState();
}
class _HistorySearchState extends State<HistorySearch>{
 String query='';late HistoryFilters filters=widget.initial;
 @override Widget build(BuildContext context){
  final q=query.trim().toLowerCase();
  final results=widget.ledger.periods.values.where((c)=>filters.matches(c)&&(q.isEmpty||
   [monthName(c.period),c.period,c.note,historyMoney(c.total),for(final l in c.lines)l.name,for(final a in c.adjustments)a.name].any((s)=>s.toLowerCase().contains(q)))).toList()
   ..sort((a,b)=>b.period.compareTo(a.period));
  return Scaffold(body:CashewPage(title:'Поиск расчётов',backButton:true,allowDismiss:true,
   actions:[IconButton(tooltip:'Фильтры',isSelected:filters.active,onPressed:()async{
    final result=await selectHistoryFilters(context,widget.ledger,filters);if(result!=null&&mounted)setState(()=>filters=result);
   },icon:const Icon(Symbols.filter_alt_rounded))],children:[
    TextInput(labelText:'Месяц, услуга, сумма или заметка',icon:Symbols.search_rounded,onChanged:(v)=>setState(()=>query=v)),
    FilterChips(filters:filters,ledger:widget.ledger,onChanged:(v)=>setState(()=>filters=v)),
    Padding(padding:const EdgeInsets.all(18),child:Caption('Найдено: '+results.length.toString())),
    for(final c in results)HistoryEntry(calculation:c,onTap:()=>widget.onOpen(c.period)),
   ]));
 }
}
