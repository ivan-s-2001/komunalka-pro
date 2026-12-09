// GPL-3.0. UI composition uses vendored Cashew Flutter primitives.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:intl/intl.dart';
import 'cashew/compat.dart';
import 'cashew/textWidgets.dart';
import 'cashew/tappable.dart';
import 'cashew/button.dart';
import 'cashew/countNumber.dart';
import 'cashew/openContainerNavigation.dart';
import 'domain.dart';

const monthNames=['Январь','Февраль','Март','Апрель','Май','Июнь','Июль','Август','Сентябрь','Октябрь','Ноябрь','Декабрь'];
const shortMonths=['Янв','Фев','Мар','Апр','Май','Июн','Июл','Авг','Сен','Окт','Ноя','Дек'];
String monthName(String p)=>monthNames[int.parse(p.substring(5))-1]+' '+p.substring(0,4);
String dateLabel(DateTime d)=>d.day.toString().padLeft(2,'0')+'.'+d.month.toString().padLeft(2,'0')+'.'+d.year.toString();
String money(int? kopecks)=>kopecks==null?'—':NumberFormat('#,##0.00','ru_RU').format(kopecks/100)+' ₽';
String quantity(int? milli)=>milli==null?'—':NumberFormat('#,##0.###','ru_RU').format(milli/1000);
String rateLabel(Charge c)=>c.rate.isEmpty?'Тариф не задан':c.rate.replaceAll('.',',')+' ₽ / '+c.unit;

const serviceIcons=<String,IconData>{
 'key':Symbols.key_rounded,'electric_bolt':Symbols.electric_bolt_rounded,
 'shower':Symbols.shower_rounded,'water_drop':Symbols.water_drop_rounded,
 'waves':Symbols.waves_rounded,'gas':Symbols.local_fire_department_rounded,
 'heat':Symbols.device_thermostat_rounded,'trash':Symbols.delete_rounded,
 'apartment':Symbols.apartment_rounded,'repair':Symbols.construction_rounded,
 'wifi':Symbols.wifi_rounded,'tv':Symbols.tv_rounded,'phone':Symbols.call_rounded,
 'door':Symbols.door_front_door_rounded,'security':Symbols.shield_rounded,
 'car':Symbols.directions_car_rounded,'garage':Symbols.garage_rounded,
 'cleaning':Symbols.cleaning_services_rounded,'person':Symbols.person_rounded,
 'category':Symbols.category_rounded,'receipt':Symbols.receipt_long_rounded,
};
IconData serviceIcon(String key)=>serviceIcons[key]??Symbols.category_rounded;

ThemeData cashewTheme(Color accent,Brightness b){
 final light=b==Brightness.light;
 // Cashew colors.dart getColorScheme / getLightTheme / getDarkTheme.
 final bg=light?lightenPastel(accent,amount:.91):darkenPastel(accent,amount:.92);
 final scheme=ColorScheme.fromSeed(seedColor:accent,brightness:b,background:bg);
 final nav=light?lightenPastel(scheme.secondaryContainer,amount:.4):darkenPastel(scheme.secondaryContainer,amount:.45);
 return ThemeData(useMaterial3:true,colorScheme:scheme,scaffoldBackgroundColor:bg,
   typography:Typography.material2014(),fontFamily:'Roboto',fontFamilyFallback:const ['Inter'],
   applyElevationOverlayColor:false,
   appBarTheme:AppBarTheme(backgroundColor:bg,surfaceTintColor:Colors.transparent,elevation:0,scrolledUnderElevation:0),
   splashColor:darkenPastel(lightenPastel(accent,amount:light ? .8 : .86),amount:light ? .2 : .1).withOpacity(light ? .5 : .2),
   navigationBarTheme:NavigationBarThemeData(backgroundColor:nav,surfaceTintColor:Colors.transparent,
     indicatorColor:light?lightenPastel(scheme.primary,amount:.6):darkenPastel(scheme.primary,amount:.6),
     labelTextStyle:WidgetStateProperty.resolveWith((states)=>TextStyle(fontSize:13,
       fontWeight:states.contains(WidgetState.selected)?FontWeight.bold:FontWeight.normal)),
     labelBehavior:NavigationDestinationLabelBehavior.alwaysShow),
   dividerTheme:DividerThemeData(color:light?const Color(0x0f000000):const Color(0x13ffffff)),
   inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:light?lightenPastel(accent,amount:.94):darkenPastel(accent,amount:.8),
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(10),borderSide:BorderSide.none),
      contentPadding:const EdgeInsetsDirectional.fromSTEB(18,18,17,15)));
}
class Caption extends StatelessWidget{
 const Caption(this.text,{super.key,this.size=13});
 final String text;final double size;
 @override Widget build(BuildContext context)=>TextFont(text:text,fontSize:size,textColor:getColor(context,'textLight'),maxLines:3);
}
// CategoryIcon.dart: 250ms animated container, size + 20, radius 18.
// The database/image layer is replaced by the one Material Symbols package.
class ServiceGlyph extends StatelessWidget{
 const ServiceGlyph({required this.icon,required this.color,this.size=24,super.key});
 final String icon;final int color;final double size;
 @override Widget build(BuildContext context){
  final c=Color(color);
  return AnimatedContainer(duration:const Duration(milliseconds:250),
   height:size+20,width:size+20,
   decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),
    color:dynamicPastel(context,c,amountLight:.55,amountDark:.35)),
   child:Center(child:Icon(serviceIcon(icon),size:size,color:dynamicPastel(context,c,amountLight:.4,amountDark:.6,inverse:true))));
 }
}
// Cashew CategoryEntry's 20/25 horizontal and 8 vertical spacing,
// 28px icon, 15px gap, title 17, amount 20 bold.
class ChargeRow extends StatelessWidget{
 const ChargeRow({super.key,required this.line,required this.subtitle,required this.value,this.onTap});
 final Charge line;final String subtitle,value;final VoidCallback? onTap;
 @override Widget build(BuildContext context)=>Tappable(color:Colors.transparent,borderRadius:12,onTap:onTap,
  child:Padding(padding:const EdgeInsetsDirectional.fromSTEB(20,8,25,8),
   child:Row(children:[ServiceGlyph(icon:line.icon,color:line.color,size:28),const SizedBox(width:15),
    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      TextFont(text:line.name,fontSize:17,maxLines:2),Caption(subtitle,size:13)])),
    const SizedBox(width:10),Flexible(child:TextFont(text:value,fontSize:20,fontWeight:FontWeight.bold,
      autoSizeText:true,minFontSize:12,maxFontSize:20,maxLines:1,textAlign:TextAlign.end))])));
}
class SectionTitle extends StatelessWidget{
 const SectionTitle(this.title,{super.key,this.action,this.icon=Symbols.edit_rounded,this.tooltip='Изменить'});
 final String title,tooltip;final VoidCallback? action;final IconData icon;
 @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsetsDirectional.fromSTEB(18,16,12,4),
  child:Row(children:[Expanded(child:TextFont(text:title,fontSize:21,fontWeight:FontWeight.bold,maxLines:2)),
   if(action!=null)IconButton(icon:Icon(icon),tooltip:tooltip,onPressed:action)]));
}
class SettingsRow extends StatelessWidget{
 const SettingsRow({super.key,required this.title,required this.icon,this.subtitle,this.value,this.onTap});
 final String title;final String? subtitle,value;final IconData icon;final VoidCallback? onTap;
 @override Widget build(BuildContext context)=>Tappable(color:Colors.transparent,borderRadius:15,onTap:onTap,
  child:Padding(padding:const EdgeInsetsDirectional.symmetric(horizontal:18,vertical:11),
   child:Row(children:[Icon(icon,size:30,color:Theme.of(context).colorScheme.secondary),const SizedBox(width:16),
    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[TextFont(text:title,fontSize:17,maxLines:2),
     if(subtitle!=null)Caption(subtitle!)])),if(value!=null)Flexible(child:TextFont(text:value!,fontSize:14,maxLines:2)),
    if(onTap!=null)const Icon(Symbols.chevron_right_rounded,size:22)])));
}
class MonthStrip extends StatelessWidget{
 const MonthStrip({super.key,required this.period,required this.onSelect,required this.onCalendar});
 final String period;final ValueChanged<String> onSelect;final VoidCallback onCalendar;
 bool canShift(int delta){try{return shiftPeriod(period,delta)!='9999-12';}catch(_){return false;}}
 @override Widget build(BuildContext context)=>Column(children:[
   SizedBox(height:50,child:Row(children:[for(var offset=-2;offset<=2;offset++)
    if(canShift(offset)) Expanded(child:Tappable(color:Colors.transparent,borderRadius:10,onTap:()=>onSelect(shiftPeriod(period,offset)),
     child:Column(mainAxisAlignment:MainAxisAlignment.end,children:[
       TextFont(text:shortMonths[int.parse(shiftPeriod(period,offset).substring(5))-1],fontSize:14,
        fontWeight:offset==0?FontWeight.bold:FontWeight.normal,textColor:offset==0?null:getColor(context,'textLight')),
       TextFont(text:shiftPeriod(period,offset).substring(0,4),fontSize:9,textColor:offset==0?null:getColor(context,'textLight')),
       const SizedBox(height:6),
       AnimatedContainer(duration:const Duration(milliseconds:300),curve:Curves.easeOutQuart,
        width:offset==0?46:0,height:4,decoration:BoxDecoration(color:Theme.of(context).colorScheme.primary,
         borderRadius:const BorderRadius.vertical(top:Radius.circular(5))))])))])),
   Tappable(color:Colors.transparent,borderRadius:10,onTap:onCalendar,
    child:Padding(padding:const EdgeInsets.symmetric(vertical:6,horizontal:12),child:Row(mainAxisSize:MainAxisSize.min,children:[
     Caption(monthName(period)),const SizedBox(width:6),const Icon(Symbols.calendar_month_rounded,size:18)])))]);
}
class AmountBox extends StatelessWidget{
 const AmountBox({super.key,required this.calculation,required this.details});
 final Calculation calculation;final Widget details;
 @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(horizontal:13,vertical:4),
  child:OpenContainerNavigation(openPage:details,borderRadius:15,closedColor:getColor(context,'lightDarkAccentHeavyLight'),
   button:(open)=>Tappable(color:getColor(context,'lightDarkAccentHeavyLight'),borderRadius:15,onTap:open,
    child:Padding(padding:const EdgeInsetsDirectional.symmetric(horizontal:15,vertical:17),
     child:Column(children:[
       TextFont(text:calculation.complete?'Итого за месяц':'Предварительный итог',fontSize:18,fontWeight:FontWeight.bold,textAlign:TextAlign.center),
       const SizedBox(height:6),
       if(calculation.total==null)const TextFont(text:'—',fontSize:21) else CountNumber(count:calculation.total!/100,decimals:2,
        textBuilder:(n)=>TextFont(text:money((n*100).round()),fontSize:21,fontWeight:FontWeight.bold,
          maxLines:1,autoSizeText:true,minFontSize:10,maxFontSize:21,textAlign:TextAlign.center)),
       const SizedBox(height:6),Caption(dateLabel(calculation.start)+' — '+dateLabel(calculation.end)),
     ])))));
}
class CashewNav extends StatelessWidget{
 const CashewNav({super.key,required this.index,required this.onSelect});
 final int index;final ValueChanged<int> onSelect;
 @override Widget build(BuildContext context)=>NavigationBar(animationDuration:const Duration(milliseconds:1000),
  selectedIndex:index,onDestinationSelected:onSelect,destinations:const [
   NavigationDestination(icon:Icon(Symbols.calculate_rounded),label:'Расчёт'),
   NavigationDestination(icon:Icon(Symbols.history_rounded),label:'История'),
   NavigationDestination(icon:Icon(Symbols.bar_chart_rounded),label:'Статистика')]);
}
Future<T?> cashewSheet<T>(BuildContext context,String title,Widget Function(BuildContext) body,{String? subtitle}){
 final bg=dynamicPastel(context,Theme.of(context).colorScheme.secondaryContainer,amountDark:.3,amountLight:.6);
 return showModalBottomSheet<T>(context:context,isScrollControlled:true,useSafeArea:true,showDragHandle:true,
   backgroundColor:bg,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(20))),
   sheetAnimationStyle:const AnimationStyle(duration:Duration(milliseconds:300),reverseDuration:Duration(milliseconds:300)),
   builder:(ctx)=>Padding(padding:EdgeInsets.only(bottom:MediaQuery.viewInsetsOf(ctx).bottom),
    child:SafeArea(top:false,child:ConstrainedBox(constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(ctx).height*.88),
     child:SingleChildScrollView(padding:const EdgeInsetsDirectional.fromSTEB(18,0,18,18),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
       Row(children:[Expanded(child:TextFont(text:title,fontSize:title.length>16?23:29,fontWeight:FontWeight.bold,maxLines:2)),
        IconButton(onPressed:()=>Navigator.pop(ctx),icon:const Icon(Symbols.close_rounded),tooltip:'Закрыть')]),
       if(subtitle!=null)Caption(subtitle),const SizedBox(height:14),body(ctx)]))))));
}
class NumericField extends StatelessWidget{
 const NumericField({super.key,required this.label,required this.value,required this.onChanged,this.error});
 final String label,value;final ValueChanged<String> onChanged;final String? error;
 @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Caption(label),const SizedBox(height:5),TextFormField(initialValue:value,
    keyboardType:const TextInputType.numberWithOptions(decimal:true),textInputAction:TextInputAction.next,
    decoration:InputDecoration(hintText:'—',errorText:error),onChanged:onChanged)]);
}
class Primary extends StatelessWidget{
 const Primary(this.label,this.onTap,{super.key,this.icon,this.disabled=false});
 final String label;final VoidCallback onTap;final IconData? icon;final bool disabled;
 @override Widget build(BuildContext context)=>Button(label:label,onTap:onTap,icon:icon,disabled:disabled,expandedLayout:true,width:double.infinity);
}
