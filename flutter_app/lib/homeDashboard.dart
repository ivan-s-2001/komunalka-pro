// GPL-3.0. Native implementation of the V4 dashboard. No demonstration data.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/compat.dart';
import 'cashew/countNumber.dart';
import 'cashew/textWidgets.dart';
import 'cashew/tappable.dart';
import 'domain.dart';
import 'ui.dart';

class HomeMonthCard extends StatelessWidget{
 const HomeMonthCard({super.key,required this.calc,required this.onSelect,required this.onCalendar,required this.onDetails});
 final Calculation calc;
 final ValueChanged<String> onSelect;
 final VoidCallback onCalendar,onDetails;
 void step(int n){try{final p=shiftPeriod(calc.period,n);if(p!='9999-12')onSelect(p);}on FormatException{}}
 @override Widget build(BuildContext context){
  final complete=calc.calculated;
  final compact=MediaQuery.sizeOf(context).height<700;
  final scheme=Theme.of(context).colorScheme;
  final background=Theme.of(context).brightness==Brightness.light?Color.alphaBlend(scheme.primary.withOpacity(.035),Colors.white):const Color(0xff222427);
  final month=Row(children:[
   IconButton(tooltip:'Предыдущий месяц',onPressed:()=>step(-1),icon:const Icon(Symbols.chevron_left_rounded)),
   Expanded(child:Tappable(color:Colors.transparent,borderRadius:20,onTap:onCalendar,child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
    const Icon(Symbols.calendar_month_rounded,size:20),const SizedBox(width:8),
    Flexible(child:TextFont(text:monthName(calc.period),fontSize:17,fontWeight:FontWeight.bold,maxLines:1)),
   ]))),
   IconButton(tooltip:'Следующий месяц',onPressed:()=>step(1),icon:const Icon(Symbols.chevron_right_rounded)),
  ]);
  final amount=Tooltip(message:'Открыть расчёт',child:Tappable(color:Colors.transparent,onTap:onDetails,child:Padding(
   padding:EdgeInsets.fromLTRB(16,compact?0:4,16,compact?8:14),child:Column(children:[
    Caption(dateLabel(calc.start)+' — '+dateLabel(calc.end)),
    SizedBox(height:compact?2:6),
    Row(mainAxisAlignment:MainAxisAlignment.center,children:[
     Flexible(child:CountNumber(count:(calc.total??0)/100,initialCount:(calc.total??0)/100,decimals:2,duration:const Duration(milliseconds:220),textBuilder:(v)=>TextFont(text:calc.total==null||!calc.hasInput&&calc.lines.every((c)=>c.amount==null)?'—':money((v*100).round()),fontSize:29,fontWeight:FontWeight.bold,autoSizeText:true,minFontSize:14,maxFontSize:29,maxLines:1))),
     const Icon(Symbols.chevron_right_rounded,size:20),
    ]),
    if(!complete&&calc.hasInput)const Caption('Черновик'),
   ]),
  )));
  return Padding(padding:EdgeInsets.fromLTRB(18,0,18,compact?0:8),child:ClipRRect(
   borderRadius:BorderRadius.circular(20),child:ColoredBox(color:background,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Padding(padding:EdgeInsets.fromLTRB(6,compact?0:4,6,0),child:month),amount,
   ])),
  ));
 }
}
class HomeTrend extends StatelessWidget{
 const HomeTrend({super.key,required this.ledger,required this.period,required this.onTap});
 final Ledger ledger;
 final String period;
 final VoidCallback onTap;
 @override Widget build(BuildContext context){
  final months=<String>[];
  for(int i=5;i>=0;i--){try{months.add(shiftPeriod(period,-i));}on FormatException{}}
  final values=[for(final p in months)ledger.periods[p]?.calculated==true?ledger.periods[p]!.total:null];
  final known=values.whereType<int>().toList();
  final max=known.fold<int>(1,(a,b)=>a>b?a:b);
  final compact=MediaQuery.sizeOf(context).height<700;
  final barHeight=compact?38.0:58.0;
  final scheme=Theme.of(context).colorScheme;
  final before=values.length>=2?values[values.length-2]:null,now=values.last;
  final diff=before!=null&&now!=null?now-before:null;
  Widget bar(int? v,bool current)=>Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:6),child:Align(
   alignment:Alignment.bottomCenter,child:Container(height:v==null?0:(v/max*barHeight).clamp(2.0,barHeight).toDouble(),
    decoration:BoxDecoration(color:scheme.primary.withOpacity(current ? .8 : .42),borderRadius:BorderRadius.circular(5))),
  )));
  return LedgerSurface(onTap:onTap,padding:EdgeInsets.all(compact?8:12),margin:EdgeInsets.symmetric(horizontal:18,vertical:compact?0:4),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(children:[Expanded(child:Caption(diff!=null&&before!=null&&before>0?(diff>0?'+':'')+(diff/before*100).toStringAsFixed(1).replaceAll('.',',')+'%':'6 месяцев')),if(diff!=null)Flexible(child:TextFont(text:(diff>0?'+':'')+money(diff),fontSize:14,fontWeight:FontWeight.w600,maxLines:1))]),
     const SizedBox(height:4),
     if(known.isEmpty)const Center(child:Padding(padding:EdgeInsets.all(14),child:Caption('Нет данных')))
     else SizedBox(height:barHeight,child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[for(var i=0;i<values.length;i++)bar(values[i],i==values.length-1)])),
     SizedBox(height:compact?4:8),Row(children:[for(final p in months)Expanded(child:TextFont(text:shortMonths[int.parse(p.substring(5))-1],fontSize:11,textAlign:TextAlign.center,maxLines:1))]),
    ]));
 }
}
