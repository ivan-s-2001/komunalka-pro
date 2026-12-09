import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komunalka_flutter/domain.dart';
import 'package:komunalka_flutter/main.dart';
import 'package:komunalka_flutter/ui.dart';
import 'package:komunalka_flutter/expenses.dart';
import 'package:komunalka_flutter/serviceAppearance.dart';

void main(){
 testWidgets('service and expense editors share identity controls and independent search',(t)async{
  t.view.physicalSize=const Size(390,844);t.view.devicePixelRatio=1;
  addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
  final l=Ledger.empty();
  await t.pumpWidget(Komunalka(ledger:l));await t.pumpAndSettle();
  await t.tap(find.widgetWithText(NavigationDestination,'Расходы'));await t.pumpAndSettle();
  await t.enterText(find.byType(TextFormField).first,'вода');await t.pumpAndSettle();
  await t.tap(find.text('Разовые'));await t.pumpAndSettle();
  expect(t.widget<EditableText>(find.byType(EditableText).first).controller.text,'');
  await t.tap(find.byTooltip('Добавить расход'));await t.pumpAndSettle();
  expect(find.byType(ExpenseEditor),findsOneWidget);
  expect(find.byType(ServiceIdentityEditor),findsOneWidget);
  await t.binding.handlePopRoute();await t.pumpAndSettle();
  await t.tap(find.text('Услуги'));await t.pumpAndSettle();
  expect(t.widget<EditableText>(find.byType(EditableText).first).controller.text,'вода');
  expect(t.takeException(),isNull);
 });

 test('summary exposes consumption without meter readings or rate',(){
  final c=Charge(id:'water',name:'Вода',kind:'meter',unit:'м³',icon:'water_drop',color:0xff609add,rate:'110',previous:'116',current:'122');
  expect(chargeSummary(c),'6 м³');
  c.current='';
  expect(chargeSummary(c),'Расход не указан');
 });
 testWidgets('calculation opens directly from history and keeps history on back',(t)async{
  t.view.physicalSize=const Size(390,844);t.view.devicePixelRatio=1;
  addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
  final l=Ledger.empty();
  final c=l.open(shiftPeriod(duePeriod(),-1));
  c.lines.first.rate='11500';
  for(final line in c.lines.where((x)=>x.kind=='meter')){line.previous='10';line.current='12';line.rate='10';}
  await t.pumpWidget(Komunalka(ledger:l));await t.pumpAndSettle();
  await t.tap(find.widgetWithText(NavigationDestination,'История'));await t.pumpAndSettle();
  await t.tap(find.text(monthNames[int.parse(c.period.substring(5))-1]));await t.pumpAndSettle();
  expect(find.text(monthName(c.period)),findsWidgets);
  expect(find.text('Показания счётчиков'),findsNothing);
  expect(find.byTooltip('Ввести показания'),findsOneWidget);
  expect(find.text('Начисления'),findsOneWidget);
  await t.binding.handlePopRoute();await t.pumpAndSettle();
  expect(t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,1);
  expect(t.takeException(),isNull);
 });
 testWidgets('closing readings does not commit draft changes',(t)async{
  t.view.physicalSize=const Size(390,844);t.view.devicePixelRatio=1;
  addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
  final l=Ledger.empty(),p=duePeriod();
  final c=l.open(p);
  final meter=c.lines.firstWhere((x)=>x.kind=='meter');
  meter.previous='10';
  await t.pumpWidget(Komunalka(ledger:l));await t.pumpAndSettle();
  await t.ensureVisible(find.byTooltip('Внести показания'));await t.tap(find.byTooltip('Внести показания'));await t.pumpAndSettle();
  await t.enterText(find.byType(TextFormField).first,'12');await t.pumpAndSettle();
  expect(meter.current,isEmpty);
  await t.tap(find.byTooltip('Закрыть'));await t.pumpAndSettle();
  expect(meter.current,isEmpty);
  expect(t.takeException(),isNull);
 });
 testWidgets('initial previous reading remains editable after first digit',(t)async{
  t.view.physicalSize=const Size(390,844);t.view.devicePixelRatio=1;
  addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(Komunalka(ledger:Ledger.empty()));await t.pumpAndSettle();
  await t.ensureVisible(find.byTooltip('Внести показания'));await t.tap(find.byTooltip('Внести показания'));await t.pumpAndSettle();
  final field=find.byType(TextFormField).first;
  await t.enterText(field,'1');await t.pumpAndSettle();
  expect(t.widget<EditableText>(find.descendant(of:field,matching:find.byType(EditableText))).controller.text,'1');
  await t.enterText(field,'123');await t.pumpAndSettle();
  expect(t.widget<EditableText>(find.descendant(of:field,matching:find.byType(EditableText))).controller.text,'123');
  expect(t.takeException(),isNull);
 });
}
