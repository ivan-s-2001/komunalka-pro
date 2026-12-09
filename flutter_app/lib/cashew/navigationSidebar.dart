// GPL-3.0. Utility adapter of NavigationSidebarButton in Cashew 9cfbe50.
// Fixed collapsed sidebar: original horizontal margins, 250ms selected-state
// animation, tonal selection, 13px vertical padding and platform corner radius.
// Wallet shortcuts, clock and account controls intentionally omitted.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'compat.dart';
import 'tappable.dart';

class UtilitySidebar extends StatelessWidget {
 const UtilitySidebar({super.key,required this.index,required this.onSelect});
 final int index;
 final ValueChanged<int> onSelect;
 static const labels=['Главная','История','Расходы','Аналитика','Ещё'];
 static const icons=[Symbols.home_rounded,Symbols.receipt_long_rounded,Symbols.category_rounded,Symbols.bar_chart_rounded,Symbols.more_horiz_rounded];
 @override Widget build(BuildContext context){
  final scheme=Theme.of(context).colorScheme;
  final bg=Theme.of(context).brightness==Brightness.light
    ?lightenPastel(scheme.secondaryContainer,amount:.4)
    :darkenPastel(scheme.secondaryContainer,amount:.45);
  return Container(width:getWidthNavigationSidebar(context),color:bg,child:SafeArea(
   top:true,bottom:true,right:false,left:false,child:Column(children:[
    const SizedBox(height:12),
    for(int i=0;i<labels.length;i++)Padding(
     padding:const EdgeInsetsDirectional.symmetric(horizontal:5,vertical:1),
     child:Tooltip(message:labels[i],child:Semantics(label:labels[i],selected:index==i,button:true,
      child:AnimatedSwitcher(duration:const Duration(milliseconds:250),
       child:Tappable(key:ValueKey(index==i),borderRadius:getPlatform()==PlatformOS.isIOS?10:50,
        color:index==i?scheme.secondaryContainer:Colors.transparent,onTap:()=>onSelect(i),
        child:Padding(padding:const EdgeInsets.symmetric(vertical:13),child:Row(mainAxisAlignment:MainAxisAlignment.center,
         children:[Icon(icons[i],size:25,color:index==i?scheme.onSecondaryContainer:scheme.secondary)]))))))),
   ])));
 }
}
