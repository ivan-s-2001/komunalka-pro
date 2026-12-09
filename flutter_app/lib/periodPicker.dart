// GPL-3.0. One utility period picker shared by history and calculation.
// Uses Cashew popup framework, tappable controls and typography.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/tappable.dart';
import 'cashew/textWidgets.dart';
import 'domain.dart';
import 'ui.dart';

Future<String?> pickPeriod(BuildContext context,String period,{Iterable<String> saved=const []}){
 int year=int.parse(period.substring(0,4));
 final keys=saved.where((p)=>validPeriod(p)&&p!='9999-12').toSet().toList()..sort((a,b)=>b.compareTo(a));
 return cashewSheet<String>(context,'Расчётный период',(ctx)=>StatefulBuilder(builder:(ctx,local)=>Column(children:[
  Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
   IconButton(tooltip:'Предыдущий год',onPressed:year>1900?()=>local(()=>year--):null,icon:const Icon(Symbols.chevron_left_rounded)),
   TextFont(text:year.toString(),fontSize:23,fontWeight:FontWeight.bold),
   IconButton(tooltip:'Следующий год',onPressed:year<9999?()=>local(()=>year++):null,icon:const Icon(Symbols.chevron_right_rounded))]),
  GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:3,childAspectRatio:2.1,children:[
   for(int i=1;i<=12;i++)if(year!=9999||i!=12)Padding(padding:const EdgeInsets.all(4),child:Tappable(borderRadius:12,
    color:periodOf(DateTime(year,i))==period?Theme.of(ctx).colorScheme.secondaryContainer:Colors.transparent,
    onTap:()=>Navigator.pop(ctx,periodOf(DateTime(year,i))),child:Center(child:TextFont(text:shortMonths[i-1],fontSize:15))))]),
  if(keys.isNotEmpty)...[const Divider(),const TextFont(text:'Сохранённые месяцы',fontSize:17,fontWeight:FontWeight.bold),
   for(final p in keys)SettingsRow(title:monthName(p),icon:Symbols.calendar_month_rounded,onTap:()=>Navigator.pop(ctx,p))],
 ])));
}
