// GPL-3.0. Settings sections use original Cashew SettingsContainer/Header.
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'cashew/settingsContainers.dart';
import 'cashew/pageFramework.dart';
import 'cashew/openContainerNavigation.dart';
import 'cashew/textWidgets.dart';
import 'cashew/tappable.dart';
import 'domain.dart';
import 'ui.dart';

const themeNames={'system':'Системная','light':'Светлая','dark':'Тёмная'};
const accentPalette=[0xff1b447a,0xff496a4c,0xff795395,0xffad6a39,0xffb64c65,0xff609add,0xff75858a,0xff58a4c2,0xff8e75ba];
class SettingsPage extends StatefulWidget{
 const SettingsPage({super.key,required this.ledger,required this.onChange,required this.onCycle,required this.onServices,required this.onBackup});
 final Ledger ledger;final VoidCallback onChange;final Future<void> Function(BuildContext) onCycle,onServices,onBackup;
 @override State<SettingsPage> createState()=>_SettingsPageState();
}
class _SettingsPageState extends State<SettingsPage>{
 Ledger get l=>widget.ledger;
 void change(){widget.onChange();if(mounted)setState((){});}
 @override Widget build(BuildContext context)=>Scaffold(body:CashewPage(title:'Настройки',backButton:true,allowDismiss:true,children:[
  const SettingsHeader(title:'Расчёты'),
  SettingsContainer(title:'Расчётный цикл',description:l.cycleDay.toString()+' число каждого месяца',icon:Symbols.calendar_month_rounded,onTap:()async{await widget.onCycle(context);if(mounted)setState((){});}),
  SettingsContainer(title:'Услуги и тарифы',description:'Счётчики, начисления и история тарифов',icon:Symbols.category_rounded,onTap:()async{await widget.onServices(context);if(mounted)setState((){});}),
  const SettingsHeader(title:'Тема'),
  SettingsContainer(title:'Оформление',description:themeNames[l.theme],icon:Symbols.dark_mode_rounded,onTap:()async{
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>AppearancePage(ledger:l,onChange:change)));
   if(mounted)setState((){});
  }),
  SettingsContainer(title:'Акцентный цвет',icon:Symbols.palette_rounded,afterWidget:Container(width:26,height:26,decoration:BoxDecoration(color:Color(l.accent),shape:BoxShape.circle)),
   onTap:()async{await chooseAccent(context,l,change);}),
  const SettingsHeader(title:'Интерфейс'),
  SettingsContainer(title:'Анимация сумм',description:'Плавное изменение числовых значений',icon:Symbols.animation_rounded,
   onTap:(){l.numberAnimation=!l.numberAnimation;change();},afterWidget:Switch(value:l.numberAnimation,onChanged:(v){l.numberAnimation=v;change();})),
  SettingsContainer(title:'Компактные заголовки',description:'Уменьшить заголовки страниц',icon:Symbols.title_rounded,
   onTap:(){l.compactHeaders=!l.compactHeaders;change();},afterWidget:Switch(value:l.compactHeaders,onChanged:(v){l.compactHeaders=v;change();})),
  SettingsContainer(title:'Вибрация при закрытии',description:'Тактильная обратная связь при жестах',icon:Symbols.vibration_rounded,
   onTap:(){l.closeHaptics=!l.closeHaptics;change();},afterWidget:Switch(value:l.closeHaptics,onChanged:(v){l.closeHaptics=v;change();})),
  const SettingsHeader(title:'Данные'),
  SettingsContainer(title:'Резервные копии',description:'Экспорт и восстановление JSON',icon:Symbols.backup_rounded,onTap:()=>widget.onBackup(context)),
  const SettingsHeader(title:'Приложение'),
  SettingsContainer(title:'О приложении',description:'Лицензии и версия',icon:Symbols.info_rounded,onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>Scaffold(
   body:CashewPage(title:'О приложении',backButton:true,allowDismiss:true,padding:const EdgeInsets.all(18),children:[
    const TextFont(text:'Квартплата',fontSize:25,fontWeight:FontWeight.bold),
    const Caption('Экспериментальная Flutter-версия · 0.1.0'),
    const SizedBox(height:20),const Caption('Использует компоненты Cashew — James Kokoska и участники проекта. GPL-3.0.'),
    const SizedBox(height:12),Primary('Лицензии библиотек',()=>showLicensePage(context:context,applicationName:'Квартплата',applicationVersion:'0.1.0')),
   ]))))),
 ]));
}
Future<void> chooseAccent(BuildContext context,Ledger l,VoidCallback onChange)async{
 final v=await cashewSheet<int>(context,'Акцентный цвет',(ctx)=>Wrap(spacing:12,runSpacing:12,children:[
  for(final color in accentPalette)Tappable(borderRadius:25,color:Color(color),onTap:()=>Navigator.pop(ctx,color),
   child:SizedBox(width:48,height:48,child:l.accent==color?const Icon(Symbols.check_rounded,color:Colors.white):null))
 ]));
 if(v!=null){l.accent=v;onChange();}
}
class AppearancePage extends StatefulWidget{
 const AppearancePage({super.key,required this.ledger,required this.onChange});
 final Ledger ledger;final VoidCallback onChange;
 @override State<AppearancePage> createState()=>_AppearancePageState();
}
class _AppearancePageState extends State<AppearancePage>{
 void change(){widget.onChange();if(mounted)setState((){});}
 @override Widget build(BuildContext context)=>Scaffold(body:CashewPage(title:'Оформление',backButton:true,allowDismiss:true,children:[
  const SettingsHeader(title:'Тема'),
  for(final entry in themeNames.entries)SettingsContainer(title:entry.value,icon:entry.key=='system'?Symbols.brightness_auto_rounded:entry.key=='light'?Symbols.light_mode_rounded:Symbols.dark_mode_rounded,
   onTap:(){widget.ledger.theme=entry.key;change();},afterWidget:Radio<String>(value:entry.key,groupValue:widget.ledger.theme,onChanged:(v){widget.ledger.theme=v!;change();})),
  const SettingsHeader(title:'Цвет'),
  SettingsContainer(title:'Акцентный цвет',icon:Symbols.palette_rounded,onTap:()=>chooseAccent(context,widget.ledger,change),
   afterWidget:Container(width:30,height:30,decoration:BoxDecoration(color:Color(widget.ledger.accent),shape:BoxShape.circle))),
  const SettingsHeader(title:'Предпросмотр'),
  Padding(padding:const EdgeInsets.all(18),child:Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:Theme.of(context).colorScheme.secondaryContainer,borderRadius:BorderRadius.circular(15)),
   child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Caption('Пример оформления'),const TextFont(text:'13 302,05 ₽',fontSize:29,fontWeight:FontWeight.bold),
    const SizedBox(height:12),Row(children:[const ServiceGlyph(icon:'electric_bolt',color:0xffe6ac37),const SizedBox(width:12),const Expanded(child:TextFont(text:'Электроэнергия',fontSize:17)),const TextFont(text:'762,30 ₽',fontSize:17,fontWeight:FontWeight.bold)]),
   ]))),
 ]));
}
