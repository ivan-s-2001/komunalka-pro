// GPL-3.0. Cashew SelectCategoryImage and SelectColor interaction, adapted
// to the existing Material Symbols service catalogue.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/compat.dart';
import 'cashew/tappable.dart';
import 'cashew/categoryIcon.dart';
import 'cashew/textInput.dart';
import 'ui.dart';

class ServiceIdentityEditor extends StatelessWidget{
 const ServiceIdentityEditor({super.key,required this.name,required this.icon,required this.color,required this.themeColor,required this.onName,required this.onIcon,required this.onColor,this.nameFocus});
 final String name,icon;
 final int color,themeColor;
 final ValueChanged<String> onName;
 final VoidCallback onIcon;
 final ValueChanged<int> onColor;
 final FocusNode? nameFocus;
 @override Widget build(BuildContext context)=>Column(children:[
  Padding(padding:const EdgeInsets.fromLTRB(18,4,18,8),child:Row(children:[
   AnimatedSwitcher(duration:const Duration(milliseconds:220),child:Tooltip(key:ValueKey('$icon-$color'),message:'Выбрать иконку',child:CategoryIcon(icon:serviceIcon(icon),color:Color(color),size:38,sizePadding:22,onTap:onIcon))),
   const SizedBox(width:16),
   Expanded(child:TextInput(labelText:'Название',initialValue:name,focusNode:nameFocus,padding:EdgeInsetsDirectional.zero,bubbly:false,fontSize:21,fontWeight:FontWeight.w600,onChanged:onName)),
  ])),
  ServiceColorStrip(color:color,themeColor:themeColor,icon:icon,onChanged:onColor),
 ]);
}
class ServiceIconPicker extends StatefulWidget {
 const ServiceIconPicker({super.key,required this.initial,required this.labels});
 final String initial;
 final Map<String,String> labels;
 @override State<ServiceIconPicker> createState()=>_ServiceIconPickerState();
}
class _ServiceIconPickerState extends State<ServiceIconPicker>{
 late String selected=widget.initial;
 String query='';
 Timer? timer;
 static const tags={'electric_bolt':'свет энергия электричество','shower':'гвс горячая вода душ','water_drop':'хвс холодная вода','waves':'канализация стоки','heat':'тепло батарея отопление','apartment':'жильё дом содержание','trash':'тко мусор отходы','intercom':'домофон вход звонок','key':'найм съём аренда','repair':'капремонт ремонт','wifi':'сеть интернет'};
 String norm(String v)=>v.trim().toLowerCase().replaceAll('ё','е');
 @override void dispose(){timer?.cancel();super.dispose();}
 void pick(String key){
  if(timer?.isActive==true)return;
  setState(()=>selected=key);
  timer=Timer(const Duration(milliseconds:70),(){if(mounted&&ModalRoute.of(context)?.isCurrent==true)Navigator.of(context).pop(key);});
 }
 Widget tile(BuildContext ctx,String key){
  return Padding(padding:const EdgeInsets.all(5),child:Tooltip(
   message:widget.labels[key]??key,
   child:Semantics(selected:selected==key,button:true,child:AnimatedContainer(
    duration:const Duration(milliseconds:250),width:55,height:55,
    decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(
     color:selected==key?Theme.of(ctx).colorScheme.primary.withOpacity(.8):Colors.transparent,width:2)),
    child:Tappable(borderRadius:500,color:Colors.transparent,onTap:()=>pick(key),
     child:Center(child:Icon(serviceIcon(key),size:34,color:Theme.of(ctx).colorScheme.onSurface))),
   )),
  ));
 }
 @override Widget build(BuildContext context){
  final keys=serviceIcons.keys.where((k)=>k!='more'&&norm((widget.labels[k]??k)+' '+k+' '+(tags[k]??'')).contains(norm(query))).toList();
  return Column(children:[
   TextInput(labelText:'Поиск',icon:Symbols.search_rounded,padding:EdgeInsetsDirectional.zero,onChanged:(v)=>setState(()=>query=v)),
   const SizedBox(height:5),
   if(keys.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Caption('Ничего не найдено'))
   else Center(child:Wrap(alignment:WrapAlignment.center,children:[for(final k in keys)tile(context,k)])),
  ]);
 }
}
const servicePalette=[0xff66bb6a,0xff26a69a,0xff26c6da,0xff42a5f5,0xff3f51b5,0xff7e57c2,0xffab47bc,0xffef5350,0xffffa726,0xffffee58,0xffff7043,0xff8d6e63,0xffbdbdbd,0xff78909c];
class ServiceColorStrip extends StatelessWidget{
 const ServiceColorStrip({super.key,required this.color,required this.themeColor,required this.icon,required this.onChanged});
 final int color,themeColor;
 final String icon;
 final ValueChanged<int> onChanged;
 Widget swatch(BuildContext ctx,int v,{bool theme=false}){
  final ring=color==v?dynamicPastel(ctx,Color(v),inverse:true,amountLight:.5,amountDark:.4):Colors.transparent;
  return Padding(padding:const EdgeInsets.all(5),child:Tooltip(
   message:theme?'Цвет темы':'#'+v.toRadixString(16).substring(2).toUpperCase(),
   child:Semantics(selected:color==v,button:true,child:AnimatedContainer(
    duration:const Duration(milliseconds:250),width:44,height:44,
    decoration:BoxDecoration(shape:BoxShape.circle,color:Color(v),border:Border.all(color:ring,width:3)),
    child:Tappable(color:Colors.transparent,borderRadius:500,onTap:()=>onChanged(v),
     child:theme?const Center(child:Icon(Symbols.palette_rounded,color:Colors.white)):const SizedBox.expand()),
   )),
  ));
 }
 Future<void> custom(BuildContext context)async{
  final result=await cashewSheet<int>(context,'Свой цвет',(_)=>CustomServiceColor(initial:color,icon:icon));
  if(result!=null&&context.mounted)onChanged(result);
 }
 @override Widget build(BuildContext context)=>SizedBox(height:54,child:ListView(
  scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),children:[
   swatch(context,themeColor,theme:true),
   if(color!=themeColor&&!servicePalette.contains(color))swatch(context,color),
   for(final v in servicePalette.where((v)=>v!=themeColor))swatch(context,v),
   Padding(padding:const EdgeInsets.all(5),child:Tooltip(message:'Свой цвет',child:Tappable(
    color:Theme.of(context).colorScheme.secondaryContainer,borderRadius:500,onTap:()=>custom(context),
    child:const SizedBox(width:44,height:44,child:Icon(Symbols.add_rounded)),
   ))),
  ],
 ));
}
class CustomServiceColor extends StatefulWidget{
 const CustomServiceColor({super.key,required this.initial,required this.icon});
 final int initial;
 final String icon;
 @override State<CustomServiceColor> createState()=>_CustomServiceColorState();
}
class _CustomServiceColorState extends State<CustomServiceColor>{
 late HSVColor hsv=HSVColor.fromColor(Color(widget.initial));
 @override Widget build(BuildContext context)=>Column(children:[
  CategoryIcon(icon:serviceIcon(widget.icon),color:hsv.toColor(),size:50,sizePadding:30),
  const Caption('Оттенок'),Slider(value:hsv.hue,max:360,onChanged:(v)=>setState(()=>hsv=hsv.withHue(v)),activeColor:HSVColor.fromAHSV(1,hsv.hue,1,1).toColor()),
  const Caption('Насыщенность'),Slider(value:hsv.saturation,onChanged:(v)=>setState(()=>hsv=hsv.withSaturation(v))),
  const Caption('Яркость'),Slider(value:hsv.value,onChanged:(v)=>setState(()=>hsv=hsv.withValue(v))),
  Caption('#'+hsv.toColor().toARGB32().toRadixString(16).substring(2).toUpperCase()),
  const SizedBox(height:12),Primary('Выбрать',()=>Navigator.of(context).pop(hsv.toColor().toARGB32())),
 ]);
}
