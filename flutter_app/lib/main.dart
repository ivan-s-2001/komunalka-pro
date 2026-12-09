// GPL-3.0. Native Flutter vertical slice, using Cashew-derived widgets.
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'cashew/compat.dart';
import 'cashew/pageFramework.dart';
import 'cashew/fadeIndexedStack.dart';
import 'cashew/textWidgets.dart';
import 'cashew/animatedExpanded.dart';
import 'cashew/tappable.dart';
import 'domain.dart';
import 'ui.dart';

const storageKey='komunalka_flutter_ledger_v3';
Future<void> main() async {
 WidgetsFlutterBinding.ensureInitialized();
 try{
  final prefs=await SharedPreferences.getInstance(), raw=prefs.getString(storageKey);
  final l=raw==null?Ledger.empty():Ledger.decode(raw);
  runApp(Komunalka(ledger:l,prefs:prefs));
 }catch(e){runApp(MaterialApp(home:Scaffold(body:SafeArea(child:Center(child:Padding(
  padding:const EdgeInsets.all(24),child:Text('Не удалось открыть данные. Они не были перезаписаны.\n'+e.toString())))))));}
}
class Komunalka extends StatefulWidget{
 const Komunalka({super.key,required this.ledger,this.prefs});
 final Ledger ledger;final SharedPreferences? prefs;
 @override State<Komunalka> createState()=>_KomunalkaState();
}
class _KomunalkaState extends State<Komunalka>{
 late Ledger ledger=widget.ledger;
 late String period=duePeriod();
 int tab=0;bool unlocked=false,storageError=false;
 Future<void> writes=Future<void>.value();
 late Calculation calc=ledger.open(period);
 final messenger=GlobalKey<ScaffoldMessengerState>();
 final navigator=GlobalKey<NavigatorState>();
 BuildContext get routeContext=>navigator.currentState!.overlay!.context;
 bool get editable=>period==duePeriod()||unlocked;
 void message(String text)=>messenger.currentState?.showSnackBar(SnackBar(content:TextFont(text:text,fontSize:15,textColor:Theme.of(routeContext).colorScheme.onInverseSurface)));
 void save(){
  final snapshot=ledger.encode();
  writes=writes.then((_)async{
   try{
    if(widget.prefs!=null&&!(await widget.prefs!.setString(storageKey,snapshot)))throw StateError('Запись не выполнена');
    if(mounted&&storageError)setState(()=>storageError=false);
   }catch(e){if(mounted){setState(()=>storageError=true);message('Ошибка сохранения. Сделайте резервную копию.');}}
  });
 }
 void update(VoidCallback f){setState(f);save();}
 void selectPeriod(String p){if(!validPeriod(p)||p=='9999-12')return;setState((){period=p;calc=ledger.open(p);unlocked=false;tab=0;});}
 @override Widget build(BuildContext context){
  appStateSettings['accentColor']=ledger.accent;
  final seed=Color(ledger.accent);
  return MaterialApp(debugShowCheckedModeBanner:false,title:'Квартплата',
   navigatorKey:navigator,scaffoldMessengerKey:messenger,
   theme:cashewTheme(seed,Brightness.light),darkTheme:cashewTheme(seed,Brightness.dark),
   themeMode:ledger.theme=='dark'?ThemeMode.dark:ledger.theme=='light'?ThemeMode.light:ThemeMode.system,
   home:Builder(builder:(ctx){
    final wide=getWidthNavigationSidebar(ctx)>0;
    final content=FadeIndexedStack(index:tab,duration:kIsWeb?const Duration(milliseconds:300):Duration.zero,
     children:[home(ctx),history(ctx),statistics(ctx)]);
    return PopScope(canPop:tab==0,onPopInvokedWithResult:(didPop,_) {
     if(!didPop&&tab!=0)setState(()=>tab=0);
    },child:Scaffold(
     bottomNavigationBar:wide?null:CashewNav(index:tab,onSelect:(v)=>setState(()=>tab=v)),
     body:SafeArea(top:false,child:Row(children:[
      if(wide)NavigationRail(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),
       labelType:NavigationRailLabelType.all,destinations:const [
        NavigationRailDestination(icon:Icon(Symbols.calculate_rounded),label:Text('Расчёт')),
        NavigationRailDestination(icon:Icon(Symbols.history_rounded),label:Text('История')),
        NavigationRailDestination(icon:Icon(Symbols.bar_chart_rounded),label:Text('Статистика'))]),
      Expanded(child:Column(children:[
       if(storageError)const Padding(padding:EdgeInsets.all(12),child:Text('Ошибка сохранения. Экспортируйте резервную копию.')),
       Expanded(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),child:content)))]))
     ]))));
   }));
 }
 List<Widget> pageActions(BuildContext ctx)=>[IconButton(onPressed:()=>menu(ctx),icon:const Icon(Symbols.more_vert_rounded),tooltip:'Меню')];
 Widget home(BuildContext ctx){
  final meters=calc.lines.where((x)=>x.kind=='meter').toList(),ready=meters.where((x)=>x.usage!=null).length;
  return CashewPage(key:const PageStorageKey('home'),title:'Квартплата',actions:pageActions(ctx),children:[
   MonthStrip(period:period,onSelect:selectPeriod,onCalendar:()=>monthPicker(ctx)),
   AmountBox(calculation:calc,details:detailsPage()),
   if(!editable)Padding(padding:const EdgeInsets.symmetric(horizontal:18,vertical:6),
    child:SettingsRow(title:'Исторический расчёт',subtitle:'Изменения требуют подтверждения',icon:Symbols.lock_rounded,
     onTap:()=>unlock(ctx))),
   if(meters.isNotEmpty)...[
    SectionTitle('Показания счётчиков',action:editable?()=>readings(ctx):null,icon:Symbols.edit_rounded,tooltip:'Ввести показания'),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Caption('Внесено '+ready.toString()+' из '+meters.length.toString())),
    for(final c in meters)ChargeRow(line:c,subtitle:(c.previous.isEmpty?'—':c.previous)+' → '+(c.current.isEmpty?'—':c.current)+' '+c.unit,
     value:quantity(c.usage),onTap:()=>lineSheet(ctx,c)),
    if(editable&&ready<meters.length)Padding(padding:const EdgeInsets.symmetric(horizontal:18,vertical:8),child:Primary('Внести показания',()=>readings(ctx),icon:Symbols.edit_rounded)),
   ],
   SectionTitle('Расчёт',action:editable?()=>adjust(ctx):null,icon:Symbols.add_rounded,tooltip:'Добавить корректировку'),
   if(calc.lines.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Primary('Добавить услугу',()=>services(ctx),icon:Symbols.add_rounded)),
   for(final c in calc.lines)ChargeRow(line:c,subtitle:description(c),value:money(c.amount),onTap:()=>lineSheet(ctx,c)),
   for(var i=0;i<calc.adjustments.length;i++)SettingsRow(title:calc.adjustments[i].name,
    icon:Symbols.receipt_long_rounded,value:money(calc.adjustments[i].kopecks),onTap:editable?()=>adjust(ctx,index:i):null),
   if(calc.unusedCredit>0)Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:Caption('Неиспользованный зачёт: '+money(calc.unusedCredit))),
   if(calc.note.isNotEmpty)Padding(padding:const EdgeInsets.all(18),child:Caption(calc.note)),
   AnimatedExpanded(expand:calc.lines.any((c)=>c.kind!='manual'&&c.rate.isEmpty)&&editable,
    child:Padding(padding:const EdgeInsets.symmetric(horizontal:18,vertical:8),child:Primary('Настроить тарифы',()=>services(ctx)))),
   Padding(padding:const EdgeInsetsDirectional.fromSTEB(18,12,18,4),child:Primary('Поделиться расчётом',()=>report(ctx),icon:Symbols.share_rounded,disabled:!calc.complete)),
  ]);
 }
 String description(Charge c){
  if(c.kind=='fixed')return c.rate.isEmpty?'Сумма не задана':'Фиксированная сумма';
  if(c.kind=='manual')return c.current.isEmpty?'Внести сумму из квитанции':'Сумма из квитанции';
  return c.usage==null?rateLabel(c):quantity(c.usage)+' '+c.unit+' × '+c.rate.replaceAll('.',',')+' ₽';
 }
 Widget detailsPage()=>Scaffold(body:CashewPage(title:monthName(period),backButton:true,allowDismiss:true,padding:const EdgeInsets.all(18),children:[
   TextFont(text:money(calc.total),fontSize:29,fontWeight:FontWeight.bold),Caption(dateLabel(calc.start)+' — '+dateLabel(calc.end)),
   const SizedBox(height:18),for(final c in calc.lines)ChargeRow(line:c,subtitle:description(c),value:money(c.amount)),
   for(final a in calc.adjustments)SettingsRow(title:a.name,icon:Symbols.receipt_long_rounded,value:money(a.kopecks)),
   if(calc.note.isNotEmpty)Caption(calc.note)]));
 Future<void> unlock(BuildContext ctx)async{
  final ok=await confirm(ctx,'Редактировать историю?','Соседние периоды не будут автоматически пересчитаны.');
  if(ok==true&&mounted)setState(()=>unlocked=true);
 }
 Future<bool?> confirm(BuildContext ctx,String title,String body)=>cashewSheet<bool>(ctx,title,(s)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  TextFont(text:body,fontSize:15,maxLines:8),const SizedBox(height:16),Primary('Подтвердить',()=>Navigator.pop(s,true)),
  TextButton(onPressed:()=>Navigator.pop(s,false),child:const Text('Отмена'))]));
 Future<void> monthPicker(BuildContext ctx)async{
  int year=int.parse(period.substring(0,4));
  await cashewSheet(ctx,'Расчётный период',(s)=>StatefulBuilder(builder:(s,local)=>Column(children:[
   Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
    IconButton(onPressed:year>1900?()=>local(()=>year--):null,icon:const Icon(Symbols.chevron_left_rounded)),
    TextFont(text:year.toString(),fontSize:23,fontWeight:FontWeight.bold),
    IconButton(onPressed:year<9998?()=>local(()=>year++):null,icon:const Icon(Symbols.chevron_right_rounded))]),
   GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:3,childAspectRatio:2.1,
    children:[for(var i=1;i<=12;i++)Padding(padding:const EdgeInsets.all(4),child:Tappable(borderRadius:15,
     color:period==periodOf(DateTime(year,i))?Theme.of(s).colorScheme.secondaryContainer:Colors.transparent,
     onTap:(){selectPeriod(periodOf(DateTime(year,i)));Navigator.pop(s);},child:Center(child:TextFont(text:shortMonths[i-1],fontSize:16))))])
  ])));
 }
 Widget meterFields(Charge c,StateSetter local){
  void change(VoidCallback f){update(f);local((){});}
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Row(children:[ServiceGlyph(icon:c.icon,color:c.color),const SizedBox(width:12),Expanded(child:TextFont(text:c.name,fontSize:17,fontWeight:FontWeight.bold))]),
   const SizedBox(height:12),Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Expanded(child:NumericField(label:'Предыдущее',value:c.previous,onChanged:(v)=>change(()=>c.previous=v),
     error:c.previous.isNotEmpty&&scaled(c.previous,3)==null?'Проверьте число':null)),
    const SizedBox(width:12),
    Expanded(child:NumericField(label:'Текущее',value:c.current,onChanged:(v)=>change(()=>c.current=v),
     error:c.current.isNotEmpty&&c.usage==null?'Проверьте показание':null))]),
   const SizedBox(height:8),Caption('Расход: '+quantity(c.usage)+' '+c.unit+' · '+money(c.amount)),const SizedBox(height:8),const Divider(),
  ]);
 }
 Future<void> readings(BuildContext ctx)async{
  if(!editable){await unlock(ctx);if(!editable||!mounted)return;}
  await cashewSheet(ctx,'Показания счётчиков',(s)=>StatefulBuilder(builder:(s,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   for(final c in calc.lines.where((x)=>x.kind=='meter'))meterFields(c,local),
   Primary('Готово',()=>Navigator.pop(s),icon:Symbols.check_rounded),
  ])),subtitle:monthName(period)+' · '+dateLabel(calc.end));
 }
 Future<void> lineSheet(BuildContext ctx,Charge c)async{
  await cashewSheet(ctx,c.name,(s)=>StatefulBuilder(builder:(s,local){
   void change(VoidCallback f){update(f);local((){});}
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(editable&&c.kind=='meter')meterFields(c,local)
    else if(c.kind=='meter')...[
     Caption('Предыдущее: '+c.previous+' '+c.unit),Caption('Текущее: '+c.current+' '+c.unit),
     Caption('Расход: '+quantity(c.usage)+' '+c.unit)],
    if(editable&&['manual','quantity'].contains(c.kind))NumericField(label:c.kind=='manual'?'Сумма, ₽':'Количество, '+c.unit,
     value:c.current,onChanged:(v)=>change(()=>c.current=v),error:c.current.isNotEmpty&&scaled(c.current,c.kind=='manual'?2:3)==null?'Проверьте число':null),
    if(c.kind!='manual')...[
     if(editable)NumericField(label:c.kind=='fixed'?'Сумма, ₽':'Тариф, ₽ / '+c.unit,value:c.rate,onChanged:(v)=>change(()=>c.rate=v),
      error:c.rate.isNotEmpty&&scaled(c.rate,c.kind=='fixed'?2:4)==null?'Проверьте тариф':null)
     else Caption(rateLabel(c))],
    const SizedBox(height:16),TextFont(text:money(c.amount),fontSize:29,fontWeight:FontWeight.bold),
    const SizedBox(height:14),if(editable)Primary('Готово',()=>Navigator.pop(s))
    else Primary('Редактировать месяц',()async{Navigator.pop(s);await unlock(ctx);if(editable&&mounted)lineSheet(ctx,c);})
   ]);
  }),subtitle:monthName(period));
 }
 Future<void> adjust(BuildContext ctx,{int? index})async{
  if(!editable)return;
  final old=index==null?null:calc.adjustments[index];
  String name=old?.name??'',amount=old==null?'':decimal(old.kopecks.abs(),2);
  bool minus=old==null||old.kopecks<0;String? err;
  await cashewSheet(ctx,'Корректировка',(s)=>StatefulBuilder(builder:(s,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   SegmentedButton<bool>(segments:const [ButtonSegment(value:false,label:Text('Начисление')),ButtonSegment(value:true,label:Text('Вычет'))],
    selected:{minus},onSelectionChanged:(v)=>local(()=>minus=v.first)),
   const SizedBox(height:16),TextFormField(initialValue:name,onChanged:(v)=>name=v,decoration:const InputDecoration(labelText:'Причина')),
   const SizedBox(height:12),NumericField(label:'Сумма, ₽',value:amount,onChanged:(v)=>amount=v,error:err),
   const SizedBox(height:16),Primary('Готово',(){
    final n=scaled(amount,2);
    if(n==null||n==0||name.trim().isEmpty){local(()=>err='Укажите название и положительную сумму');return;}
    update((){final a=Adjustment(name.trim(),minus?-n:n);if(index==null){calc.adjustments.add(a);}else{calc.adjustments[index]=a;}});
    Navigator.pop(s);
   }),
   if(index!=null)TextButton.icon(onPressed:(){update(()=>calc.adjustments.removeAt(index));Navigator.pop(s);},
    icon:const Icon(Symbols.delete_rounded),label:const Text('Удалить')),
  ])),subtitle:monthName(period));
 }
 String reportText(){
  final lines=<String>['Квартплата за '+monthName(period),dateLabel(calc.start)+' — '+dateLabel(calc.end),''];
  for(final c in calc.lines){
   lines.add(c.name+': '+money(c.amount));
   if(c.kind=='meter')lines.add('  '+c.previous+' → '+c.current+' '+c.unit+'; '+description(c));
   else if(c.kind=='quantity')lines.add('  '+description(c));
  }
  for(final a in calc.adjustments)lines.add(a.name+': '+money(a.kopecks));
  if(calc.note.isNotEmpty)lines.add(calc.note);
  lines.add('Итого: '+money(calc.total));return lines.join('\n');
 }
 Future<void> report(BuildContext ctx)async{
  if(!calc.complete)return;final text=reportText();
  await cashewSheet(ctx,'Поделиться расчётом',(s)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:getColor(s,'lightDarkAccentHeavyLight'),borderRadius:BorderRadius.circular(15)),
    child:TextFont(text:text,fontSize:15,selectableText:true)),
   const SizedBox(height:16),Primary('Отправить',()=>Share.share(text),icon:Symbols.share_rounded),
   TextButton.icon(onPressed:()async{await Clipboard.setData(ClipboardData(text:text));message('Расчёт скопирован');},
    icon:const Icon(Symbols.content_copy_rounded),label:const Text('Копировать текст'))]));
 }
 Widget history(BuildContext ctx){
  final list=ledger.periods.values.where((c)=>c.hasInput).toList()..sort((a,b)=>b.period.compareTo(a.period));
  if(list.isEmpty)return CashewPage(title:'История',actions:pageActions(ctx),children:[Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
   const Icon(Symbols.history_rounded,size:52),const SizedBox(height:14),const TextFont(text:'Пока нет расчётов',fontSize:23),
   const Caption('Внесите первый месяц или восстановите резервную копию.'),const SizedBox(height:16),
   Primary('Открыть расчёт',()=>selectPeriod(duePeriod()))]))]);
  return CashewPage(title:'История',actions:pageActions(ctx),children:[
   Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:Primary('Выбрать месяц',()=>monthPicker(ctx),icon:Symbols.calendar_month_rounded)),
   for(var i=0;i<list.length;i++)...[
    if(i==0||list[i].period.substring(0,4)!=list[i-1].period.substring(0,4))SectionTitle(list[i].period.substring(0,4)),
    SettingsRow(title:monthName(list[i].period),subtitle:list[i].complete?dateLabel(list[i].start)+' — '+dateLabel(list[i].end):'Черновик',
     icon:Symbols.calendar_month_rounded,value:money(list[i].total),onTap:()=>selectPeriod(list[i].period))]
  ]);
 }
 Widget statistics(BuildContext ctx){
  final list=ledger.periods.values.where((c)=>c.complete).toList()..sort((a,b)=>a.period.compareTo(b.period));
  final last=list.length>12?list.sublist(list.length-12):list;
  if(last.isEmpty)return CashewPage(title:'Статистика',actions:pageActions(ctx),children:const [Padding(padding:EdgeInsets.all(24),child:Caption('Статистика появится после первого полного расчёта.'))]);
  final max=last.map((x)=>x.total!).reduce((a,b)=>a>b?a:b);
  final sum=last.fold<BigInt>(BigInt.zero,(a,x)=>a+BigInt.from(x.total!));
  final amounts=<String,int>{};
  for(final c in last){for(final l in c.lines){amounts[l.name]=(amounts[l.name]??0)+(l.amount??0);}}
  return CashewPage(title:'Статистика',actions:pageActions(ctx),padding:const EdgeInsets.all(18),children:[
   const Caption('Последние 12 завершённых расчётов'),
   TextFont(text:sum>BigInt.from(maxSafe)?'Сумма слишком велика':money(sum.toInt()),fontSize:29,fontWeight:FontWeight.bold),
   const SizedBox(height:24),const TextFont(text:'По месяцам',fontSize:21,fontWeight:FontWeight.bold),
   const SizedBox(height:12),
   for(final c in last)Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Column(children:[
    Row(children:[Expanded(child:Caption(monthName(c.period))),TextFont(text:money(c.total),fontSize:15)]),
    const SizedBox(height:6),Tappable(borderRadius:8,color:Colors.transparent,onTap:()=>selectPeriod(c.period),
     child:LinearProgressIndicator(value:max==0?0:c.total!/max,minHeight:12,borderRadius:BorderRadius.circular(8)))])),
   const SizedBox(height:20),const TextFont(text:'По услугам (до вычетов)',fontSize:21,fontWeight:FontWeight.bold),
   for(final a in amounts.entries)SettingsRow(title:a.key,icon:Symbols.receipt_long_rounded,value:money(a.value)),
  ]);
 }
 Future<void> menu(BuildContext ctx)async{
  await cashewSheet(ctx,'Меню',(s)=>Column(children:[
   SettingsRow(title:'Расчётный цикл',subtitle:'День снятия показаний',icon:Symbols.calendar_month_rounded,value:ledger.cycleDay.toString()+' число',
    onTap:(){Navigator.pop(s);cycle(ctx);}),
   SettingsRow(title:'Услуги и тарифы',icon:Symbols.category_rounded,onTap:(){Navigator.pop(s);services(ctx);}),
   SettingsRow(title:'Оформление',icon:Symbols.palette_rounded,onTap:(){Navigator.pop(s);appearance(ctx);}),
   const Divider(),SettingsRow(title:'Резервные копии',subtitle:'Локальный JSON',icon:Symbols.backup_rounded,onTap:(){Navigator.pop(s);backup(ctx);}),
   SettingsRow(title:'О приложении',subtitle:'Flutter · Cashew UI · GPL-3.0',icon:Symbols.info_rounded,
    onTap:(){Navigator.pop(s);cashewSheet(ctx,'О приложении',(_)=>const Caption('Экспериментальная версия. Использует оригинальные компоненты Cashew; James Kokoska и участники проекта. GPL-3.0.'));}),
  ]));
 }
 Future<void> cycle(BuildContext ctx)async{
  int day=ledger.cycleDay;
  await cashewSheet(ctx,'Расчётный цикл',(s)=>StatefulBuilder(builder:(s,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const Caption('День снятия показаний и расчёта. Название месяца соответствует началу интервала.'),
   const SizedBox(height:12),DropdownButtonFormField<int>(value:day,decoration:const InputDecoration(labelText:'Расчётный день'),
    items:[for(var i=1;i<=31;i++)DropdownMenuItem(value:i,child:Text(i.toString()+' число'))],onChanged:(v)=>local(()=>day=v!)),
   const SizedBox(height:12),Caption('Декабрь 2026: '+dateLabel(boundary('2026-12',day))+' — '+dateLabel(boundary('2027-01',day))),
   const SizedBox(height:12),const Caption('Существующие месяцы сохраняют прежние границы. Изменение действует на новые расчёты.'),
   const SizedBox(height:16),Primary('Сохранить',(){update(()=>ledger.cycleDay=day);Navigator.pop(s);})])));
 }
 Future<void> appearance(BuildContext ctx)async{
  await cashewSheet(ctx,'Оформление',(s)=>StatefulBuilder(builder:(s,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   for(final entry in {'system':'Системная','light':'Светлая','dark':'Тёмная'}.entries)
    RadioListTile<String>(value:entry.key,groupValue:ledger.theme,title:TextFont(text:entry.value,fontSize:17),
     onChanged:(v){update(()=>ledger.theme=v!);local((){});}),
   const Divider(),const Caption('Акцентный цвет'),const SizedBox(height:12),
   Wrap(spacing:12,runSpacing:12,children:[for(final color in [0xff1b447a,0xff496a4c,0xff795395,0xffad6a39,0xffb64c65])
    InkWell(borderRadius:BorderRadius.circular(25),onTap:(){update(()=>ledger.accent=color);local((){});},
     child:Container(width:48,height:48,decoration:BoxDecoration(color:Color(color),shape:BoxShape.circle),
      child:ledger.accent==color?const Icon(Symbols.check_rounded,color:Colors.white):null))]),
   const SizedBox(height:16),Primary('Готово',()=>Navigator.pop(s))
  ])));
 }
 Future<void> services(BuildContext ctx)async{
  await cashewSheet(ctx,'Услуги и тарифы',(s)=>StatefulBuilder(builder:(s,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   for(final svc in ledger.services.where((x)=>x.until==null))SettingsRow(title:svc.name,icon:serviceIcon(svc.icon),
    subtitle:svc.kind=='manual'?'Ручное начисление':svc.rateAt(duePeriod()).isEmpty?'Не настроено':svc.rateAt(duePeriod())+' ₽ / '+svc.unit,
    onTap:(){Navigator.pop(s);tariff(ctx,svc);}),
   const SizedBox(height:12),Primary('Добавить услугу',(){Navigator.pop(s);catalog(ctx);},icon:Symbols.add_rounded),
   if(ledger.services.any((x)=>x.until!=null))...[
    const SizedBox(height:18),const TextFont(text:'Архив',fontSize:17,fontWeight:FontWeight.bold),
    for(final svc in ledger.services.where((x)=>x.until!=null))SettingsRow(title:svc.name,icon:serviceIcon(svc.icon),
     subtitle:'Архив с '+monthName(svc.until!),onTap:(){update(()=>svc.until=null);local((){});})]
  ])));
 }
 Future<void> tariff(BuildContext ctx,Service svc)async{
  final effective=duePeriod();String value=svc.rateAt(effective);String? error;
  await cashewSheet(ctx,svc.name,(s)=>StatefulBuilder(builder:(s,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   if(svc.kind!='manual')...[
    NumericField(label:svc.kind=='fixed'?'Сумма за месяц, ₽':'Тариф, ₽ / '+svc.unit,value:value,onChanged:(v)=>value=v,error:error),
    const SizedBox(height:12),Caption('Действует с '+monthName(effective)),
    const SizedBox(height:16),Primary('Сохранить тариф',(){
     if(scaled(value,svc.kind=='fixed'?2:4)==null){local(()=>error='Проверьте значение');return;}
     update((){svc.rates[effective]=value;final c=ledger.periods[effective];if(c!=null){for(final l in c.lines.where((x)=>x.id==svc.id)){l.rate=value;}}});
     Navigator.pop(s);
    }),
    const SizedBox(height:16),const TextFont(text:'История тарифов',fontSize:17,fontWeight:FontWeight.bold),
    for(final p in (svc.rates.keys.toList()..sort()).reversed)SettingsRow(title:monthName(p),icon:Symbols.history_rounded,value:svc.rates[p]!+' ₽'),
   ],
   const SizedBox(height:12),TextButton.icon(onPressed:()async{
    Navigator.pop(s);final yes=await confirm(ctx,'Архивировать услугу?','Она останется в сохранённых месяцах и не попадёт в новые расчёты начиная со следующего периода.');
    if(yes==true&&mounted)update(()=>svc.until=shiftPeriod(effective,1));
   },icon:const Icon(Symbols.archive_rounded),label:const Text('Архивировать со следующего месяца')),
  ])));
 }
 static const templates=<List<String>>[
  ['Аренда / наём жилья','fixed','мес.','key'],['Электроэнергия','meter','кВт·ч','electric_bolt'],
  ['Холодная вода','meter','м³','water_drop'],['Горячая вода','meter','м³','shower'],
  ['Водоотведение','manual','м³','waves'],['Газоснабжение','meter','м³','gas'],['Отопление','manual','Гкал','heat'],
  ['Подогрев воды','manual','Гкал','heat'],['Вывоз ТКО','fixed','мес.','trash'],
  ['Содержание жилья','quantity','м²','apartment'],['Текущий ремонт','fixed','мес.','repair'],
  ['Капитальный ремонт','quantity','м²','repair'],['Управление домом','fixed','мес.','apartment'],
  ['Общедомовое электричество','manual','кВт·ч','electric_bolt'],['Общедомовое ХВС','manual','м³','water_drop'],
  ['Общедомовое ГВС','manual','м³','shower'],['Общедомовое водоотведение','manual','м³','waves'],
  ['Баллонный газ','quantity','кг','gas'],['Твёрдое топливо','quantity','кг','heat'],
  ['Интернет','fixed','мес.','wifi'],['Телевидение','fixed','мес.','tv'],['Телефон','fixed','мес.','phone'],
  ['Домофон','fixed','мес.','door'],['Охрана','fixed','мес.','security'],['Консьерж','fixed','мес.','person'],
  ['Парковка','fixed','мес.','car'],['Гараж / кладовая','fixed','мес.','garage'],
  ['Уборка подъезда','fixed','мес.','cleaning'],['Страхование','fixed','мес.','security'],
  ['Своя услуга','manual','шт.','category']];
 Future<void> catalog(BuildContext ctx)async{
  String search='';
  await cashewSheet(ctx,'Добавить услугу',(s)=>StatefulBuilder(builder:(s,local)=>Column(children:[
   TextField(decoration:const InputDecoration(hintText:'Поиск',prefixIcon:Icon(Symbols.search_rounded)),onChanged:(v)=>local(()=>search=v)),
   const SizedBox(height:12),
   for(final t in templates.where((t)=>t[0].toLowerCase().contains(search.toLowerCase())))
    SettingsRow(title:t[0],icon:serviceIcon(t[3]),onTap:(){Navigator.pop(s);addService(ctx,t);})
  ])));
 }
 Future<void> addService(BuildContext ctx,List<String> t)async{
  String name=t[0]=='Своя услуга'?'':t[0],kind=t[1],unit=t[2],icon=t[3],rate='';String? error;
  final effective=duePeriod();
  await cashewSheet(ctx,'Новая услуга',(s)=>StatefulBuilder(builder:(s,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   TextFormField(initialValue:name,onChanged:(v)=>name=v,decoration:const InputDecoration(labelText:'Название')),
   const SizedBox(height:12),DropdownButtonFormField<String>(value:kind,decoration:const InputDecoration(labelText:'Способ расчёта'),
    items:[for(final e in {'fixed':'Фиксированная сумма','meter':'По счётчику','quantity':'Количество × тариф','manual':'Вручную из квитанции'}.entries)
     DropdownMenuItem(value:e.key,child:Text(e.value))],onChanged:(v)=>local(()=>kind=v!)),
   const SizedBox(height:12),if(kind=='meter'||kind=='quantity')TextFormField(initialValue:unit,onChanged:(v)=>unit=v,
    decoration:const InputDecoration(labelText:'Единица измерения')),
   if(kind!='manual')...[
    const SizedBox(height:12),NumericField(label:'Сумма / тариф, ₽',value:rate,onChanged:(v)=>rate=v,error:error)],
   const SizedBox(height:12),const Caption('Иконка'),const SizedBox(height:6),
   Wrap(spacing:8,runSpacing:8,children:[for(final entry in serviceIcons.entries)
    IconButton.filledTonal(isSelected:icon==entry.key,onPressed:()=>local(()=>icon=entry.key),icon:Icon(entry.value),
     tooltip:entry.key)]),
   if(error!=null)TextFont(text:error!,fontSize:13,textColor:Theme.of(s).colorScheme.error),
   const SizedBox(height:12),Primary('Добавить',(){
    if(name.trim().isEmpty||(kind!='manual'&&scaled(rate,kind=='fixed'?2:4)==null)||(['meter','quantity'].contains(kind)&&unit.trim().isEmpty)){
     local(()=>error='Заполните название, тариф и единицу измерения');return;}
    final svc=Service(id:'service-'+DateTime.now().microsecondsSinceEpoch.toString(),name:name.trim(),kind:kind,
      unit:kind=='fixed'?'мес.':unit,icon:icon,color:ledger.accent,start:effective,rates:kind=='manual'?{}:{effective:rate});
    update((){ledger.services.add(svc);final c=ledger.periods[effective];if(c!=null)c.lines.add(Charge.fromService(svc,effective));});
    Navigator.pop(s);
   }),
  ])));
 }
 Future<void> backup(BuildContext ctx)async{
  await cashewSheet(ctx,'Резервные копии',(s)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const Caption('Все данные хранятся на устройстве. Поддерживаются JSON-копии предыдущей веб-версии (v1/v2) и этой версии (v3).'),
   const SizedBox(height:14),Primary('Экспорт JSON',()async{
    try{await Share.shareXFiles([XFile.fromData(utf8.encode(ledger.encode()),mimeType:'application/json')],fileNameOverrides:['kvartplata-backup-v3.json']);}
    catch(e){message('Не удалось экспортировать копию: '+e.toString());}
   },icon:Symbols.download_rounded),
   const SizedBox(height:8),Primary('Восстановить из JSON',(){Navigator.pop(s);restore(ctx);},icon:Symbols.upload_rounded),
  ]));
 }
 Future<void> restore(BuildContext ctx)async{
  try{
   final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['json'],withData:true);
   if(picked==null||!mounted)return;
   final bytes=picked.files.single.bytes;
   if(bytes==null||bytes.length>15*1024*1024)throw const FormatException('Файл недоступен или слишком большой');
   final next=Ledger.decode(utf8.decode(bytes));
   if(!ctx.mounted)return;
   final ok=await confirm(ctx,'Заменить данные?','Найдено расчётов: '+next.periods.length.toString()+'. Текущие данные будут заменены. Сначала сделайте резервную копию.');
   if(ok==true&&mounted){update((){ledger=next;period=duePeriod();calc=ledger.open(period);unlocked=false;tab=0;});message('Данные восстановлены');}
  }catch(e){if(mounted)message('Не удалось восстановить: '+e.toString());}
 }
}
