// GPL-3.0. Render actual Flutter widget frames (not browser mockups).
// Run separately: flutter test --update-goldens tool/visual_review_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:komunalka_flutter/domain.dart';
import 'package:komunalka_flutter/main.dart';
import 'package:komunalka_flutter/ui.dart';
import 'package:komunalka_flutter/serviceEditor.dart';
import 'package:komunalka_flutter/expenses.dart';
import 'package:komunalka_flutter/adjustmentEditor.dart';
import 'package:komunalka_flutter/cashew/navigationSidebar.dart';

const captureKey=ValueKey('review-boundary');
Future<void> loadFonts()async{
 // Flutter tests otherwise use Ahem, a deliberately nonrepresentative font.
 final regular=Platform.environment['REVIEW_FONT_REGULAR'];
 final bold=Platform.environment['REVIEW_FONT_BOLD'];
 if(regular==null||bold==null)throw StateError('Set REVIEW_FONT_REGULAR and REVIEW_FONT_BOLD to Roboto font files.');
 final roboto=FontLoader('Roboto')
   ..addFont(File(regular).readAsBytes().then((b)=>ByteData.sublistView(b)))
   ..addFont(File(bold).readAsBytes().then((b)=>ByteData.sublistView(b)));
 await roboto.load();
 final fonts=jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
 for(final family in fonts){
  final name=family['family'] as String;
  if(!name.contains('Material')&&name!='Inter')continue;
  final loader=FontLoader(name);
  for(final entry in family['fonts'] as List){loader.addFont(rootBundle.load(entry['asset'] as String));}
  await loader.load();
 }
}
Ledger fixture(String theme){
 final l=Ledger.empty()..theme=theme;
 final p=duePeriod();
 for(final svc in l.services){
  svc.rates[shiftPeriod(p,-5)]=switch(svc.id){
   'rent'=>'11500','electricity'=>'6.30','hotWater'=>'110','coldWater'=>'54.25',_=>'0'};
 }
 for(int offset=-5;offset<=0;offset++){
  final month=shiftPeriod(p,offset),c=l.open(month);
  for(final line in c.lines){
   if(line.kind!='meter')continue;
   final n=line.id=='electricity'?9500+(offset+5)*121:200+(offset+5)*7;
   line.previous=n.toString();line.current=(n+(line.id=='electricity'?121:line.id=='hotWater'?6:7)).toString();
  }
  if(offset==-2)c.adjustments.add(Adjustment('Согласованный вычет',-50000));
 }
 l.putExpense(Expense(id:'fixture-repair',name:'Ремонт кухни',date:DateTime.now().toIso8601String(),amount:3000000,approved:3000000,status:'approved',start:p,parameter:400000));
 l.commitCredits(l.open(p));
 l.putExpense(Expense(id:'fixture-lock',name:'Замена замка',date:DateTime.now().toIso8601String(),amount:350000));
 return l;
}
Future<void> snap(WidgetTester t,String name)async{
 await t.pumpAndSettle();
 expect(t.takeException(),isNull,reason:'Flutter render failure before '+name);
 await expectLater(find.byKey(captureKey),matchesGoldenFile('visual_review/'+name+'.png'));
}
void setup(WidgetTester t,Size size,{double scale=1}){
 t.view.physicalSize=size;t.view.devicePixelRatio=1;
 t.platformDispatcher.textScaleFactorTestValue=scale;
 addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
 addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}
Widget wrap(Widget child)=>RepaintBoundary(key:captureKey,child:child);
Future<void> tab(WidgetTester t,String title)async{
 if(find.byType(UtilitySidebar).evaluate().isNotEmpty){await t.tap(find.byTooltip(title));}
 else{await t.tap(find.widgetWithText(NavigationDestination,title));}
 await t.pumpAndSettle();
}
Widget editorHost(Widget screen,String theme)=>wrap(MaterialApp(
 locale:const Locale('ru'),supportedLocales:const [Locale('ru')],
 localizationsDelegates:GlobalMaterialLocalizations.delegates,
 debugShowCheckedModeBanner:false,theme:cashewTheme(const Color(0xff1b447a),theme=='dark'?Brightness.dark:Brightness.light),home:screen));
void main(){
 setUpAll(loadFonts);
 const profiles={'compact':Size(320,640),'phone':Size(390,844),'wide':Size(1200,850)};
 for(final profile in profiles.entries){
  for(final theme in ['light','dark']){
   final tag=profile.key+'-'+theme;
   testWidgets(tag+' main, history, statistics',(t)async{
    setup(t,profile.value);
    await t.pumpWidget(wrap(Komunalka(ledger:fixture(theme))));
    await snap(t,tag+'-01-home');
    await t.drag(find.byType(CustomScrollView).first,const Offset(0,-120));await snap(t,tag+'-01-home-scroll');
    await tab(t,'Главная');
    await tab(t,'История');await snap(t,tag+'-02-history');
    final historyRow=find.text(monthNames[int.parse(duePeriod().substring(5))-1]).first;
    await t.ensureVisible(historyRow);await t.tap(historyRow);await snap(t,tag+'-02-history-detail');
    await t.binding.handlePopRoute();await t.pumpAndSettle();
    await tab(t,'Расходы');await snap(t,tag+'-02-expenses');
    await t.ensureVisible(find.text('Разовые'));await t.tap(find.text('Разовые'));await snap(t,tag+'-02-one-off');
    await tab(t,'Аналитика');await snap(t,tag+'-03-statistics');
    await tab(t,'Ещё');await snap(t,tag+'-03-more');
   });
   testWidgets(tag+' settings and meter sheet',(t)async{
    setup(t,profile.value);
    await t.pumpWidget(wrap(Komunalka(ledger:fixture(theme))));
    await t.pumpAndSettle();
    final calculation=find.byTooltip('Открыть расчёт');
    if(calculation.evaluate().isEmpty){await t.scrollUntilVisible(calculation,120,scrollable:find.byType(Scrollable).first);}
    await t.ensureVisible(calculation);await t.tap(calculation);await t.pumpAndSettle();
    final edit=find.byTooltip('Ввести показания');
    if(edit.evaluate().isEmpty){
     await t.scrollUntilVisible(edit,120,scrollable:find.byType(Scrollable).first);
    }
    await t.ensureVisible(edit);await t.tap(edit);await snap(t,tag+'-04-readings');
    await t.tap(find.byTooltip('Закрыть'));await t.pumpAndSettle();
    await t.binding.handlePopRoute();await t.pumpAndSettle();
    await tab(t,'Ещё');
    await t.ensureVisible(find.text('Настройки'));await t.tap(find.text('Настройки'));await snap(t,tag+'-05-settings');
   });
   testWidgets(tag+' services, catalog, editor and adjustment',(t)async{
    setup(t,profile.value);
    final l=fixture(theme);
    await t.pumpWidget(editorHost(ServicesPage(ledger:l,onChange:(){}),theme));
    await snap(t,tag+'-06-services');
    await t.pumpWidget(const SizedBox.shrink());await t.pumpAndSettle();
    await t.pumpWidget(editorHost(const ServiceCatalog(),theme));
    await snap(t,tag+'-07-catalog');
    await t.pumpWidget(const SizedBox.shrink());await t.pumpAndSettle();
    await t.pumpWidget(editorHost(ServiceEditor(ledger:l,original:l.services[1]),theme));
    await snap(t,tag+'-08-service-editor');
    await t.tap(find.byTooltip('Выбрать иконку'));await snap(t,tag+'-08-icon-picker');
    await t.tap(find.byTooltip('Закрыть'));await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox.shrink());await t.pumpAndSettle();
    await t.pumpWidget(editorHost(AdjustmentEditor(period:duePeriod(),original:Adjustment('Согласованный вычет',-50000)),theme));
    await snap(t,tag+'-09-adjustment');
    await t.pumpWidget(const SizedBox.shrink());await t.pumpAndSettle();
    await t.pumpWidget(editorHost(ExpenseEditor(ledger:l,original:Expense(id:'r',name:'Ремонт',date:DateTime.now().toIso8601String(),amount:3000000,approved:3000000,status:'approved',start:duePeriod(),parameter:400000)),theme));
    await snap(t,tag+'-09-expense-editor');
   });
  }
 }
 testWidgets('phone first-launch onboarding',(t)async{
  setup(t,const Size(390,844));
  await t.pumpWidget(wrap(Komunalka(ledger:Ledger.empty()..theme='light',firstLaunch:true)));
  await snap(t,'phone-light-10-onboarding');
  await t.tap(find.byTooltip('Следующий шаг'));await snap(t,'phone-light-11-cycle');
  await t.tap(find.byTooltip('Следующий шаг'));await snap(t,'phone-light-12-restore');
 });
 testWidgets('compact phone large text with long service name',(t)async{
  setup(t,const Size(320,640),scale:1.3);
  final l=fixture('light');
  final c=l.open(duePeriod());
  c.lines.add(Charge(id:'long',name:'Дополнительное содержание общего имущества многоквартирного дома',
   kind:'fixed',unit:'мес.',icon:'apartment',color:0xff7086ae,rate:'999999999.99'));
  await t.pumpWidget(wrap(Komunalka(ledger:l)));
  await snap(t,'compact-large-text-home');
  await t.ensureVisible(find.byTooltip('Открыть расчёт'));await t.tap(find.byTooltip('Открыть расчёт'));await t.pumpAndSettle();
  final row=find.text('Дополнительное содержание общего имущества многоквартирного дома');
  await t.scrollUntilVisible(row,150,scrollable:find.byType(Scrollable).first);
  await snap(t,'compact-large-text-long-service');
 });
}
