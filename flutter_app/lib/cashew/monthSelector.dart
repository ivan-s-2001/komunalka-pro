// GPL-3.0. MonthSelector adapted from Cashew revision 9cfbe50.
// Original 100x50 items, label transitions, baseline and selection indicator.
// A finite lazy list replaces the transaction database and infinite scroll.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'compat.dart';
import 'tappable.dart';
import 'textWidgets.dart';
import 'animatedScaleOpacity.dart';
import '../domain.dart';

class MonthSelector extends StatefulWidget {
 const MonthSelector({super.key,required this.period,required this.onSelect,required this.onCalendar});
 final String period;
 final ValueChanged<String> onSelect;
 final VoidCallback onCalendar;
 @override State<MonthSelector> createState()=>_MonthSelectorState();
}
class _MonthSelectorState extends State<MonthSelector>{
 static const width=100.0;
 static const count=(9999-1900+1)*12-1;
 static const names=['Январь','Февраль','Март','Апрель','Май','Июнь','Июль','Август','Сентябрь','Октябрь','Ноябрь','Декабрь'];
 int index(String p)=>(int.parse(p.substring(0,4))-1900)*12+int.parse(p.substring(5))-1;
 String at(int i)=>(1900+i~/12).toString()+'-'+(i%12+1).toString().padLeft(2,'0');
 late final ScrollController scroll=ScrollController(initialScrollOffset:index(widget.period)*width);
 bool away=false;
 @override void initState(){super.initState();scroll.addListener(track);}
 void track(){
  if(!scroll.hasClients||!mounted)return;
  final a=(scroll.offset-index(widget.period)*width).abs()>200;
  if(a!=away)setState(()=>away=a);
 }
 void center({bool animate=true}){
  if(!mounted||!scroll.hasClients)return;
  final target=(index(widget.period)*width).clamp(0.0,scroll.position.maxScrollExtent).toDouble();
  if(animate){scroll.animateTo(target,duration:const Duration(milliseconds:700),curve:Curves.easeOutQuart);}
  else{scroll.jumpTo(target);}
 }
 @override void didUpdateWidget(covariant MonthSelector old){
  super.didUpdateWidget(old);
  if(old.period!=widget.period){WidgetsBinding.instance.addPostFrameCallback((_)=>center(animate:(index(old.period)-index(widget.period)).abs()<12));}
 }
 @override void dispose(){scroll.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Column(children:[
  SizedBox(height:50,child:LayoutBuilder(builder:(context,constraints){
   final side=((constraints.maxWidth-width)/2).clamp(0.0,double.infinity).toDouble();
   final lineColor=dynamicPastel(context,Theme.of(context).colorScheme.secondaryContainer,amountDark:.5,amountLight:0);
   return Stack(children:[
    ListView.builder(controller:scroll,scrollDirection:Axis.horizontal,itemExtent:width,padding:EdgeInsets.symmetric(horizontal:side),
     itemCount:count,itemBuilder:(context,i){
      final p=at(i),selected=p==widget.period,current=p==duePeriod();
      final color=getColor(context,selected?'black':'textLight');
      return Stack(children:[
       SizedBox(height:50,width:width,child:Tappable(borderRadius:10,color:Colors.transparent,onTap:()=>widget.onSelect(p),
        child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
         AnimatedSwitcher(duration:const Duration(milliseconds:300),child:TextFont(key:ValueKey(selected),text:names[i%12],
          fontSize:14,fontWeight:current?FontWeight.bold:FontWeight.normal,textColor:color,maxLines:1,textAlign:TextAlign.center)),
         if(p.substring(0,4)!=duePeriod().substring(0,4))AnimatedSwitcher(duration:const Duration(milliseconds:300),
          child:TextFont(key:ValueKey(selected),text:p.substring(0,4),fontSize:9,textColor:color)),
        ]))),
       if(current&&!selected)Align(alignment:Alignment.bottomCenter,child:Container(width:75,height:3.5,
        decoration:BoxDecoration(color:lineColor,borderRadius:const BorderRadius.vertical(top:Radius.circular(40))))),
       Align(alignment:Alignment.bottomCenter,child:Container(height:2,color:lineColor)),
       Align(alignment:Alignment.bottomCenter,child:AnimatedScaleOpacity(animateIn:selected,duration:const Duration(milliseconds:500),
        durationOpacity:const Duration(milliseconds:300),curve:selected?Curves.decelerate:Curves.easeOutQuart,
        child:Container(width:width,height:4,decoration:BoxDecoration(color:getColor(context,'black'),
         borderRadius:const BorderRadius.vertical(top:Radius.circular(40)))))),
      ]);
     }),
    if(away)Positioned(right:2,top:8,bottom:8,child:Tappable(borderRadius:10,color:Theme.of(context).colorScheme.primary,
     onTap:(){widget.onSelect(duePeriod());if(widget.period==duePeriod())center();},
     child:SizedBox(width:44,child:Icon(Symbols.today_rounded,color:Theme.of(context).colorScheme.onPrimary)))),
   ]);
  })),
  Tappable(borderRadius:10,color:Colors.transparent,onTap:widget.onCalendar,child:Padding(padding:const EdgeInsets.symmetric(vertical:6,horizontal:12),
   child:Row(mainAxisSize:MainAxisSize.min,children:[TextFont(text:names[int.parse(widget.period.substring(5))-1]+' '+widget.period.substring(0,4),
    fontSize:13,textColor:getColor(context,'textLight')),const SizedBox(width:6),const Icon(Symbols.calendar_month_rounded,size:18)]))),
 ]);
}
