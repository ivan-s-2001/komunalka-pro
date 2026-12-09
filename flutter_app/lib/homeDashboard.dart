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
 const HomeMonthCard({super.key,required this.calc,required this.onSelect,required this.onCalendar,required this.onDetails,required this.onReadings});
 final Calculation calc;
 final ValueChanged<String> onSelect;
 final VoidCallback onCalendar,onDetails,onReadings;
 void step(int n){try{final p=shiftPeriod(calc.period,n);if(p!='9999-12')onSelect(p);}on FormatException{}}
 @override Widget build(BuildContext context){
  final meters=calc.lines.where((l)=>l.kind=='meter').toList();
  final ready=meters.where((l)=>l.usage!=null).length;
  final complete=calc.complete;
  final scheme=Theme.of(context).colorScheme;
  final background=dynamicPastel(context,scheme.secondaryContainer,amountLight:.25,amountDark:.4);
  final month=Row(children:[
   IconButton(tooltip:'Предыдущий месяц',onPressed:()=>step(-1),icon:const Icon(Symbols.chevron_left_rounded)),
   Expanded(child:Tappable(color:Colors.transparent,borderRadius:20,onTap:onCalendar,child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
    const Icon(Symbols.calendar_month_rounded,size:20),const SizedBox(width:8),
    Flexible(child:TextFont(text:monthName(calc.period),fontSize:17,fontWeight:FontWeight.bold,maxLines:1)),
   ]))),
   IconButton(tooltip:'Следующий месяц',onPressed:()=>step(1),icon:const Icon(Symbols.chevron_right_rounded)),
  ]);
  final amount=Tooltip(message:'Открыть расчёт',child:Tappable(color:Colors.transparent,onTap:onDetails,child:Padding(
   padding:const EdgeInsets.fromLTRB(20,14,16,15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:Caption(complete?'Начислено за период':calc.hasInput?'Предварительный итог':'Квартплата')),const Icon(Symbols.chevron_right_rounded)]),
    const SizedBox(height:5),
    if(calc.total==null||!calc.hasInput&&calc.lines.every((c)=>c.amount==null))const TextFont(text:'—',fontSize:32,fontWeight:FontWeight.bold)
    else CountNumber(count:calc.total!/100,initialCount:calc.total!/100,decimals:2,duration:const Duration(milliseconds:220),textBuilder:(v)=>TextFont(text:money((v*100).round()),fontSize:32,fontWeight:FontWeight.bold,autoSizeText:true,minFontSize:14,maxFontSize:32,maxLines:1)),
    const SizedBox(height:5),Caption(dateLabel(calc.start)+' — '+dateLabel(calc.end)),
   ]),
  )));
  final state=Row(children:[
   Container(width:38,height:38,decoration:BoxDecoration(color:scheme.secondaryContainer,borderRadius:BorderRadius.circular(12)),
    child:Icon(calc.paid?Symbols.check_circle_rounded:complete?Symbols.receipt_long_rounded:Symbols.speed_rounded,size:22,color:scheme.onSecondaryContainer)),
   const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    TextFont(text:complete||calc.paymentChanged?calculationStatus(calc):!calc.hasInput?'Расчёт ещё не заполнен':ready<meters.length?'Осталось внести показания':'Проверьте начисления и тарифы',fontSize:15,fontWeight:FontWeight.bold,maxLines:3),
    if(calc.paymentDeadline!=null)Caption('Срок оплаты: '+dateLabel(calc.paymentDeadline!)),
    if(!complete)Caption(meters.isEmpty?'Заполните начисления':ready.toString()+' из '+meters.length.toString()+' счётчиков заполнено'),
   ])),
  ]);
  final footer=ColoredBox(color:getColor(context,'lightDarkAccentHeavyLight'),child:Padding(
   padding:const EdgeInsets.fromLTRB(14,12,14,14),child:Column(children:[
    state,
    if(!complete)...[
     if(meters.isNotEmpty&&ready<meters.length)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:ClipRRect(borderRadius:BorderRadius.circular(50),child:LinearProgressIndicator(value:ready/meters.length,minHeight:8))),
     const SizedBox(height:8),Primary(ready==meters.length?'Открыть расчёт':'Внести показания',ready==meters.length?onDetails:onReadings,icon:ready==meters.length?Symbols.receipt_long_rounded:Symbols.edit_rounded),
    ],
   ]),
  ));
  return Padding(padding:const EdgeInsets.fromLTRB(13,0,13,13),child:ClipRRect(
   borderRadius:BorderRadius.circular(20),child:ColoredBox(color:background,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Padding(padding:const EdgeInsets.fromLTRB(6,4,6,0),child:month),const Divider(height:1),amount,footer,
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
  final values=[for(final p in months)ledger.periods[p]?.complete==true?ledger.periods[p]!.total:null];
  final known=values.whereType<int>().toList();
  final max=known.fold<int>(1,(a,b)=>a>b?a:b);
  final scheme=Theme.of(context).colorScheme;
  final before=values.length>=2?values[values.length-2]:null,now=values.last;
  final diff=before!=null&&now!=null?now-before:null;
  Widget bar(int? v)=>Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:6),child:Align(
   alignment:Alignment.bottomCenter,child:Container(height:v==null?0:(v/max*100).clamp(2.0,100.0).toDouble(),
    decoration:BoxDecoration(color:scheme.primary.withOpacity(.7),borderRadius:BorderRadius.circular(5))),
  )));
  return Padding(padding:const EdgeInsets.symmetric(horizontal:13,vertical:6),child:Tappable(
   borderRadius:18,color:getColor(context,'lightDarkAccentHeavyLight'),onTap:onTap,child:Padding(
    padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(children:[const Expanded(child:Caption('Квартплата за 6 месяцев')),if(diff!=null)Flexible(child:TextFont(text:(diff>0?'+':'')+money(diff),fontSize:14,fontWeight:FontWeight.bold,maxLines:1))]),
     if(diff!=null&&before!=null&&before>0)Caption((diff>0?'+':'')+(diff/before*100).toStringAsFixed(1).replaceAll('.',',')+'% к предыдущему месяцу'),
     const SizedBox(height:14),
     if(known.isEmpty)const Center(child:Padding(padding:EdgeInsets.all(14),child:Caption('Недостаточно завершённых расчётов')))
     else SizedBox(height:100,child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[for(final v in values)bar(v)])),
     const SizedBox(height:8),Row(children:[for(final p in months)Expanded(child:TextFont(text:shortMonths[int.parse(p.substring(5))-1],fontSize:11,textAlign:TextAlign.center,maxLines:1))]),
    ]),
   ),
  ));
 }
}
