// GPL-3.0. Utility analytics on the Cashew chart renderers.
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/pageFramework.dart';
import 'cashew/lineGraph.dart';
import 'cashew/barGraph.dart';
import 'cashew/pieGraph.dart';
import 'cashew/textWidgets.dart';
import 'cashew/tappable.dart';
import 'domain.dart';
import 'ui.dart';

String exactMoney(BigInt n){
 final s=n.abs().toString().padLeft(3,'0');
 final whole=s.substring(0,s.length-2).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_)=>'\u00a0');
 return (n.isNegative?'−':'')+whole+','+s.substring(s.length-2)+' ₽';
}
String compactAxis(double n){
 if(n.abs()>=1000000)return NumberFormat('0.#','ru_RU').format(n/1000000)+' млн';
 if(n.abs()>=1000)return NumberFormat('0.#','ru_RU').format(n/1000)+' тыс.';
 return NumberFormat('0.##','ru_RU').format(n);
}
/// Actual amounts are never changed. Only the display angle of a dominant
/// category is capped at 75%, distributing the remaining angle proportionally.
List<double> readablePieWeights(List<double> amounts,{bool balanced=true}){
 final total=amounts.fold<double>(0,(a,b)=>a+b);
 if(total<=0||!balanced)return List<double>.of(amounts);
 final largest=amounts.reduce(math.max),index=amounts.indexOf(largest),rest=total-largest;
 if(rest<=0||largest/total<=.75)return List<double>.of(amounts);
 return [for(var i=0;i<amounts.length;i++) i==index?total*.75:amounts[i]/rest*total*.25];
}
class StatCategory{
 StatCategory(this.id,this.name,this.icon,this.color);
 final String id,name,icon;
 final int color;
 BigInt sum=BigInt.zero;
}
class StatisticsPage extends StatefulWidget {
 const StatisticsPage({super.key,required this.ledger,required this.actions,required this.onPeriod,this.pageKey});
 final Ledger ledger;
 final List<Widget> actions;
 final ValueChanged<String> onPeriod;
 final GlobalKey<CashewPageState>? pageKey;
 @override State<StatisticsPage> createState()=>_StatisticsPageState();
}
class _StatisticsPageState extends State<StatisticsPage>{
 int length=6;
 String? end,selected;
 String mode='cost';
 bool bars=true;
 bool balancedPie=true;
 String get latest{
  final keys=widget.ledger.periods.values.where((c)=>c.calculated).map((c)=>c.period).toList()..sort();
  return keys.isEmpty?duePeriod():keys.last;
 }
 List<String> get periods{
  final anchor=end??latest,result=<String>[];
  for(int i=length-1;i>=0;i--){
   try{result.add(shiftPeriod(anchor,-i));}on FormatException{/* lower calendar boundary */}
  }
  return result;
 }
 void select(String? id){setState((){selected=selected==id?null:id;mode='cost';});}
 Charge? charge(Calculation? c,String id){
  if(c==null||!c.calculated)return null;
  for(final line in c.lines){if(line.id==id)return line;}
  return null;
 }
 String shortLabel(String p)=>shortMonths[int.parse(p.substring(5))-1];
 String label(String p)=>shortLabel(p)+' '+p.substring(2,4);
 Future<void> periodPicker()async{
  final keys=widget.ledger.periods.values.where((c)=>c.calculated).map((c)=>c.period).toList()..sort((a,b)=>b.compareTo(a));
  final result=await cashewSheet<String>(context,'Последний месяц',(ctx)=>Column(children:[
   for(final p in keys)SettingsRow(title:monthName(p),icon:Symbols.calendar_month_rounded,
    onTap:()=>Navigator.pop(ctx,p),value:p==(end??latest)?'Выбран':null),
  ]));
  if(result!=null&&mounted)setState(()=>end=result);
 }
 @override Widget build(BuildContext context){
  final months=periods;
  final complete=months.map((p)=>widget.ledger.periods[p]).map((c)=>c?.calculated==true?c:null).toList();
  final categories=<String,StatCategory>{};
  var total=BigInt.zero,charges=BigInt.zero;
  int count=0;
  for(final c in complete){
   if(c==null)continue;count++;total+=BigInt.from(c.total!);
   for(final l in c.lines){
    final cat=categories.putIfAbsent(l.id,()=>StatCategory(l.id,l.name,l.icon,l.color));
    cat.sum+=BigInt.from(l.amount!);charges+=BigInt.from(l.amount!);
   }
  }
  final expenses=widget.ledger.expenses;
  final spent=expenses.where((e)=>months.contains(periodOf(DateTime.parse(e.date)))).fold(BigInt.zero,(a,e)=>a+BigInt.from(e.amount));
  final returned=expenses.expand((e)=>e.returns).where((r)=>months.contains(periodOf(DateTime.parse(r.date)))).fold(BigInt.zero,(a,r)=>a+BigInt.from(r.amount));
  final credits=widget.ledger.periods.values.where((c)=>months.contains(c.period)).expand((c)=>c.credits).fold(BigInt.zero,(a,c)=>a+BigInt.from(c.amount));
  final cats=categories.values.toList()..sort((a,b)=>b.sum.compareTo(a.sum));
  final cat=categories[selected];
  final detail=cat==null?<Charge>[]:[for(final c in complete)if(charge(c,cat.id)!=null)charge(c,cat.id)!];
  final unit=detail.isEmpty?'':detail.first.unit;
  final canUsage=detail.isNotEmpty&&detail.every((l)=>l.unit==unit&&(l.kind=='meter'||l.kind=='quantity'));
  final canRate=canUsage&&detail.every((l)=>scaled(l.rate,4)!=null);
  final metric=cat==null?'cost':mode=='usage'&&canUsage?'usage':mode=='rate'&&canRate?'rate':'cost';
  final values=<double?>[];
  for(final c in complete){
   if(c==null){values.add(null);continue;}
   if(cat==null){values.add(c.total!/100);continue;}
   final l=charge(c,cat.id);
   values.add(l==null?null:metric=='usage'?l.usage==null?null:l.usage!/1000:
    metric=='rate'?(scaled(l.rate,4)??0)/10000:l.amount!/100);
  }
  final known=values.whereType<double>().toList();
  final max=math.max(1.0,known.isEmpty?1.0:known.reduce((a,b)=>math.max(a,b))*1.12);
  final color=cat==null?Theme.of(context).colorScheme.primary:Color(cat.color);
  String formatted(double v)=>metric=='cost'?money((v*100).round()):NumberFormat(metric=='rate'?'#,##0.####':'#,##0.###','ru_RU').format(v)+(metric=='rate'?' ₽ / '+unit:' '+unit);
  final segments=<List<FlSpot>>[];
  List<FlSpot> run=[];
  for(var i=0;i<values.length;i++){
   final v=values[i];
   if(v==null){if(run.isNotEmpty){segments.add(run);run=[];}}
   else{run.add(FlSpot(i.toDouble(),v));}
  }
  if(run.isNotEmpty)segments.add(run);
  final useBars=bars||segments.any((s)=>s.length==1)||months.length<2;
  final groups=[for(var i=0;i<values.length;i++)makeGroupData(i,values[i]??0,0,values[i]==null?Colors.transparent:color)];
  final initial=[for(var i=0;i<values.length;i++)makeGroupData(i,0,0,values[i]==null?Colors.transparent:color)];
  final positive=cats.where((c)=>c.sum>BigInt.zero).toList();
  final weights=readablePieWeights(positive.map((c)=>c.sum.toDouble()).toList(),balanced:balancedPie);
  final adjusted=positive.asMap().entries.any((e)=>(weights[e.key]-e.value.sum.toDouble()).abs()>.0001);
  final pie=[for(var i=0;i<positive.length;i++)PieSlice(positive[i].id,positive[i].name,positive[i].sum.toDouble(),Color(positive[i].color),serviceIcon(positive[i].icon),visualValue:weights[i])];
  final graphKey=(cat?.id??'all')+'-'+metric+'-'+months.last+'-'+length.toString();
  return CashewPage(key:widget.pageKey,title:'Аналитика',actions:widget.actions,children:[
   Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    SegmentedButton<int>(segments:const [ButtonSegment(value:3,label:Text('3 мес.')),ButtonSegment(value:6,label:Text('6 мес.')),ButtonSegment(value:12,label:Text('Год'))],
      selected:{length},onSelectionChanged:(v)=>setState(()=>length=v.first)),
    const SizedBox(height:8),
    Tappable(color:Colors.transparent,borderRadius:12,onTap:count>0||widget.ledger.periods.values.any((c)=>c.calculated)?periodPicker:null,child:Padding(padding:const EdgeInsets.symmetric(vertical:10),
     child:Row(children:[Expanded(child:Caption(monthName(months.first)+' — '+monthName(months.last))),const Icon(Symbols.calendar_month_rounded,size:20)]))),
    const SizedBox(height:8),Caption('Завершено '+count.toString()+' из '+months.length.toString()+' расчётов'),
    TextFont(text:exactMoney(total),fontSize:35,fontWeight:FontWeight.bold,maxLines:1,autoSizeText:true,minFontSize:18,maxFontSize:35),
    Caption('Итого за период, с корректировками'+(count==0?'':' · В среднем '+exactMoney(total~/BigInt.from(count))+' / мес.')),
   ])),
   if(spent!=BigInt.zero||returned!=BigInt.zero||credits!=BigInt.zero)...[
    const SectionTitle('Разовые расходы'),
    SettingsRow(title:'Расходы',icon:Symbols.construction_rounded,value:exactMoney(spent)),
    SettingsRow(title:'Возвраты',icon:Symbols.undo_rounded,value:exactMoney(-returned)),
    SettingsRow(title:'Зачёты',icon:Symbols.receipt_long_rounded,value:exactMoney(-credits)),
   ],
   if(count==0)const Padding(padding:EdgeInsets.all(24),child:Caption('В выбранном периоде нет завершённых расчётов.'))
   else ...[
    SectionTitle(cat==null?'Динамика квартплаты':cat.name,action:cat==null?null:()=>select(cat.id),icon:Symbols.close_rounded,tooltip:'Все услуги'),
    if(cat!=null&&(canUsage||canRate))Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:SegmentedButton<String>(
     segments:[const ButtonSegment(value:'cost',label:Text('Стоимость')),if(canUsage)const ButtonSegment(value:'usage',label:Text('Расход')),if(canRate)const ButtonSegment(value:'rate',label:Text('Тариф'))],
     selected:{metric},onSelectionChanged:(v)=>setState(()=>mode=v.first))),
    Padding(padding:const EdgeInsets.fromLTRB(18,6,18,4),child:Row(children:[
     Expanded(child:Caption(known.length.toString()+' мес. с данными'+(metric=='cost'?'': ' · '+unit))),
     IconButton(tooltip:'Линейный график',isSelected:!useBars,onPressed:segments.any((s)=>s.length==1)?null:()=>setState(()=>bars=false),icon:const Icon(Symbols.show_chart_rounded)),
     IconButton(tooltip:'Столбчатый график',isSelected:useBars,onPressed:()=>setState(()=>bars=true),icon:const Icon(Symbols.bar_chart_rounded)),
    ])),
    if(known.isEmpty)const Padding(padding:EdgeInsets.all(18),child:Caption('Нет данных для выбранного показателя.'))
    else if(useBars)BarGraph(key:ValueKey('bar-'+graphKey),
      color:color,dateRanges:[for(final p in months)DateTimeRange(start:widget.ledger.periods[p]?.start??boundary(p,5),end:widget.ledger.periods[p]?.end??boundary(shiftPeriod(p,1),5))],
      labels:[for(final p in months)shortLabel(p)],formatAxis:compactAxis,formatValue:formatted,present:values.map((v)=>v!=null).toList(),
      bars:groups,initialBars:initial,horizontalLineAt:null,maxY:max,onTap:(i)=>widget.onPeriod(months[i]))
    else SizedBox(height:215,child:CashewLineGraph(key:ValueKey('line-'+graphKey),
      spots:segments,maxPair:Pair((months.length-1).toDouble(),max),minPair:Pair(0,0),color:color,enableTouch:true,
      labelAt:(i)=>i>=0&&i<months.length?label(months[i]):'',formatValue:formatted,formatAxis:compactAxis)),
    const Padding(padding:EdgeInsets.symmetric(horizontal:18,vertical:8),child:Caption('Пропуски — нет завершённого расчёта или данных услуги.')),
    const SectionTitle('Структура начислений'),
    if(pie.isNotEmpty)...[
     Padding(padding:const EdgeInsets.symmetric(horizontal:18,vertical:4),child:SegmentedButton<bool>(
      segments:const [ButtonSegment(value:true,label:Text('Читаемо')),ButtonSegment(value:false,label:Text('Точные доли'))],
      selected:{balancedPie},onSelectionChanged:(v)=>setState(()=>balancedPie=v.first))),
     Center(child:CashewPieGraph(data:pie,selected:cat?.id,onSelect:(id)=>setState((){selected=id;mode='cost';}),
      center:Column(mainAxisSize:MainAxisSize.min,children:[
       TextFont(text:cat?.name??'Начислено',fontSize:11,maxLines:2,textAlign:TextAlign.center),
       TextFont(text:exactMoney(cat?.sum??charges),fontSize:14,fontWeight:FontWeight.bold,maxLines:1,autoSizeText:true,minFontSize:8,maxFontSize:14),
      ]))),
     if(adjusted)const Padding(padding:EdgeInsets.symmetric(horizontal:18,vertical:4),child:Caption('Размеры секторов скорректированы')),
    ],
    const Padding(padding:EdgeInsets.symmetric(horizontal:18,vertical:8),child:Caption('Без корректировок')),
    for(final c in cats)...[
     LedgerRow(leading:ServiceGlyph(icon:c.icon,color:c.color),title:c.name,
      subtitle:charges==BigInt.zero?'0%':NumberFormat('0.#','ru_RU').format(c.sum.toDouble()/charges.toDouble()*100)+'%',
      value:exactMoney(c.sum),selected:c.id==cat?.id,onTap:()=>select(c.id)),
     Padding(padding:const EdgeInsetsDirectional.fromSTEB(62,0,20,8),child:ClipRRect(
      borderRadius:BorderRadius.circular(6),child:LinearProgressIndicator(
       value:charges==BigInt.zero?0:(c.sum.toDouble()/charges.toDouble()).clamp(0.0,1.0).toDouble(),
       minHeight:6,color:Color(c.color)))),
    ],
    const SectionTitle('По месяцам'),
    for(var i=months.length-1;i>=0;i--)SettingsRow(title:monthName(months[i]),icon:Symbols.calendar_month_rounded,
     subtitle:complete[i]==null?'Нет завершённого расчёта':null,value:values[i]==null?'—':formatted(values[i]!),
     onTap:complete[i]==null?null:()=>widget.onPeriod(months[i])),
   ]
  ]);
 }
}
