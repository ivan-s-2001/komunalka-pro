// GPL-3.0. Adapted from Cashew widgets/categoryIcon.dart, revision 9cfbe50.
// Original AnimatedContainer/Tappable hierarchy, dimensions and tint formulas.
// The local service model replaces TransactionCategory and bundled images.
import 'package:flutter/material.dart';
import 'compat.dart';
import 'tappable.dart';
import 'textWidgets.dart';

class CategoryIcon extends StatelessWidget {
 const CategoryIcon({super.key,required this.icon,required this.color,required this.size,
  this.name='',this.label=false,this.labelSize=10,this.margin=EdgeInsetsDirectional.zero,
  this.sizePadding=20,this.outline=false,this.noBackground=false,this.borderRadius=18,
  this.onTap,this.onLongPress,this.enableTooltip=false});
 final IconData icon;
 final Color color;
 final double size,labelSize,sizePadding,borderRadius;
 final String name;
 final bool label,outline,noBackground,enableTooltip;
 final EdgeInsetsDirectional margin;
 final VoidCallback? onTap,onLongPress;
 @override Widget build(BuildContext context){
  final child=Column(mainAxisSize:MainAxisSize.min,children:[
   AnimatedContainer(duration:const Duration(milliseconds:250),margin:margin,
    height:size+sizePadding,width:size+sizePadding,
    decoration:BoxDecoration(border:Border.all(color:outline?dynamicPastel(context,color,
       amountLight:.5,amountDark:.4,inverse:true):Colors.transparent,width:outline?3:0),
     borderRadius:BorderRadiusDirectional.circular(borderRadius)),
    child:Tappable(color:noBackground?Colors.transparent:dynamicPastel(context,color,amountLight:.55,amountDark:.35),
     borderRadius:borderRadius-3,onTap:onTap,onLongPress:onLongPress,
     child:Center(child:Icon(icon,size:size,color:dynamicPastel(context,color,amountLight:.4,amountDark:.6,inverse:true))))),
   if(label)Container(margin:const EdgeInsetsDirectional.only(top:3),width:60,
    child:TextFont(text:name,textAlign:TextAlign.center,fontSize:labelSize,maxLines:1)),
  ]);
  return enableTooltip&&name.isNotEmpty?Tooltip(message:name,waitDuration:const Duration(milliseconds:100),
    triggerMode:TooltipTriggerMode.manual,child:child):child;
 }
}
