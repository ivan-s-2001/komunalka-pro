// GPL-3.0. UI composition uses vendored Cashew Flutter primitives.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:intl/intl.dart';
import 'cashew/compat.dart';
import 'cashew/animatedProgress.dart';
import 'cashew/settingsContainers.dart';
import 'cashew/categoryIcon.dart';
import 'cashew/monthSelector.dart';
import 'cashew/textInput.dart';
import 'cashew/openBottomSheet.dart';
import 'cashew/popupFramework.dart';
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
Color creditColor(BuildContext context)=>Theme.of(context).brightness==Brightness.light?const Color(0xff327849):const Color(0xff88c79a);
String serviceCountWord(int n)=>n%100>=11&&n%100<=14?'услуг':n%10==1?'услуга':n%10>=2&&n%10<=4?'услуги':'услуг';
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
 'category':Symbols.category_rounded,'receipt':Symbols.receipt_long_rounded,'more':Symbols.more_horiz_rounded,
 'intercom':Symbols.doorbell_rounded,'parking':Symbols.local_parking_rounded,'lift':Symbols.elevator_rounded,
};
IconData serviceIcon(String key)=>serviceIcons[key]??Symbols.category_rounded;

ThemeData cashewTheme(Color accent,Brightness b){
 final light=b==Brightness.light;
 // Cashew colors.dart getColorScheme / getLightTheme / getDarkTheme.
 final bg=light?Color.alphaBlend(accent.withOpacity(.025),const Color(0xfffafafa)):Color.alphaBlend(accent.withOpacity(.035),const Color(0xff151618));
 final scheme=ColorScheme.fromSeed(seedColor:accent,brightness:b,background:bg,surface:bg);
 final nav=light?Color.alphaBlend(accent.withOpacity(.035),const Color(0xfff4f4f5)):const Color(0xff202124);
 return ThemeData(useMaterial3:true,colorScheme:scheme,scaffoldBackgroundColor:bg,
   typography:Typography.material2014(),fontFamily:'Inter',fontFamilyFallback:const ['Roboto'],
   applyElevationOverlayColor:false,
   appBarTheme:AppBarTheme(backgroundColor:bg,surfaceTintColor:Colors.transparent,elevation:0,scrolledUnderElevation:0),
   splashColor:darkenPastel(lightenPastel(accent,amount:light ? .8 : .86),amount:light ? .2 : .1).withOpacity(light ? .5 : .2),
   floatingActionButtonTheme:FloatingActionButtonThemeData(backgroundColor:scheme.primaryContainer,foregroundColor:scheme.onPrimaryContainer,elevation:0,focusElevation:0,hoverElevation:0,highlightElevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16))),
   segmentedButtonTheme:SegmentedButtonThemeData(style:ButtonStyle(visualDensity:VisualDensity.standard,side:WidgetStatePropertyAll(BorderSide(color:scheme.outlineVariant)),shape:WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))),backgroundColor:WidgetStateProperty.resolveWith((states)=>states.contains(WidgetState.selected)?scheme.secondaryContainer:Colors.transparent))),
   navigationBarTheme:NavigationBarThemeData(height:68,backgroundColor:nav,surfaceTintColor:Colors.transparent,
     indicatorColor:light?lightenPastel(scheme.primary,amount:.6):darkenPastel(scheme.primary,amount:.6),
     labelTextStyle:WidgetStateProperty.resolveWith((states)=>TextStyle(fontSize:11.5,
       fontWeight:states.contains(WidgetState.selected)?FontWeight.bold:FontWeight.normal)),
     labelBehavior:NavigationDestinationLabelBehavior.alwaysShow),
   dividerTheme:DividerThemeData(color:light?const Color(0x0f000000):const Color(0x13ffffff)),
   inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:light?Color.alphaBlend(accent.withOpacity(.045),const Color(0xffeeeeef)):const Color(0xff282a2d),
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none),
      contentPadding:const EdgeInsetsDirectional.symmetric(horizontal:16,vertical:16)));
}
class LedgerSurface extends StatelessWidget{
 const LedgerSurface({super.key,required this.child,this.onTap,this.padding=const EdgeInsets.all(16),this.margin=const EdgeInsets.symmetric(horizontal:18)});
 final Widget child;
 final VoidCallback? onTap;
 final EdgeInsetsGeometry padding,margin;
 @override Widget build(BuildContext context){
  final theme=Theme.of(context);
  final color=theme.brightness==Brightness.light?Color.alphaBlend(theme.colorScheme.primary.withOpacity(.045),Colors.white):const Color(0xff222427);
  return Padding(padding:margin,child:Tappable(color:color,borderRadius:18,onTap:onTap,child:Padding(padding:padding,child:child)));
 }
}
class LedgerSummary extends StatelessWidget{
 const LedgerSummary({super.key,required this.amount,this.subtitle='',this.label='',this.trailing});
 final String amount,subtitle,label;
 final Widget? trailing;
 @override Widget build(BuildContext context)=>LedgerSurface(child:Row(children:[
  Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   if(label.isNotEmpty)...[Caption(label),const SizedBox(height:6)],
   TextFont(text:amount,fontSize:30,fontWeight:FontWeight.bold,autoSizeText:true,minFontSize:16,maxFontSize:30,maxLines:1),
   if(subtitle.isNotEmpty)...[const SizedBox(height:6),Caption(subtitle)],
  ])),
  if(trailing!=null)...[const SizedBox(width:12),trailing!],
 ]));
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
 @override Widget build(BuildContext context)=>CategoryIcon(icon:serviceIcon(icon),color:Color(color),size:size);
}
// Cashew CategoryEntry's 20/25 horizontal and 8 vertical spacing,
// 28px icon, 15px gap, title 17, amount 20 bold.
String calculationStatus(Calculation c)=>c.calculated?'':'Черновик';
String chargeSummary(Charge c){
 if(c.kind=='meter'||c.kind=='quantity')return c.usage==null?'Расход не указан':quantity(c.usage)+' '+c.unit;
 if(c.amount==null)return c.kind=='fixed'?'Сумма не задана':'Сумма не указана';
 return '';
}

/// One interaction and layout contract for amount-bearing rows.
class LedgerRow extends StatelessWidget{
 const LedgerRow({super.key,required this.leading,required this.title,required this.value,this.subtitle='',this.trailingSubtitle='',this.onTap,this.onLongPress,this.selected=false,this.compact=false,this.trailing,this.valueColor});
 final Widget leading;
 final Widget? trailing;
 final Color? valueColor;
 final String title,value,subtitle,trailingSubtitle;
 final VoidCallback? onTap,onLongPress;
 final bool selected,compact;
 @override Widget build(BuildContext context)=>Padding(
  padding:const EdgeInsets.symmetric(horizontal:10,vertical:2),child:Tappable(
   color:selected?Theme.of(context).colorScheme.secondaryContainer:Colors.transparent,
   borderRadius:12,onTap:onTap,onLongPress:onLongPress,
   child:Padding(padding:EdgeInsetsDirectional.fromSTEB(8,compact?4:10,8,compact?4:10),child:ConstrainedBox(constraints:const BoxConstraints(minHeight:40),child:Row(children:[
    leading,const SizedBox(width:12),
    Expanded(child:LayoutBuilder(builder:(ctx,constraints)=>Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
     Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      TextFont(text:title,fontSize:compact?15:16,maxLines:compact?1:3,fontWeight:FontWeight.w500),
      if(subtitle.isNotEmpty)...[const SizedBox(height:3),Caption(subtitle,size:12)],
     ])),
     const SizedBox(width:8),
     ConstrainedBox(constraints:BoxConstraints(maxWidth:constraints.maxWidth*.49),child:Column(crossAxisAlignment:CrossAxisAlignment.end,children:[
      TextFont(text:value,fontSize:compact?15:16,fontWeight:FontWeight.w600,textColor:valueColor,autoSizeText:true,minFontSize:10,maxFontSize:compact?15:16,maxLines:1,textAlign:TextAlign.end),
      if(trailingSubtitle.isNotEmpty)...[const SizedBox(height:3),TextFont(text:trailingSubtitle,fontSize:11,maxLines:2,textAlign:TextAlign.end,textColor:getColor(context,'textLight'))],
     ])),
    ]))),
    if(trailing!=null)...[const SizedBox(width:6),trailing!]else if(onTap!=null)...[const SizedBox(width:6),Icon(Symbols.chevron_right_rounded,size:18,color:Theme.of(context).colorScheme.onSurfaceVariant)],
   ])))));
}
class ChargeRow extends StatelessWidget{
 const ChargeRow({super.key,required this.line,required this.subtitle,required this.value,this.onTap,this.compact=false});
 final Charge line;
 final bool compact;final String subtitle,value;final VoidCallback? onTap;
 @override Widget build(BuildContext context)=>LedgerRow(leading:ServiceGlyph(icon:line.icon,color:line.color,size:compact?18:28),
  title:line.name,subtitle:subtitle,value:value,onTap:onTap,compact:compact);
}
class SectionTitle extends StatelessWidget{
 const SectionTitle(this.title,{super.key,this.action,this.icon=Symbols.edit_rounded,this.tooltip='Изменить',this.actions=const [],this.compact=false});
 final String title,tooltip;
 final List<Widget> actions;
 final bool compact;final VoidCallback? action;final IconData icon;
 @override Widget build(BuildContext context)=>Padding(padding:EdgeInsetsDirectional.fromSTEB(18,compact?2:16,12,compact?2:8),
  child:Row(children:[Expanded(child:TextFont(text:title,fontSize:19,fontWeight:FontWeight.w600,maxLines:2)),
   ...actions,if(action!=null)IconButton(icon:Icon(icon),tooltip:tooltip,onPressed:action)]));
}
// All utility menus use the extracted Cashew settings row, not a second style.
class SettingsRow extends StatelessWidget{
 const SettingsRow({super.key,required this.title,required this.icon,this.subtitle,this.value,this.onTap});
 final String title;final String? subtitle,value;final IconData icon;final VoidCallback? onTap;
 @override Widget build(BuildContext context)=>SettingsContainer(title:title,description:subtitle,icon:icon,
  onTap:onTap,enableBorderRadius:true,afterWidget:value==null&&onTap==null?null:ConstrainedBox(
   constraints:BoxConstraints(maxWidth:MediaQuery.sizeOf(context).width*.35),
   child:Row(mainAxisSize:MainAxisSize.min,children:[
    if(value!=null)Flexible(child:TextFont(text:value!,fontSize:14,maxLines:2,textAlign:TextAlign.end)),
    if(onTap!=null)const Icon(Symbols.chevron_right_rounded,size:22),
   ])));
}
class MonthStrip extends StatelessWidget{
 const MonthStrip({super.key,required this.period,required this.onSelect,required this.onCalendar});
 final String period;final ValueChanged<String> onSelect;final VoidCallback onCalendar;
 @override Widget build(BuildContext context)=>MonthSelector(period:period,onSelect:onSelect,onCalendar:onCalendar);
}
// Monthly overview follows Cashew BudgetContainer, not TransactionsAmountBox:
// clipped 20px surface, 15px inner rounding, 23/13 header padding,
// 24px title, CountNumber 700ms and original AnimatedProgress.
// No financial budget/limit or fictitious payment data is introduced.
class AmountBox extends StatelessWidget{
 const AmountBox({super.key,required this.calculation,required this.details,
  required this.onCalendar,required this.onPeriod});
 final Calculation calculation;final Widget details;
 final VoidCallback onCalendar;final ValueChanged<String> onPeriod;
 void change(int offset){
  try{final p=shiftPeriod(calculation.period,offset);if(p!='9999-12')onPeriod(p);}on FormatException{/* calendar boundary */}
 }
 @override Widget build(BuildContext context){
  final accent=Theme.of(context).colorScheme.primary;
  final base=getColor(context,'lightDarkAccentHeavyLight');
  final meters=calculation.lines.where((l)=>l.kind=='meter').toList();
  final ready=meters.where((l)=>l.usage!=null).length;
  final progress=meters.isEmpty?0.0:ready/meters.length*100;
  // Exact static branch of upstream AnimatedGooBackground. Native animated
  // PlasmaRenderer is not included in this pass.
  final header=dynamicPastel(context,accent.withOpacity(.8),amountLight:.6,amountDark:.3);
  return Padding(padding:const EdgeInsetsDirectional.fromSTEB(13,0,13,13),
   child:Container(decoration:BoxDecoration(boxShadow:boxShadowGeneral(context)),
    child:OpenContainerNavigation(openPage:details,borderRadius:20,closedColor:base,
     button:(open)=>Tappable(color:base,borderRadius:20,onTap:open,
      child:ClipRRect(borderRadius:BorderRadius.circular(15),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       ColoredBox(color:header,child:Padding(padding:const EdgeInsetsDirectional.fromSTEB(23,13,13,13),
        child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          TextFont(text:calculation.complete?'Итого за месяц':'Предварительный итог',fontSize:24,fontWeight:FontWeight.bold,maxLines:2),
          const SizedBox(height:4),
          if(calculation.total==null)const TextFont(text:'—',fontSize:24) else CountNumber(count:calculation.total!/100,decimals:2,
           duration:const Duration(milliseconds:700),initialCount:0,
           textBuilder:(n)=>TextFont(text:money((n*100).round()),fontSize:25,fontWeight:FontWeight.bold,
            maxLines:1,autoSizeText:true,minFontSize:12,maxFontSize:25)),
         ])),
         IconButton.filledTonal(tooltip:'Выбрать расчётный период',onPressed:onCalendar,icon:const Icon(Symbols.calendar_month_rounded,size:21)),
        ]))),
       Padding(padding:const EdgeInsetsDirectional.fromSTEB(8,8,8,4),child:Row(children:[
        IconButton(tooltip:'Предыдущий месяц',onPressed:()=>change(-1),icon:const Icon(Symbols.chevron_left_rounded)),
        Expanded(child:Tappable(borderRadius:10,color:Colors.transparent,onTap:onCalendar,child:Column(children:[
         TextFont(text:monthName(calculation.period),fontSize:16,fontWeight:FontWeight.bold,textAlign:TextAlign.center,maxLines:1),
         TextFont(text:dateLabel(calculation.start)+' — '+dateLabel(calculation.end),fontSize:11,maxLines:2,textAlign:TextAlign.center),
        ]))),
        IconButton(tooltip:'Следующий месяц',onPressed:()=>change(1),icon:const Icon(Symbols.chevron_right_rounded)),
       ])),
       if(meters.isNotEmpty)Padding(padding:const EdgeInsetsDirectional.fromSTEB(23,6,23,16),child:Column(children:[
        ClipRRect(borderRadius:BorderRadius.circular(50),child:SizedBox(height:19.2,child:Stack(alignment:AlignmentDirectional.centerStart,children:[
         Positioned.fill(child:ColoredBox(color:dynamicPastel(context,accent,amountLight:.9,amountDark:.8))),
         AnimatedProgress(percent:progress,large:false,color:accent,getPercentText:null,otherPercent:100),
         Center(child:TextFont(text:ready.toString()+' из '+meters.length.toString(),fontSize:13,fontWeight:FontWeight.bold,maxLines:1)),
        ]))),
        const SizedBox(height:6),
        Caption(ready==meters.length?'Показания внесены':'Внесено показаний',size:12),
       ])) else const SizedBox(height:10),
      ]))))));
 }
}
class CashewNav extends StatelessWidget{
 const CashewNav({super.key,required this.index,required this.onSelect});
 final int index;final ValueChanged<int> onSelect;
 @override Widget build(BuildContext context)=>Container(decoration:BoxDecoration(boxShadow:[BoxShadow(color:Colors.black.withOpacity(.08),blurRadius:6,offset:const Offset(0,-1))]),child:NavigationBar(animationDuration:const Duration(milliseconds:220),
  selectedIndex:index,onDestinationSelected:onSelect,destinations:const [
   NavigationDestination(icon:Icon(Symbols.home_rounded,size:25),label:'Главная',tooltip:''),
   NavigationDestination(icon:Icon(Symbols.receipt_long_rounded,size:25),label:'История',tooltip:''),
   NavigationDestination(icon:Icon(Symbols.category_rounded,size:25),label:'Расходы',tooltip:''),
   NavigationDestination(icon:Icon(Symbols.bar_chart_rounded,size:25),label:'Аналитика',tooltip:''),
   NavigationDestination(icon:Icon(Symbols.more_horiz_rounded,size:25),label:'Ещё',tooltip:'')]));
}
Future<T?> cashewSheet<T>(BuildContext context,String title,Widget Function(BuildContext) body,{String? subtitle}) async {
 return await openBottomSheet(context, Builder(builder:(sheetContext)=>PopupFramework(
  title:title,subtitle:subtitle,showCloseButton:true,
  child:body(sheetContext)))) as T?;
}
class NumericField extends StatelessWidget{
 const NumericField({super.key,required this.label,required this.value,required this.onChanged,this.error});
 final String label,value;final ValueChanged<String> onChanged;final String? error;
 @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Caption(label),const SizedBox(height:5),TextInput(labelText:'—',initialValue:value,padding:EdgeInsetsDirectional.zero,
    keyboardType:const TextInputType.numberWithOptions(decimal:true),textInputAction:TextInputAction.next,
    errorText:error,onChanged:onChanged,autocorrect:false)]);
}
class Primary extends StatelessWidget{
 const Primary(this.label,this.onTap,{super.key,this.icon,this.disabled=false});
 final String label;final VoidCallback onTap;final IconData? icon;final bool disabled;
 @override Widget build(BuildContext context)=>Button(label:label,onTap:onTap,icon:icon,disabled:disabled,expandedLayout:true,width:double.infinity);
}
