// GPL-3.0. Native Flutter vertical slice, using Cashew-derived widgets.
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart' hide TextInput;
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'cashew/compat.dart';
import 'cashew/pageFramework.dart';
import 'cashew/navigationSidebar.dart';
import 'periodPicker.dart';
import 'cashew/openPopup.dart';
import 'cashew/fadeIndexedStack.dart';
import 'cashew/textWidgets.dart';
import 'cashew/animatedExpanded.dart';
import 'cashew/tappable.dart';
import 'domain.dart';
import 'ui.dart';
import 'adjustmentEditor.dart';
import 'serviceEditor.dart';
import 'statistics.dart';
import 'history.dart';
import 'homeDashboard.dart';
import 'cashew/settingsContainers.dart';
import 'onboarding.dart';
import 'settings.dart';
import 'cashew/globalSnackbar.dart';

const storageKey='komunalka_flutter_ledger_v3';
Future<void> main() async {
 WidgetsFlutterBinding.ensureInitialized();
 try{
  final prefs=await SharedPreferences.getInstance(), raw=prefs.getString(storageKey);
  final l=raw==null?Ledger.empty():Ledger.decode(raw);
  runApp(Komunalka(ledger:l,prefs:prefs,firstLaunch:raw==null));
 }catch(e){runApp(MaterialApp(home:Scaffold(body:SafeArea(child:Center(child:Padding(
  padding:const EdgeInsets.all(24),child:Text('Не удалось открыть данные. Они не были перезаписаны.\n'+e.toString())))))));}
}
class Komunalka extends StatefulWidget{
 const Komunalka({super.key,required this.ledger,this.prefs,this.firstLaunch=false});
 final Ledger ledger;final SharedPreferences? prefs;final bool firstLaunch;
 @override State<Komunalka> createState()=>_KomunalkaState();
}
class _KomunalkaState extends State<Komunalka>{
 late Ledger ledger=widget.ledger;
 late bool onboarding=widget.firstLaunch;
 late String period=duePeriod();
 int tab=0;bool unlocked=false,storageError=false;
 Future<void> writes=Future<void>.value();
 late Calculation calc=ledger.open(period);
 final messenger=GlobalKey<ScaffoldMessengerState>();
 final snackbar=GlobalKey<GlobalSnackbarState>();
 final navigator=GlobalKey<NavigatorState>();
 final pageKeys=List.generate(4,(_)=>GlobalKey<CashewPageState>());
 void chooseTab(int index){
  FocusManager.instance.primaryFocus?.unfocus();
  if(index==tab){pageKeys[index].currentState?.scrollToStart();}
  else{setState(()=>tab=index);}
 }
 BuildContext get routeContext=>navigator.currentState!.overlay!.context;
 bool get editable=>period==duePeriod()||unlocked;
 void message(String text)=>snackbar.currentState?.post(SnackbarMessage(title:text,icon:Symbols.info_rounded));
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
  appStateSettings['numberCountUpAnimation']=ledger.numberAnimation;
  appStateSettings['forceSmallHeader']=ledger.compactHeaders;
  appStateSettings['closeNavigationHapticFeedback']=ledger.closeHaptics;
  final seed=Color(ledger.accent);
  return MaterialApp(debugShowCheckedModeBanner:false,title:'Квартплата',
   locale:const Locale('ru'),supportedLocales:const [Locale('ru')],
   localizationsDelegates:GlobalMaterialLocalizations.delegates,
   navigatorKey:navigator,scaffoldMessengerKey:messenger,
   builder:(ctx,child)=>Stack(children:[if(child!=null)child,Positioned(top:0,left:0,right:0,child:Material(type:MaterialType.transparency,child:GlobalSnackbar(key:snackbar)))]),
   theme:cashewTheme(seed,Brightness.light),darkTheme:cashewTheme(seed,Brightness.dark),
   themeMode:ledger.theme=='dark'?ThemeMode.dark:ledger.theme=='light'?ThemeMode.light:ThemeMode.system,
   home:Builder(builder:(ctx){
    if(onboarding)return Onboarding(onStart:(day)async{final next=Ledger.empty()..cycleDay=day;await finishOnboarding(next);},onRestore:()async{final next=await pickBackup();if(next==null)return false;await finishOnboarding(next);return true;});
    final wide=getWidthNavigationSidebar(ctx)>0;
    final content=FadeIndexedStack(index:tab,duration:kIsWeb?const Duration(milliseconds:300):Duration.zero,
     children:[home(ctx),history(ctx),statistics(ctx),more(ctx)]);
    return PopScope(canPop:tab==0,onPopInvokedWithResult:(didPop,_) {
     if(!didPop&&tab!=0)setState(()=>tab=0);
    },child:Scaffold(
     bottomNavigationBar:wide?null:CashewNav(index:tab,onSelect:chooseTab),
     body:SafeArea(top:false,child:Row(children:[
      if(wide)UtilitySidebar(index:tab,onSelect:chooseTab),
      Expanded(key:const ValueKey('page-stack'),child:Column(children:[
       if(storageError)const Padding(padding:EdgeInsets.all(12),child:Text('Ошибка сохранения. Экспортируйте резервную копию.')),
       Expanded(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1100),child:content)))]))
     ]))));
   }));
 }
 List<Widget> pageActions(BuildContext ctx)=>[IconButton(onPressed:()=>menu(ctx),icon:const Icon(Symbols.more_vert_rounded),tooltip:'Меню')];
 Widget home(BuildContext ctx){
  final meters=calc.lines.where((x)=>x.kind=='meter').toList();
  final overview=HomeMonthCard(calc:calc,onSelect:selectPeriod,onCalendar:()=>monthPicker(ctx),
   onDetails:()=>openCalculation(ctx),onReadings:()=>readings(ctx),onShare:()=>report(ctx));
  final readingsBlock=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   SectionTitle('Показания счётчиков',action:meters.isEmpty?()=>services(ctx):()=>readings(ctx),tooltip:'Ввести показания'),
   if(meters.isEmpty)const Padding(padding:EdgeInsets.all(18),child:Caption('Нет услуг с расчётом по счётчикам')),
   for(final c in meters)ChargeRow(line:c,subtitle:(c.previous.isEmpty?'—':c.previous)+' → '+(c.current.isEmpty?'—':c.current)+' '+c.unit,
    value:quantity(c.usage),onTap:()=>lineSheet(ctx,c)),
  ]);
  final chargesBlock=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   SectionTitle('Расчёт',action:()=>openCalculation(ctx),icon:Symbols.chevron_right_rounded,tooltip:'Открыть расчёт'),
   if(calc.lines.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Primary('Добавить услугу',()=>services(ctx),icon:Symbols.add_rounded)),
   for(final c in calc.lines)ChargeRow(line:c,subtitle:description(c),value:money(c.amount),onTap:()=>lineSheet(ctx,c)),
   for(var i=0;i<calc.adjustments.length;i++)SettingsRow(title:calc.adjustments[i].name,icon:Symbols.receipt_long_rounded,value:money(calc.adjustments[i].kopecks),onTap:editable?()=>adjust(ctx,index:i):null),
  ]);
  final trend=Column(children:[SectionTitle('Динамика',action:()=>chooseTab(2),icon:Symbols.chevron_right_rounded,tooltip:'Аналитика'),HomeTrend(ledger:ledger,period:period,onTap:()=>chooseTab(2))]);
  return CashewPage(key:pageKeys[0],title:'Главная',homeHeader:true,actions:[
   IconButton(onPressed:()=>homeSettings(ctx),icon:const Icon(Symbols.more_vert_rounded),tooltip:'Настроить главную'),
  ],children:[
   LayoutBuilder(builder:(context,c){
    final left=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[overview,if(ledger.showHomeMeters)readingsBlock]);
    final right=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[if(ledger.showHomeCharges)chargesBlock,if(ledger.showHomeGraph)trend]);
    return c.maxWidth>=850?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:left),Expanded(child:right)]):Column(children:[left,right]);
   }),
  ]);
 }
 Future<void> openCalculation(BuildContext ctx)async{
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>StatefulBuilder(builder:(route,local){
   Future<void> refresh(Future<void> Function() action)async{await action();if(route.mounted)local((){});}
   final page=CashewPage(title:monthName(period),backButton:true,actions:[
    IconButton(tooltip:'Поделиться расчётом',onPressed:calc.complete?()=>report(route):null,icon:const Icon(Symbols.share_rounded)),
   ],children:[
    Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     TextFont(text:money(calc.total),fontSize:29,fontWeight:FontWeight.bold),Caption(dateLabel(calc.start)+' — '+dateLabel(calc.end)),
    ])),
    if(!editable)SettingsRow(title:'Исторический расчёт',subtitle:'Изменения требуют подтверждения',icon:Symbols.lock_rounded,onTap:()=>refresh(()=>unlock(route))),
    SectionTitle('Показания счётчиков',action:()=>refresh(()=>readings(route)),tooltip:'Ввести показания'),
    for(final c in calc.lines.where((l)=>l.kind=='meter'))ChargeRow(line:c,subtitle:(c.previous.isEmpty?'—':c.previous)+' → '+(c.current.isEmpty?'—':c.current)+' '+c.unit,value:quantity(c.usage),onTap:()=>refresh(()=>lineSheet(route,c))),
    SectionTitle('Расчёт',action:editable?()=>refresh(()=>adjust(route)):null,icon:Symbols.add_rounded,tooltip:'Добавить корректировку'),
    if(calc.lines.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Primary('Добавить услугу',()=>refresh(()=>services(route)))),
    for(final c in calc.lines)ChargeRow(line:c,subtitle:description(c),value:money(c.amount),onTap:()=>refresh(()=>lineSheet(route,c))),
    for(var i=0;i<calc.adjustments.length;i++)SettingsRow(title:calc.adjustments[i].name,icon:Symbols.receipt_long_rounded,value:money(calc.adjustments[i].kopecks),onTap:editable?()=>refresh(()=>adjust(route,index:i)):null),
    if(calc.unusedCredit>0)Padding(padding:const EdgeInsets.all(18),child:Caption('Неиспользованный зачёт: '+money(calc.unusedCredit))),
    if(calc.note.isNotEmpty)Padding(padding:const EdgeInsets.all(18),child:Caption(calc.note)),
    Padding(padding:const EdgeInsets.all(18),child:Primary('Поделиться расчётом',()=>report(route),icon:Symbols.share_rounded,disabled:!calc.complete)),
   ]);
   return Scaffold(body:page);
  })));
 }
 Future<void> homeSettings(BuildContext ctx)async{
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>StatefulBuilder(builder:(route,local){
   Widget row(String title,IconData icon,bool value,ValueChanged<bool> changed)=>SettingsContainer(title:title,icon:icon,
    afterWidget:Switch(value:value,onChanged:(v){update(()=>changed(v));local((){});}));
   return Scaffold(body:CashewPage(title:'Настройка главной',backButton:true,children:[
    const SettingsHeader(title:'Блоки главной страницы'),
    row('Показания счётчиков',Symbols.speed_rounded,ledger.showHomeMeters,(v)=>ledger.showHomeMeters=v),
    row('Расчёт',Symbols.receipt_long_rounded,ledger.showHomeCharges,(v)=>ledger.showHomeCharges=v),
    row('Динамика',Symbols.bar_chart_rounded,ledger.showHomeGraph,(v)=>ledger.showHomeGraph=v),
    const Padding(padding:EdgeInsets.all(18),child:Caption('Карточка расчётного месяца всегда остаётся на главной.')),
   ]));
  })));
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
 Future<bool?> confirm(BuildContext ctx,String title,String body)=>openPopup<bool>(ctx,
  title:title,description:body,onCancelLabel:'Отмена',onSubmitLabel:'Подтвердить',
  onCancel:()=>Navigator.of(ctx).pop(false),onSubmit:()=>Navigator.of(ctx).pop(true));
 Future<void> monthPicker(BuildContext ctx)async{
  final p=await pickPeriod(ctx,period,saved:ledger.periods.values.where((c)=>c.hasInput).map((c)=>c.period));
  if(p!=null&&mounted)selectPeriod(p);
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
  final target=calc;
  final result=await Navigator.of(ctx).push<Object?>(MaterialPageRoute(builder:(_)=>AdjustmentEditor(
   period:target.period,original:index==null?null:target.adjustments[index])));
  if(!mounted||result==null)return;
  if(result=='delete'&&index!=null){update(()=>target.adjustments.removeAt(index));}
  else if(result is Adjustment){update((){if(index==null){target.adjustments.add(result);}else{target.adjustments[index]=result;}});}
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
 Widget history(BuildContext ctx)=>HistoryPage(ledger:ledger,selectedPeriod:period,onOpen:selectPeriod,actions:pageActions(ctx),onMessage:message,pageKey:pageKeys[1]);
 Widget statistics(BuildContext ctx)=>StatisticsPage(ledger:ledger,actions:pageActions(ctx),onPeriod:selectPeriod,pageKey:pageKeys[2]);
 Future<void> finishOnboarding(Ledger next)async{
  if(widget.prefs!=null&&!(await widget.prefs!.setString(storageKey,next.encode())))throw StateError('Не удалось сохранить данные');
  if(mounted)setState((){ledger=next;period=duePeriod();calc=ledger.open(period);onboarding=false;tab=0;unlocked=false;});
 }
 Widget more(BuildContext ctx)=>CashewPage(key:pageKeys[3],title:'Ещё',children:[
  const SettingsHeader(title:'Управление'),
  SettingsRow(title:'Услуги',subtitle:'Состав начислений',icon:Symbols.category_rounded,onTap:()=>services(ctx)),
  SettingsRow(title:'Тарифы',subtitle:'Действующие и прежние ставки',icon:Symbols.receipt_long_rounded,onTap:()=>catalogHistory(ctx,false)),
  SettingsRow(title:'Показания',subtitle:'История по каждому счётчику',icon:Symbols.speed_rounded,onTap:()=>catalogHistory(ctx,true)),
  const SettingsHeader(title:'Приложение'),
  SettingsRow(title:'Расчётный цикл',subtitle:ledger.cycleDay.toString()+' число каждого месяца',icon:Symbols.calendar_month_rounded,onTap:()=>cycle(ctx)),
  SettingsRow(title:'Настройки',icon:Symbols.settings_rounded,onTap:()=>menu(ctx)),
  SettingsRow(title:'Резервные копии',subtitle:'Экспорт и восстановление',icon:Symbols.backup_rounded,onTap:()=>backup(ctx)),
 ]);
 Future<void> catalogHistory(BuildContext ctx,bool meters)async{
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(route)=>Scaffold(body:CashewPage(
   title:meters?'Показания':'Тарифы',backButton:true,children:[
    for(final svc in ledger.services.where((s)=>meters?s.kind=='meter':s.kind!='manual'))
     SettingsRow(title:svc.name,icon:serviceIcon(svc.icon),subtitle:meters?svc.unit:svc.rateAt(duePeriod()).isEmpty?'Тариф не задан':svc.rateAt(duePeriod())+' ₽',onTap:()=>serviceHistory(route,svc,meters)),
   ],
  ))));
 }
 Future<void> serviceHistory(BuildContext ctx,Service svc,bool meters)async{
  final periods=ledger.periods.values.toList()..sort((a,b)=>b.period.compareTo(a.period));
  final entries=<Widget>[];
  if(meters){
   for(final c in periods){
    for(final l in c.lines.where((l)=>l.id==svc.id&&l.kind=='meter'&&l.usage!=null)){
     entries.add(SettingsRow(title:monthName(c.period),icon:serviceIcon(svc.icon),subtitle:l.previous+' → '+l.current+' '+l.unit,value:quantity(l.usage)));
    }
   }
  }else{
   for(final p in (svc.rates.keys.toList()..sort()).reversed){
    entries.add(SettingsRow(title:monthName(p),icon:Symbols.calendar_month_rounded,value:svc.rates[p]!+' ₽'));
   }
  }
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>Scaffold(body:CashewPage(title:svc.name,backButton:true,children:[
   if(entries.isEmpty)const Padding(padding:EdgeInsets.all(18),child:Caption('Нет сохранённых данных')),
   ...entries,
  ]))));
 }
 Future<void> menu(BuildContext ctx)async{
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>SettingsPage(ledger:ledger,
   onChange:(){if(mounted)update((){});},
   onCycle:cycle,onServices:services,onBackup:backup)));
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
 Future<void> services(BuildContext ctx)async{
  await Navigator.of(ctx).push<void>(MaterialPageRoute(builder:(_)=>ServicesPage(
   ledger:ledger,onChange:(){if(mounted)update((){});})));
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
 Future<Ledger?> pickBackup()async{
  final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['json'],withData:true);
  if(picked==null)return null;
  final bytes=picked.files.single.bytes;
  if(bytes==null||bytes.length>15*1024*1024)throw const FormatException('Файл недоступен или слишком большой');
  return Ledger.decode(utf8.decode(bytes));
 }
 Future<void> restore(BuildContext ctx)async{
  try{
   final next=await pickBackup();
   if(next==null||!mounted)return;
   if(!ctx.mounted)return;
   final ok=await confirm(ctx,'Заменить данные?','Найдено расчётов: '+next.periods.length.toString()+'. Текущие данные будут заменены. Сначала сделайте резервную копию.');
   if(ok==true&&mounted){update((){ledger=next;period=duePeriod();calc=ledger.open(period);unlocked=false;tab=0;});navigator.currentState?.popUntil((route)=>route.isFirst);message('Данные восстановлены');}
  }catch(e){if(mounted)message('Не удалось восстановить: '+e.toString());}
 }
}
