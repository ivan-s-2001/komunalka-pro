// GPL-3.0. Utility adapter of Cashew PieChartDisplay/PieChartWrapper, 9cfbe50.
// Original reveal, radius, pastel sections, touch expansion and elastic animation.
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'compat.dart';
import 'pinWheelReveal.dart';
import 'categoryIcon.dart';
import 'textWidgets.dart';

class PieSlice {
 const PieSlice(this.id,this.name,this.value,this.color,this.icon);
 final String id,name;
 final double value;
 final Color color;
 final IconData icon;
}
class CashewPieGraph extends StatelessWidget{
 const CashewPieGraph({super.key,required this.data,required this.selected,required this.onSelect,required this.center});
 final List<PieSlice> data;
 final String? selected;
 final ValueChanged<String?> onSelect;
 final Widget center;
 @override Widget build(BuildContext context){
  final total=data.fold<double>(0,(sum,x)=>sum+x.value);
  final wide=enableDoubleColumn(context);
  final diameter=wide?300.0:200.0;
  return SizedBox(width:diameter+20,height:diameter+20,child:Stack(alignment:Alignment.center,children:[
   if(total<=0)Container(width:diameter,height:diameter,decoration:BoxDecoration(shape:BoxShape.circle,
    color:Theme.of(context).colorScheme.secondaryContainer.withOpacity(.3)))
   else SizedBox(width:diameter,height:diameter,child:PinWheelReveal(duration:const Duration(milliseconds:850),
    child:PieChart(PieChartData(startDegreeOffset:-45,sectionsSpace:0,centerSpaceRadius:0,
     borderData:FlBorderData(show:false),pieTouchData:PieTouchData(touchCallback:(event,response){
      final i=response?.touchedSection?.touchedSectionIndex;
      if(i==null||i<0||i>=data.length)return;
      if(event is FlTapDownEvent)onSelect(selected==data[i].id?null:data[i].id);
      if(event is FlLongPressMoveUpdate)onSelect(data[i].id);
     }),sections:[for(var i=0;i<data.length;i++)section(context,i,total,wide)]),
     swapAnimationDuration:const Duration(milliseconds:1300),swapAnimationCurve:const ElasticOutCurve(.6)))),
   IgnorePointer(child:Container(width:wide?130:105,height:wide?130:105,alignment:Alignment.center,
    decoration:BoxDecoration(shape:BoxShape.circle,color:Theme.of(context).scaffoldBackgroundColor),
    padding:const EdgeInsets.all(8),child:center)),
  ]));
 }
 PieChartSectionData section(BuildContext context,int i,double total,bool wide){
  final d=data[i],touch=d.id==selected,pct=d.value/total*100;
  final same=(i>0&&data[i-1].color==d.color)||(i+1<data.length&&data[i+1].color==d.color);
  final delta=same&&i%3==0 ? .2 : same&&i%3==1 ? .35 : 0.0;
  final color=dynamicPastel(context,d.color,amountLight:.3+delta,amountDark:.1+delta);
  return PieChartSectionData(color:color,value:d.value/total,title:'',radius:wide?(touch?146:136):(touch?106:100),
   badgePositionPercentageOffset:.98,titlePositionPercentageOffset:1.4,
   badgeWidget:AnimatedScale(duration:Duration(milliseconds:pct<5?700:1300),curve:pct<5?Curves.easeInOutCubicEmphasized:const ElasticOutCurve(.6),
    scale:pct<5&&!touch?0:touch?1.3:1,
    child:Container(decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:color,width:2.5)),
     child:CategoryIcon(icon:d.icon,color:d.color,size:23,sizePadding:16,borderRadius:24))));
 }
}
