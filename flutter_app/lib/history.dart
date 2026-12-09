// GPL-3.0. Utility history adapted from Cashew TransactionsListPage,
// TransactionsSearchPage and AppliedFilterChips, pinned revision 9cfbe50.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard,ClipboardData,HapticFeedback;
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/pageFramework.dart';
import 'cashew/monthSelector.dart';
import 'cashew/textInput.dart';
import 'cashew/textWidgets.dart';
import 'cashew/tappable.dart';
import 'cashew/countNumber.dart';
import 'domain.dart';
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
String historyReport(Calculation c)=>[
 'Квартплата за '+monthName(c.period),dateLabel(c.start)+' — '+dateLabel(c.end),
 for(final l in c.lines)l.name+': '+money(l.amount),
 for(final a in c.adjustments)a.name+': '+money(a.kopecks),
 if(c.note.isNotEmpty)c.note,
 (c.complete?'Итого: ':'Предварительный итог: ')+money(c.total),
].join('\n');

class HistoryPage extends StatefulWidget{
 const HistoryPage({super.key,required this.ledger,required this.selectedPeriod,required this.onOpen,required this.actions,this.onMessage});
 final Ledger ledger;final String selectedPeriod;final ValueChanged<String> onOpen;final List<Widget> actions;final ValueChanged<String>? onMessage;
 @override State<HistoryPage> createState()=>_HistoryPageState();
}
class _HistoryPageState extends State<HistoryPage>{
 late String period=widget.selectedPeriod;
 late final PageController pages=PageController(initialPage:monthIndex(period));
 HistoryFilters filters=const HistoryFilters();
 void go(String p){
  if(!validPeriod(p)||p=='9999-12'||!mounted)return;
  final i=monthIndex(p),old=monthIndex(period);
  if(!pages.hasClients){setState(()=>period=p);return;}
  if(i==old)return;
  if((i-old).abs()==1){pages.animateToPage(i,duration:const Duration(milliseconds:1000),curve:Curves.easeInOutCubicEmphasized);}
  else{pages.jumpToPage(i);}
 }
 @override void didUpdateWidget(covariant HistoryPage old){
  super.didUpdateWidget(old);
  if(old.selectedPeriod!=widget.selectedPeriod)WidgetsBinding.instance.addPostFrameCallback((_)=>go(widget.selectedPeriod));
 }
 @override void dispose(){pages.dispose();super.dispose();}
 Future<void> calendar()async{
  final keys=widget.ledger.periods.values.where((c)=>c.hasInput).map((c)=>c.period).toSet().toList()..sort((a,b)=>b.compareTo(a));
  int year=int.parse(period.substring(0,4));
  final result=await cashewSheet<String>(context,'Расчётный период',(ctx)=>StatefulBuilder(builder:(ctx,local)=>Column(children:[
   Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
    IconButton(onPressed:year>1900?()=>local(()=>year--):null,icon:const Icon(Symbols.chevron_left_rounded)),
    TextFont(text:year.toString(),fontSize:23,fontWeight:FontWeight.bold),
    IconButton(onPressed:year<9999?()=>local(()=>year++):null,icon:const Icon(Symbols.chevron_right_rounded))]),
   GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:3,childAspectRatio:2.1,children:[
    for(int i=1;i<=12;i++)if(year!=9999||i!=12)Padding(padding:const EdgeInsets.all(4),child:Tappable(borderRadius:12,
     color:periodOf(DateTime(year,i))==period?Theme.of(ctx).colorScheme.secondaryContainer:Colors.transparent,
     onTap:()=>Navigator.pop(ctx,periodOf(DateTime(year,i))),child:Center(child:TextFont(text:shortMonths[i-1],fontSize:15))))]),
   if(keys.isNotEmpty)...[const Divider(),const TextFont(text:'Сохранённые месяцы',fontSize:17,fontWeight:FontWeight.bold),
    for(final p in keys)SettingsRow(title:monthName(p),icon:Symbols.calendar_month_rounded,onTap:()=>Navigator.pop(ctx,p))],
  ])));
  if(result!=null&&mounted)go(result);
 }
 Future<void> chooseFilters()async{
  final result=await selectHistoryFilters(context,widget.ledger,filters);
  if(result!=null&&mounted)setState(()=>filters=result);
 }
 Future<void> contextActions(Calculation c)async{
  HapticFeedback.selectionClick();
  final result=await cashewSheet<String>(context,monthName(c.period),(ctx)=>Column(children:[
   SettingsRow(title:'Открыть расчёт',icon:Symbols.receipt_long_rounded,onTap:()=>Navigator.pop(ctx,'open')),
   SettingsRow(title:'Копировать расчёт',icon:Symbols.content_copy_rounded,onTap:()=>Navigator.pop(ctx,'copy')),
  ]));
  if(!mounted)return;
  if(result=='open')widget.onOpen(c.period);
  if(result=='copy'){await Clipboard.setData(ClipboardData(text:historyReport(c)));if(mounted){widget.onMessage?.call('Расчёт скопирован');}}
 }
 @override Widget build(BuildContext context){
  final any=widget.ledger.periods.values.any((c)=>c.hasInput);
  return CashewPage(title:'История',scrollToTop:false,
   actions:[IconButton(tooltip:'Фильтры',isSelected:filters.active,onPressed:chooseFilters,icon:const Icon(Symbols.filter_alt_rounded)),
    IconButton(tooltip:'Поиск расчётов',onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>HistorySearch(
     ledger:widget.ledger,initial:filters,onOpen:(p){Navigator.of(context).pop();widget.onOpen(p);}))),icon:const Icon(Symbols.search_rounded)),...widget.actions],
   nestedBody:Column(children:[
    MonthSelector(period:period,onSelect:go,onCalendar:calendar),
    FilterChips(filters:filters,ledger:widget.ledger,onChanged:(v)=>setState(()=>filters=v)),
    Expanded(child:PageView.builder(controller:pages,itemCount:historyMonthCount,onPageChanged:(i)=>setState(()=>period=monthAt(i)),
     itemBuilder:(ctx,i){
      final p=monthAt(i),c=widget.ledger.periods[p];
      return ListView(key:PageStorageKey('history-'+p),padding:const EdgeInsets.only(bottom:24),children:[
       if(c==null||!c.hasInput)Padding(padding:const EdgeInsets.all(24),child:Column(children:[
        const Icon(Symbols.history_rounded,size:52),const SizedBox(height:12),TextFont(text:any?'Нет расчёта за этот месяц':'Пока нет расчётов',fontSize:23,textAlign:TextAlign.center),
        const Caption('Просмотр истории не создаёт новый расчёт.'),const SizedBox(height:14),Primary('Открыть расчёт',()=>widget.onOpen(p))]))
       else if(!filters.matches(c))const Padding(padding:EdgeInsets.all(24),child:Caption('Нет расчётов по выбранным фильтрам.'))
       else ...[
        HistoryEntry(calculation:c,onTap:()=>widget.onOpen(p),onLongPress:()=>contextActions(c)),
        const SectionTitle('Начисления'),
        for(final l in c.lines.where((l)=>filters.service==null||l.id==filters.service))
         ChargeRow(line:l,subtitle:historyDescription(l),value:money(l.amount)),
        if(filters.service==null)for(final a in c.adjustments)SettingsRow(title:a.name,icon:Symbols.receipt_long_rounded,value:money(a.kopecks)),
        if(c.note.isNotEmpty)Padding(padding:const EdgeInsets.all(18),child:Caption(c.note)),
        Padding(padding:const EdgeInsets.all(18),child:Primary('Открыть расчёт',()=>widget.onOpen(p))),
       ]
      ]);
     })),
   ]));
 }
}
class HistoryEntry extends StatelessWidget{
 const HistoryEntry({super.key,required this.calculation,required this.onTap,this.onLongPress});
 final Calculation calculation;final VoidCallback onTap;final VoidCallback? onLongPress;
 @override Widget build(BuildContext context){
  final c=calculation;
  return Padding(padding:const EdgeInsets.symmetric(horizontal:13,vertical:5),child:Tappable(
   borderRadius:15,color:Theme.of(context).colorScheme.secondaryContainer.withOpacity(.55),onTap:onTap,onLongPress:onLongPress,
   child:Padding(padding:const EdgeInsetsDirectional.fromSTEB(14,12,14,12),child:Row(children:[
    const Icon(Symbols.calendar_month_rounded,size:32),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     TextFont(text:monthName(c.period),fontSize:17,fontWeight:FontWeight.bold),
     Caption(dateLabel(c.start)+' — '+dateLabel(c.end),size:11),if(!c.complete)const Caption('Черновик',size:12)
    ])),
    Flexible(child:TextFont(text:money(c.total),fontSize:20,fontWeight:FontWeight.bold,autoSizeText:true,minFontSize:11,maxFontSize:20,maxLines:1,textAlign:TextAlign.end)),
   ]))));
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
   [monthName(c.period),c.period,c.note,money(c.total),for(final l in c.lines)l.name,for(final a in c.adjustments)a.name].any((s)=>s.toLowerCase().contains(q)))).toList()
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
