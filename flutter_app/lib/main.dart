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
  final overview=HomeMonthCard(calc:calc,onSelect:selectPeriod,onCalendar:()=>monthPicker(ctx),
   onDetails:()=>openCalculation(ctx),onReadings:()=>readings(ctx));
  final chargesBlock=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   SectionTitle('Начисления',action:()=>openCalculation(ctx),icon:Symbols.chevron_right_rounded,tooltip:'Открыть расчёт'),
   if(calc.lines.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Primary('Добавить услугу',()=>services(ctx),icon:Symbols.add_rounded)),
   for(final c in calc.lines)ChargeRow(line:c,subtitle:chargeSummary(c),value:money(c.amount),onTap:()=>lineSheet(ctx,c)),
   for(var i=0;i<calc.adjustments.length;i++)SettingsRow(title:calc.adjustments[i].name,icon:Symbols.receipt_long_rounded,value:money(calc.adjustments[i].kopecks),onTap:editable?()=>adjust(ctx,index:i):null),
  ]);
  final trend=Column(children:[SectionTitle('Динамика',action:()=>chooseTab(2),icon:Symbols.chevron_right_rounded,tooltip:'Аналитика'),HomeTrend(ledger:ledger,period:period,onTap:()=>chooseTab(2))]);
  return CashewPage(key:pageKeys[0],title:'Главная',homeHeader:true,actions:[
   IconButton(onPressed:()=>homeSettings(ctx),icon:const Icon(Symbols.more_vert_rounded),tooltip:'Настроить главную'),
  ],children:[
   LayoutBuilder(builder:(context,c){
    final left=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[overview]);
    final right=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[if(ledger.showHomeCharges)chargesBlock,if(ledger.showHomeGraph)trend]);
    return c.maxWidth>=850?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:left),Expanded(child:right)]):Column(children:[left,right]);
   }),
  ]);
 }
 Future<void> openPeriodCalculation(BuildContext ctx,String p)async{
  if(!validPeriod(p)||p=='9999-12')return;
  final oldPeriod=period,oldCalc=calc,oldUnlocked=unlocked;
  setState((){period=p;calc=ledger.open(p);unlocked=false;});
  try{await openCalculation(ctx);}
  finally{if(mounted)setState((){period=oldPeriod;calc=oldCalc;unlocked=oldUnlocked;});}
 }
 Future<void> openCalculation(BuildContext ctx)async{
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>StatefulBuilder(builder:(route,local){
   Future<void> refresh(Future<void> Function() action)async{await action();if(route.mounted)local((){});}
   final page=CashewPage(title:monthName(period),backButton:true,allowDismiss:true,actions:[
    IconButton(tooltip:'Поделиться расчётом',onPressed:calc.complete?()=>report(route):null,icon:const Icon(Symbols.share_rounded)),
   ],children:[
    Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Caption(dateLabel(calc.start)+' — '+dateLabel(calc.end)),
     TextFont(text:money(calc.total),fontSize:29,fontWeight:FontWeight.bold),
     Caption(calculationStatus(calc)),
    ])),
    SettingsRow(title:calc.paid?'Оплачено':calc.paymentChanged?'Проверить оплату':'Оплата',
     subtitle:calc.paidOn==null?(calc.paymentDeadline==null?'Срок оплаты не задан':'До '+dateLabel(calc.paymentDeadline!)):
      'Отмечено '+dateLabel(DateTime.parse(calc.paidOn!))+' · '+money(calc.paidAmount),
     icon:calc.paid?Symbols.check_circle_rounded:Symbols.receipt_long_rounded,onTap:()=>refresh(()=>payment(route))),
    if(!editable)SettingsRow(title:'Исторический расчёт',subtitle:'Изменения требуют подтверждения',icon:Symbols.lock_rounded,onTap:()=>refresh(()=>unlock(route))),
    SectionTitle('Начисления',action:calc.lines.any((c)=>c.kind=='meter')?()=>refresh(()=>readings(route)):null,tooltip:'Ввести показания'),
    if(calc.lines.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Primary('Добавить услугу',()=>refresh(()=>services(route)))),
    for(final c in calc.lines)ChargeRow(line:c,subtitle:chargeSummary(c),value:money(c.amount),onTap:()=>refresh(()=>lineSheet(route,c))),
    if(calc.adjustments.isNotEmpty)const SectionTitle('Корректировки'),
    for(var i=0;i<calc.adjustments.length;i++)SettingsRow(title:calc.adjustments[i].name,icon:Symbols.receipt_long_rounded,value:money(calc.adjustments[i].kopecks),onTap:editable?()=>refresh(()=>adjust(route,index:i)):null),
    if(editable)SettingsRow(title:'Добавить корректировку',icon:Symbols.add_rounded,onTap:()=>refresh(()=>adjust(route))),
    if(calc.unusedCredit>0)Padding(padding:const EdgeInsets.all(18),child:Caption('Неиспользованный зачёт: '+money(calc.unusedCredit))),
    SettingsRow(title:'Заметка',subtitle:calc.note.isEmpty?'Добавить комментарий':calc.note,icon:Symbols.edit_note_rounded,onTap:()=>refresh(()=>editNote(route))),
    const SizedBox(height:24),
   ]);
   return Scaffold(body:page);
  })));
 }
 Future<void> payment(BuildContext ctx)async{
  final target=calc;
  int? day=target.paymentDay;
  final result=await cashewSheet<String>(ctx,'Оплата',(s)=>StatefulBuilder(builder:(s,local)=>Column(
   crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Caption(calculationStatus(target)),
    const SizedBox(height:8),TextFont(text:money(target.total),fontSize:29,fontWeight:FontWeight.bold),
    if(target.paidOn!=null)Caption('Отмечено '+dateLabel(DateTime.parse(target.paidOn!))+' · '+money(target.paidAmount)),
    const SizedBox(height:16),
    DropdownButtonFormField<int>(value:day??0,isExpanded:true,decoration:const InputDecoration(labelText:'Срок оплаты'),
     items:[const DropdownMenuItem(value:0,child:Text('Не задан')),for(var i=1;i<=31;i++)DropdownMenuItem(value:i,child:Text(i.toString()+' число'))],
     onChanged:(v)=>local(()=>day=v==0?null:v)),
    if(day!=null)Padding(padding:const EdgeInsets.only(top:8),child:Caption('До '+dateLabel(boundary(shiftPeriod(target.period,1),day!)))),
    const SizedBox(height:16),
    Primary('Сохранить срок',()=>Navigator.pop(s,'deadline')),
    if(target.complete&&!target.paid)...[
     const SizedBox(height:8),Primary('Отметить оплачено',()=>Navigator.pop(s,'paid'),icon:Symbols.check_rounded),
    ],
    if(target.paidAmount!=null)TextButton(onPressed:()=>Navigator.pop(s,'clear'),child:const Text('Снять отметку об оплате')),
   ])),subtitle:monthName(target.period));
  if(!mounted||result==null)return;
  if(result=='clear'){
   if(!ctx.mounted)return;
   final ok=await confirm(ctx,'Снять отметку об оплате?','Начисления останутся без изменений.');
   if(ok!=true||!mounted)return;
  }
  update((){
   target.paymentDay=day;
   if(result=='paid')target.markPaid(DateTime.now());
   if(result=='clear')target.clearPayment();
  });
  message(result=='paid'?'Оплата отмечена':result=='clear'?'Отметка снята':'Срок оплаты сохранён');
 }
 Future<void> editNote(BuildContext ctx)async{
  if(!editable){await unlock(ctx);if(!editable||!mounted||!ctx.mounted)return;}
  final target=calc;
  String draft=target.note;
  final result=await cashewSheet<bool>(ctx,'Заметка',(s)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   TextFormField(initialValue:draft,maxLines:4,maxLength:1000,decoration:const InputDecoration(labelText:'Комментарий'),onChanged:(v)=>draft=v),
   const SizedBox(height:12),Primary('Сохранить',()=>Navigator.pop(s,true)),
  ]),subtitle:monthName(target.period));
  if(result==true&&mounted){update(()=>target.note=draft.trim());message('Заметка сохранена');}
 }
 Future<void> homeSettings(BuildContext ctx)async{
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>StatefulBuilder(builder:(route,local){
   Widget row(String title,IconData icon,bool value,ValueChanged<bool> changed)=>SettingsContainer(title:title,icon:icon,
    onTap:(){update(()=>changed(!value));local((){});},afterWidget:Switch(value:value,onChanged:(v){update(()=>changed(v));local((){});}));
   return Scaffold(body:CashewPage(title:'Настройка главной',backButton:true,children:[
    const SettingsHeader(title:'Блоки главной страницы'),
    row('Начисления',Symbols.receipt_long_rounded,ledger.showHomeCharges,(v)=>ledger.showHomeCharges=v),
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
 Widget meterFields(Charge c,StateSetter local,{bool editPrevious=false,bool showIdentity=true}){
  void change(VoidCallback f){local(f);}
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   if(showIdentity)...[
    Row(children:[ServiceGlyph(icon:c.icon,color:c.color),const SizedBox(width:12),Expanded(child:TextFont(text:c.name,fontSize:17,fontWeight:FontWeight.bold))]),
    const SizedBox(height:12),
   ],
   Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Expanded(child:editPrevious?
     NumericField(key:ValueKey(c.id+'-previous'),label:'Предыдущие',value:c.previous,onChanged:(v)=>change(()=>c.previous=v),
      error:c.previous.isNotEmpty&&scaled(c.previous,3)==null?'Проверьте число':null):
     Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Caption('Предыдущие'),const SizedBox(height:10),
      TextFont(text:c.previous+' '+c.unit,fontSize:18,fontWeight:FontWeight.bold,maxLines:2),
     ])),
    const SizedBox(width:12),
    Expanded(child:NumericField(key:ValueKey(c.id+'-current'),label:'Текущие',value:c.current,onChanged:(v)=>change(()=>c.current=v),
     error:c.current.isNotEmpty&&c.usage==null?'Проверьте показание':null))]),
   const SizedBox(height:8),Caption('Расход: '+quantity(c.usage)+' '+c.unit),
   const SizedBox(height:8),const Divider(),
  ]);
 }
 Charge copyCharge(Charge c)=>Charge.fromJson(c.toJson());
 bool validInput(Charge c){
  if(c.kind=='meter'){
   if(c.previous.isNotEmpty&&scaled(c.previous,3)==null)return false;
   if(c.current.isNotEmpty&&c.usage==null)return false;
  }
  if(c.kind=='manual'&&c.current.isNotEmpty&&scaled(c.current,2)==null)return false;
  if(c.kind=='quantity'&&c.current.isNotEmpty&&scaled(c.current,3)==null)return false;
  return c.kind=='manual'||c.rate.isEmpty||scaled(c.rate,c.kind=='fixed'?2:4)!=null;
 }
 void applyCharge(Charge target,Charge draft){
  target.previous=draft.previous;target.current=draft.current;target.rate=draft.rate;
 }
 Future<void> readings(BuildContext ctx)async{
  if(!editable){await unlock(ctx);if(!editable||!mounted||!ctx.mounted)return;}
  final target=calc;
  final originals=target.lines.where((x)=>x.kind=='meter').toList();
  final drafts=originals.map(copyCharge).toList();
  final missingPrevious=originals.where((c)=>c.previous.isEmpty).map((c)=>c.id).toSet();
  final accepted=await cashewSheet<bool>(ctx,'Показания счётчиков',(s)=>StatefulBuilder(builder:(s,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   if(drafts.isEmpty)const Caption('Нет услуг с расчётом по счётчикам'),
   for(final c in drafts)meterFields(c,local,editPrevious:missingPrevious.contains(c.id)),
   Primary('Сохранить',()=>Navigator.pop(s,true),icon:Symbols.check_rounded,disabled:drafts.isEmpty||drafts.any((c)=>!validInput(c))),
  ])),subtitle:monthName(period)+' · '+dateLabel(target.end));
  if(accepted==true&&mounted){update((){for(var i=0;i<originals.length;i++)applyCharge(originals[i],drafts[i]);});message('Показания сохранены');}
 }
 Future<void> lineSheet(BuildContext ctx,Charge c)async{
  final edit=await cashewSheet<bool>(ctx,c.name,(s)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   TextFont(text:money(c.amount),fontSize:29,fontWeight:FontWeight.bold),
   const SizedBox(height:14),
   if(c.kind=='meter')...[
    detailValue('Предыдущие показания',c.previous.isEmpty?'—':c.previous+' '+c.unit),
    detailValue('Текущие показания',c.current.isEmpty?'—':c.current+' '+c.unit),
   ],
   if(c.kind=='meter'||c.kind=='quantity')...[
    detailValue('Расход',quantity(c.usage)+' '+c.unit),
    detailValue('Тариф',rateLabel(c)),
   ],
   if(c.kind=='fixed')detailValue('Фиксированная сумма',money(c.amount)),
   if(c.kind=='manual')detailValue('Сумма из квитанции',money(c.amount)),
   const SizedBox(height:16),
   Primary(editable?'Изменить':'Редактировать месяц',()=>Navigator.pop(s,true),icon:Symbols.edit_rounded),
  ]),subtitle:monthName(period));
  if(edit!=true||!mounted||!ctx.mounted)return;
  if(!editable){await unlock(ctx);if(!editable||!mounted||!ctx.mounted)return;}
  final draft=copyCharge(c);
  final accepted=await cashewSheet<bool>(ctx,'Редактировать начисление',(s)=>StatefulBuilder(builder:(s,local){
   void change(VoidCallback f){local(f);}
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(draft.kind=='meter')meterFields(draft,local,editPrevious:true,showIdentity:false),
    if(['manual','quantity'].contains(draft.kind))NumericField(label:draft.kind=='manual'?'Сумма, ₽':'Количество, '+draft.unit,
     value:draft.current,onChanged:(v)=>change(()=>draft.current=v),error:draft.current.isNotEmpty&&scaled(draft.current,draft.kind=='manual'?2:3)==null?'Проверьте число':null),
    if(draft.kind!='manual')NumericField(label:draft.kind=='fixed'?'Сумма, ₽':'Тариф, ₽ / '+draft.unit,value:draft.rate,onChanged:(v)=>change(()=>draft.rate=v),
     error:draft.rate.isNotEmpty&&scaled(draft.rate,draft.kind=='fixed'?2:4)==null?'Проверьте тариф':null),
    const SizedBox(height:16),TextFont(text:money(draft.amount),fontSize:29,fontWeight:FontWeight.bold),
    const SizedBox(height:14),Primary('Сохранить',()=>Navigator.pop(s,true),icon:Symbols.check_rounded,disabled:!validInput(draft)),
   ]);
  }),subtitle:c.name+' · '+monthName(period));
  if(accepted==true&&mounted){update(()=>applyCharge(c,draft));message('Начисление сохранено');}
 }
 Widget detailValue(String label,String value)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Row(children:[
  Expanded(child:Caption(label)),const SizedBox(width:12),Flexible(child:TextFont(text:value,fontSize:15,fontWeight:FontWeight.bold,textAlign:TextAlign.end,maxLines:3)),
 ]));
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
 Widget history(BuildContext ctx)=>HistoryPage(ledger:ledger,selectedPeriod:period,onOpen:selectPeriod,onOpenCalculation:(p)=>openPeriodCalculation(ctx,p),actions:const [],onMessage:message,pageKey:pageKeys[1]);
 Widget statistics(BuildContext ctx)=>StatisticsPage(ledger:ledger,actions:pageActions(ctx),onPeriod:(p)=>openPeriodCalculation(ctx,p),pageKey:pageKeys[2]);
 Future<void> finishOnboarding(Ledger next)async{
  if(widget.prefs!=null&&!(await widget.prefs!.setString(storageKey,next.encode())))throw StateError('Не удалось сохранить данные');
  if(mounted)setState((){ledger=next;period=duePeriod();calc=ledger.open(period);onboarding=false;tab=0;unlocked=false;});
 }
 Widget more(BuildContext ctx)=>CashewPage(key:pageKeys[3],title:'Ещё',children:[
  const SettingsHeader(title:'Управление'),
  SettingsRow(title:'Услуги и тарифы',subtitle:'Состав начислений и история тарифов',icon:Symbols.category_rounded,onTap:()=>services(ctx)),
  const SettingsHeader(title:'Приложение'),
  SettingsRow(title:'Расчётный цикл и оплата',subtitle:'Показания: '+ledger.cycleDay.toString()+' число'+(ledger.paymentDay==null?'':' · Оплата: '+ledger.paymentDay.toString()+' число'),icon:Symbols.calendar_month_rounded,onTap:()=>cycle(ctx)),
  SettingsRow(title:'Настройки',icon:Symbols.settings_rounded,onTap:()=>menu(ctx)),
  SettingsRow(title:'Резервные копии',subtitle:'Экспорт и восстановление',icon:Symbols.backup_rounded,onTap:()=>backup(ctx)),
 ]);
 Future<void> menu(BuildContext ctx)async{
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>SettingsPage(ledger:ledger,
   onChange:(){if(mounted)update((){});},
   onCycle:cycle,onServices:services,onBackup:backup)));
 }
 Future<void> cycle(BuildContext ctx)async{
  int day=ledger.cycleDay;
  int? paymentDay=ledger.paymentDay;
  await cashewSheet(ctx,'Расчётный цикл и оплата',(s)=>StatefulBuilder(builder:(s,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const Caption('День снятия показаний и расчёта. Название месяца соответствует началу интервала.'),
   const SizedBox(height:12),DropdownButtonFormField<int>(value:day,decoration:const InputDecoration(labelText:'Расчётный день'),
    items:[for(var i=1;i<=31;i++)DropdownMenuItem(value:i,child:Text(i.toString()+' число'))],onChanged:(v)=>local(()=>day=v!)),
   const SizedBox(height:12),DropdownButtonFormField<int>(value:paymentDay??0,isExpanded:true,decoration:const InputDecoration(labelText:'День оплаты'),
    items:[const DropdownMenuItem(value:0,child:Text('Не задан')),for(var i=1;i<=31;i++)DropdownMenuItem(value:i,child:Text(i.toString()+' число'))],
    onChanged:(v)=>local(()=>paymentDay=v==0?null:v)),
   const SizedBox(height:12),Caption(monthName(period)+': '+dateLabel(boundary(period,day))+' — '+dateLabel(boundary(shiftPeriod(period,1),day))),
   if(paymentDay!=null)Caption('Срок оплаты: '+dateLabel(boundary(shiftPeriod(period,1),paymentDay!))),
   const SizedBox(height:12),const Caption('Существующие месяцы сохраняют прежние границы. Изменение действует на новые расчёты.'),
   const SizedBox(height:16),Primary('Сохранить',(){update((){ledger.cycleDay=day;ledger.paymentDay=paymentDay;if(!calc.hasInput)calc.paymentDay=paymentDay;});Navigator.pop(s);})])));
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
