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
import 'expenses.dart';
import 'statistics.dart';
import 'history.dart';
import 'homeDashboard.dart';
import 'cashew/settingsContainers.dart';
import 'onboarding.dart';
import 'settings.dart';
import 'cashew/globalSnackbar.dart';
import 'cashew/saveBottomButton.dart';

// Preserve the storage key so v3 installations migrate in place.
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
 final pageKeys=List.generate(5,(_)=>GlobalKey<CashewPageState>());
 int? _themeAccent;
 ThemeData? _lightTheme,_darkTheme;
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
 void update(VoidCallback f,{bool calculation=false}){setState((){f();if(calculation){ledger.commitCredits(calc);}else{ledger.refreshCredits();}});save();}
 void selectPeriod(String p){if(!validPeriod(p)||p=='9999-12')return;setState((){period=p;calc=ledger.open(p);unlocked=false;tab=0;});}
 @override Widget build(BuildContext context){
  appStateSettings['accentColor']=ledger.accent;
  appStateSettings['numberCountUpAnimation']=ledger.numberAnimation;
  appStateSettings['forceSmallHeader']=ledger.compactHeaders;
  appStateSettings['closeNavigationHapticFeedback']=ledger.closeHaptics;
  if(_themeAccent!=ledger.accent){_themeAccent=ledger.accent;final seed=Color(ledger.accent);_lightTheme=cashewTheme(seed,Brightness.light);_darkTheme=cashewTheme(seed,Brightness.dark);}
  return MaterialApp(debugShowCheckedModeBanner:false,title:'Квартплата',
   locale:const Locale('ru'),supportedLocales:const [Locale('ru')],
   localizationsDelegates:GlobalMaterialLocalizations.delegates,
   navigatorKey:navigator,scaffoldMessengerKey:messenger,
   builder:(ctx,child)=>Stack(children:[if(child!=null)child,Positioned(top:0,left:0,right:0,child:Material(type:MaterialType.transparency,child:GlobalSnackbar(key:snackbar)))]),
   theme:_lightTheme,darkTheme:_darkTheme,
   themeMode:ledger.theme=='dark'?ThemeMode.dark:ledger.theme=='light'?ThemeMode.light:ThemeMode.system,
   home:Builder(builder:(ctx){
    if(onboarding)return Onboarding(onStart:(day)async{final next=Ledger.empty()..cycleDay=day;await finishOnboarding(next);},onRestore:()async{final next=await pickBackup();if(next==null)return false;await finishOnboarding(next);return true;});
    final wide=getWidthNavigationSidebar(ctx)>0;
    final content=FadeIndexedStack(index:tab,duration:kIsWeb?const Duration(milliseconds:180):Duration.zero,
     children:[home(ctx),history(ctx),ServicesPage(ledger:ledger,onChange:()=>update((){}),embedded:true,pageKey:pageKeys[2]),statistics(ctx),more(ctx)]);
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
  final overview=HomeMonthCard(calc:calc,onSelect:selectPeriod,onCalendar:()=>monthPicker(ctx),onDetails:()=>openCalculation(ctx));
  final trend=Column(children:[SectionTitle('Динамика',compact:true,action:()=>chooseTab(3),icon:Symbols.chevron_right_rounded,tooltip:'Аналитика'),HomeTrend(ledger:ledger,period:period,onTap:()=>chooseTab(3))]);
  return CashewPage(key:pageKeys[0],title:'Главная',largeHeader:false,contentTopSpacing:MediaQuery.sizeOf(ctx).height<700?6:12,contentBottomSpacing:16,actions:[
   IconButton(onPressed:()=>homeSettings(ctx),icon:const Icon(Symbols.more_vert_rounded),tooltip:'Настроить главную'),
  ],children:[
   LayoutBuilder(builder:(context,c){
    final height=MediaQuery.sizeOf(context).height-MediaQuery.paddingOf(context).vertical;
    final compact=height<700;
    final extraRows=(calc.allCredits.isNotEmpty?1:0)+(calc.adjustments.isNotEmpty?1:0);
    final limit=height>=810?(extraRows>1?3:4):height>=700?(extraRows>1?2:3):2;
    final ordered=[...calc.lines.where((l)=>l.id=='rent'),...calc.lines.where((l)=>l.id!='rent')];
    final show=ordered.length<=limit?ordered:ordered.take(limit-1).toList();
    final rest=ordered.skip(show.length).toList();
    final rows=Column(children:[
     SectionTitle('Расчёт',compact:true,actions:[
      if(calc.lines.any((c)=>c.kind=='meter'))IconButton(tooltip:'Внести показания',onPressed:()=>readings(ctx),icon:const Icon(Symbols.edit_rounded)),
      IconButton(tooltip:'Полный расчёт',onPressed:()=>openCalculation(ctx),icon:const Icon(Symbols.chevron_right_rounded)),
     ]),
     for(final line in show)ChargeRow(line:line,subtitle:chargeSummary(line),value:money(line.amount),compact:true,onTap:()=>lineSheet(ctx,line)),
     if(rest.isNotEmpty)LedgerRow(leading:ServiceGlyph(icon:'more',color:Theme.of(context).colorScheme.secondary.value,size:18),title:'Ещё '+rest.length.toString()+' '+serviceCountWord(rest.length),value:money(rest.any((l)=>l.amount==null)?null:rest.fold<int>(0,(sum,l)=>sum+l.amount!)),compact:true,onTap:()=>openCalculation(ctx)),
     if(calc.allCredits.isNotEmpty)LedgerRow(leading:const ServiceGlyph(icon:'repair',color:0xff789b82,size:18),title:calc.allCredits.length==1?calc.allCredits.first.name:'Компенсации',subtitle:calc.allCredits.length==1?'Компенсация':'',value:money(-calc.creditTotal),valueColor:creditColor(context),compact:true,onTap:()=>openCalculation(ctx)),
     if(calc.adjustments.isNotEmpty)LedgerRow(leading:ServiceGlyph(icon:'receipt',color:Theme.of(context).colorScheme.secondary.value,size:18),title:'Корректировки',value:money(calc.adjustments.fold<int>(0,(a,b)=>a+b.kopecks)),compact:true,onTap:()=>openCalculation(ctx)),
     if(calc.lines.isEmpty)SettingsRow(title:'Добавить услугу',icon:Symbols.add_rounded,onTap:()=>chooseTab(2)),
    ]);
    final left=Column(children:[overview,SizedBox(height:compact?0:4),rows]);
    if(!ledger.showHomeGraph)return Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),child:left));
    return c.maxWidth>=850?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:left),Expanded(child:trend)]):Column(children:[left,SizedBox(height:compact?0:12),trend]);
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
   final page=CashewPage(largeHeader:false,title:monthName(period),backButton:true,allowDismiss:true,actions:[
    IconButton(tooltip:'Поделиться расчётом',onPressed:calc.calculated?()=>report(route):null,icon:const Icon(Symbols.share_rounded)),
   ],footer:calc.previewCredits.isNotEmpty&&calc.complete?SaveBottomButton(label:'Сохранить расчёт',onTap:()=>refresh(()async{if(!editable){await unlock(route);if(!editable)return;}update((){},calculation:true);})):null,children:[
    LedgerSummary(amount:money(calc.total),label:dateLabel(calc.start)+' — '+dateLabel(calc.end),subtitle:calc.calculated?'':'Черновик'),
    if(!editable)SettingsRow(title:'Исторический расчёт',icon:Symbols.lock_rounded,onTap:()=>refresh(()=>unlock(route))),
    SectionTitle('Начисления',action:calc.lines.any((c)=>c.kind=='meter')?()=>refresh(()=>readings(route)):null,tooltip:'Ввести показания'),
    if(calc.lines.isEmpty)Padding(padding:const EdgeInsets.all(18),child:Primary('Добавить услугу',()=>refresh(()=>services(route)))),
    for(final c in calc.lines)ChargeRow(line:c,subtitle:chargeSummary(c),value:money(c.amount),onTap:()=>refresh(()=>lineSheet(route,c))),
    if(calc.allCredits.isNotEmpty)const SectionTitle('Компенсации'),
    for(final cr in calc.allCredits)LedgerRow(leading:const ServiceGlyph(icon:'repair',color:0xff789b82),title:cr.name,subtitle:calc.previewCredits.contains(cr)?'Предварительно':'',value:money(-cr.amount),valueColor:creditColor(route),onTap:()=>refresh(()=>openExpense(route,cr.expenseId))),
    if(calc.adjustments.isNotEmpty)const SectionTitle('Корректировки'),
    for(var i=0;i<calc.adjustments.length;i++)SettingsRow(title:calc.adjustments[i].name,icon:Symbols.receipt_long_rounded,value:money(calc.adjustments[i].kopecks),onTap:editable?()=>refresh(()=>adjust(route,index:i)):null),
    if(editable)SettingsRow(title:'Добавить корректировку',icon:Symbols.add_rounded,onTap:()=>refresh(()=>adjust(route))),
    if(calc.unusedCredit>0)Padding(padding:const EdgeInsets.all(18),child:Caption('Неиспользованный зачёт: '+money(calc.unusedCredit))),
    SettingsRow(title:'Заметка',subtitle:calc.note.isEmpty?null:calc.note,icon:Symbols.edit_note_rounded,onTap:()=>refresh(()=>editNote(route))),
    const SizedBox(height:24),
   ]);
   return Scaffold(body:page);
  })));
 }
 Future<void> openExpense(BuildContext ctx,String id)async{
  if(!ledger.expenses.any((e)=>e.id==id))return;
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>ExpenseDetail(ledger:ledger,id:id,onChange:()=>update((){}))));
 }
 Future<void> editNote(BuildContext ctx)async{
  if(!editable){await unlock(ctx);if(!editable||!mounted||!ctx.mounted)return;}
  final target=calc;
  String draft=target.note;
  final result=await cashewSheet<bool>(ctx,'Заметка',(s)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   TextFormField(initialValue:draft,maxLines:4,maxLength:1000,decoration:const InputDecoration(labelText:'Комментарий'),onChanged:(v)=>draft=v),
   const SizedBox(height:12),Primary('Сохранить',()=>Navigator.pop(s,true)),
  ]),subtitle:monthName(target.period));
  if(result==true&&mounted){update(()=>target.note=draft.trim(),calculation:true);message('Заметка сохранена');}
 }
 Future<void> homeSettings(BuildContext ctx)async{
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>StatefulBuilder(builder:(route,local){
   Widget row(String title,IconData icon,bool value,ValueChanged<bool> changed)=>SettingsContainer(title:title,icon:icon,
    onTap:(){update(()=>changed(!value));local((){});},afterWidget:Switch(value:value,onChanged:(v){update(()=>changed(v));local((){});}));
   return Scaffold(body:CashewPage(largeHeader:false,title:'Настройка главной',backButton:true,children:[
    const SettingsHeader(title:'Блоки главной страницы'),
    row('Динамика',Symbols.bar_chart_rounded,ledger.showHomeGraph,(v)=>ledger.showHomeGraph=v),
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
   const SizedBox(height:10),Caption('Расход: '+quantity(c.usage)+' '+c.unit),
   const SizedBox(height:12),const Divider(height:1),const SizedBox(height:16),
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
  if(accepted==true&&mounted){update((){for(var i=0;i<originals.length;i++)applyCharge(originals[i],drafts[i]);},calculation:true);message('Показания сохранены');}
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
    if(draft.kind=='quantity')const SizedBox(height:16),
    if(draft.kind!='manual')NumericField(label:draft.kind=='fixed'?'Сумма, ₽':'Тариф, ₽ / '+draft.unit,value:draft.rate,onChanged:(v)=>change(()=>draft.rate=v),
     error:draft.rate.isNotEmpty&&scaled(draft.rate,draft.kind=='fixed'?2:4)==null?'Проверьте тариф':null),
    const SizedBox(height:16),TextFont(text:money(draft.amount),fontSize:29,fontWeight:FontWeight.bold),
    const SizedBox(height:14),Primary('Сохранить',()=>Navigator.pop(s,true),icon:Symbols.check_rounded,disabled:!validInput(draft)),
   ]);
  }),subtitle:c.name+' · '+monthName(period));
  if(accepted==true&&mounted){update(()=>applyCharge(c,draft),calculation:true);message('Начисление сохранено');}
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
  if(result=='delete'&&index!=null){update(()=>target.adjustments.removeAt(index),calculation:true);}
  else if(result is Adjustment){update((){if(index==null){target.adjustments.add(result);}else{target.adjustments[index]=result;}},calculation:true);}
 }
 String reportText(){
  final lines=<String>['Квартплата за '+monthName(period),dateLabel(calc.start)+' — '+dateLabel(calc.end),''];
  for(final c in calc.lines){
   lines.add(c.name+': '+money(c.amount));
   if(c.kind=='meter')lines.add('  '+c.previous+' → '+c.current+' '+c.unit+'; '+description(c));
   else if(c.kind=='quantity')lines.add('  '+description(c));
  }
  for(final cr in calc.allCredits)lines.add(cr.name+': '+money(-cr.amount));
  for(final a in calc.adjustments)lines.add(a.name+': '+money(a.kopecks));
  if(calc.note.isNotEmpty)lines.add(calc.note);
  lines.add('Итого: '+money(calc.total));return lines.join('\n');
 }
 Future<void> report(BuildContext ctx)async{
  if(!calc.calculated)return;final text=reportText();
  await cashewSheet(ctx,'Поделиться расчётом',(s)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:getColor(s,'lightDarkAccentHeavyLight'),borderRadius:BorderRadius.circular(15)),
    child:TextFont(text:text,fontSize:15,selectableText:true)),
   const SizedBox(height:16),Primary('Отправить',()=>Share.share(text),icon:Symbols.share_rounded),
   TextButton.icon(onPressed:()async{await Clipboard.setData(ClipboardData(text:text));message('Расчёт скопирован');},
    icon:const Icon(Symbols.content_copy_rounded),label:const Text('Копировать текст'))]));
 }
 Widget history(BuildContext ctx)=>HistoryPage(ledger:ledger,selectedPeriod:period,onOpen:selectPeriod,onOpenCalculation:(p)=>openPeriodCalculation(ctx,p),actions:const [],onMessage:message,pageKey:pageKeys[1]);
 Widget statistics(BuildContext ctx)=>StatisticsPage(ledger:ledger,actions:pageActions(ctx),onPeriod:(p)=>openPeriodCalculation(ctx,p),pageKey:pageKeys[3]);
 Future<void> finishOnboarding(Ledger next)async{
  if(widget.prefs!=null&&!(await widget.prefs!.setString(storageKey,next.encode())))throw StateError('Не удалось сохранить данные');
  if(mounted)setState((){ledger=next;period=duePeriod();calc=ledger.open(period);onboarding=false;tab=0;unlocked=false;});
 }
 Widget more(BuildContext ctx)=>CashewPage(largeHeader:false,key:pageKeys[4],title:'Ещё',children:[
  SettingsRow(title:'Расчётный цикл',subtitle:ledger.cycleDay.toString()+' число',icon:Symbols.calendar_month_rounded,onTap:()=>cycle(ctx)),
  SettingsRow(title:'Настройки',icon:Symbols.settings_rounded,onTap:()=>menu(ctx)),
  SettingsRow(title:'Резервные копии',icon:Symbols.backup_rounded,onTap:()=>backup(ctx)),
 ]);
 Future<void> menu(BuildContext ctx)async{
  await Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>SettingsPage(ledger:ledger,
   onChange:(){if(mounted)update((){});},
   onCycle:cycle,onServices:services,onBackup:backup)));
 }
 Future<void> cycle(BuildContext ctx)async{
  int day=ledger.cycleDay;
  await cashewSheet(ctx,'Расчётный цикл',(s)=>StatefulBuilder(builder:(s,local)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const SizedBox(height:12),DropdownButtonFormField<int>(value:day,decoration:const InputDecoration(labelText:'Расчётный день'),
    items:[for(var i=1;i<=31;i++)DropdownMenuItem(value:i,child:Text(i.toString()+' число'))],onChanged:(v)=>local(()=>day=v!)),
   const SizedBox(height:12),Caption(monthName(period)+': '+dateLabel(boundary(period,day))+' — '+dateLabel(boundary(shiftPeriod(period,1),day))),
   const SizedBox(height:16),Primary('Сохранить',(){update((){ledger.cycleDay=day;});Navigator.pop(s);})])));
 }
 Future<void> services(BuildContext ctx)async{
  await Navigator.of(ctx).push<void>(MaterialPageRoute(builder:(_)=>ServicesPage(
   ledger:ledger,onChange:(){if(mounted)update((){});})));
 }
 Future<void> backup(BuildContext ctx)async{
  await cashewSheet(ctx,'Резервные копии',(s)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const Caption('Все данные хранятся на устройстве. Поддерживаются JSON-копии v1–v5.'),
   const SizedBox(height:14),Primary('Экспорт JSON',()async{
    try{await Share.shareXFiles([XFile.fromData(utf8.encode(ledger.encode()),mimeType:'application/json')],fileNameOverrides:['kvartplata-backup-v5.json']);}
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
