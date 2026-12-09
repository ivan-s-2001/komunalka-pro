import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komunalka_flutter/main.dart';
import 'package:komunalka_flutter/domain.dart';
import 'package:komunalka_flutter/homeDashboard.dart';
void main(){
 testWidgets('small phone keeps graph, rent and compensation above navigation',(t)async{
  t.view.physicalSize=const Size(320,640);t.view.devicePixelRatio=1;
  addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
  final l=Ledger.empty();final p=duePeriod();
  for(final service in l.services){service.rates[shiftPeriod(p,-1)]=service.id=='rent'?'11500':'10';}
  for(final month in [shiftPeriod(p,-1),p]){
   final c=l.open(month);
   for(final line in c.lines.where((x)=>x.kind=='meter')){line.previous='10';line.current='12';}
  }
  l.putExpense(Expense(id:'r',name:'Ремонт',date:DateTime.now().toIso8601String(),amount:3000000,approved:3000000,status:'approved',start:p,parameter:400000));l.commitCredits(l.open(p));
  await t.pumpWidget(Komunalka(ledger:l));await t.pumpAndSettle();
  expect(find.text('Аренда'),findsOneWidget);expect(find.text('Ремонт'),findsOneWidget);
  expect(find.text('Ещё 3 услуги'),findsOneWidget);
  expect(t.getBottomRight(find.byType(HomeTrend)).dy,lessThanOrEqualTo(t.getTopLeft(find.byType(NavigationBar)).dy));
  expect(t.takeException(),isNull);
 });

 testWidgets('compact header stays fixed and action remains accessible when scrolling',(t)async{
  t.view.physicalSize=const Size(390,500);t.view.devicePixelRatio=1;
  addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(Komunalka(ledger:Ledger.empty()));await t.pumpAndSettle();
  final header=find.descendant(of:find.byType(SliverAppBar),matching:find.text('Главная'));
  final action=find.byTooltip('Настроить главную');
  final before=t.getRect(header),button=t.getRect(action);
  await t.drag(find.byType(CustomScrollView).first,const Offset(0,-160));await t.pumpAndSettle();
  expect(t.getRect(header),before);expect(t.getRect(action),button);
  expect(before.right,lessThanOrEqualTo(button.left));
  expect(t.takeException(),isNull);
 });

 testWidgets('compact dashboard keeps compensation and trend visible, full calculation has all charges',(t)async{
  t.view.physicalSize=const Size(390,844);t.view.devicePixelRatio=1;
  addTearDown(t.view.resetPhysicalSize);addTearDown(t.view.resetDevicePixelRatio);
  final l=Ledger.empty();l.services.removeWhere((s)=>s.id!='rent');
  final p=duePeriod();l.services.first.rates[p]='12000';
  for(var i=0;i<7;i++){l.services.add(Service(id:'extra-'+i.toString(),name:'Услуга '+i.toString(),kind:'fixed',unit:'мес.',icon:'category',color:0xff7086ae,start:p,rates:{p:'100'}));}
  l.putExpense(Expense(id:'r',name:'Ремонт',date:DateTime.now().toIso8601String(),amount:3000000,approved:3000000,status:'approved',start:p,parameter:400000));
  await t.pumpWidget(Komunalka(ledger:l));await t.pumpAndSettle();
  expect(find.text('Ещё 5 услуг'),findsOneWidget);
  expect(find.text('Ремонт'),findsOneWidget);
  expect(find.byType(HomeTrend),findsOneWidget);
  expect(t.getBottomRight(find.byType(HomeTrend)).dy,lessThanOrEqualTo(t.getTopLeft(find.byType(NavigationBar)).dy));
  await t.tap(find.text('Ещё 5 услуг'));await t.pumpAndSettle();
  await t.scrollUntilVisible(find.text('Услуга 6'),150,scrollable:find.byType(Scrollable).first);
  expect(find.text('Услуга 6'),findsOneWidget);
  await t.binding.handlePopRoute();await t.pumpAndSettle();
  await t.tap(find.widgetWithText(NavigationDestination,'Расходы'));await t.pumpAndSettle();
  await t.ensureVisible(find.text('Разовые'));await t.tap(find.text('Разовые'));await t.pumpAndSettle();
  expect(find.text('Ремонт'),findsOneWidget);
  expect(find.text('Остаток компенсаций'),findsOneWidget);
  expect(l.remaining(l.expenses.single),3000000);
  expect(t.takeException(),isNull);
 });

 testWidgets('native home, tabs and readings sheet render', (tester) async{
  tester.view.physicalSize=const Size(390,844);
  tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(Komunalka(ledger:Ledger.empty()));
  await tester.pumpAndSettle();
  expect(find.text('Показания счётчиков'),findsNothing);
  expect(find.text('Расчёт'),findsOneWidget);
  expect(find.text('Оплата'),findsNothing);
  expect(find.byType(SliverAppBar),findsOneWidget);
  await tester.ensureVisible(find.byTooltip('Внести показания'));await tester.tap(find.byTooltip('Внести показания'));await tester.pumpAndSettle();
  expect(find.byType(TextFormField),findsWidgets);
  await tester.tap(find.byTooltip('Закрыть'));await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(NavigationDestination,'История'));await tester.pumpAndSettle();
  expect(find.text('Пока нет расчётов'),findsOneWidget);
  expect(tester.takeException(),isNull);
 });

 testWidgets('Cashew page keeps scroll and back returns to main tab', (tester) async{
  tester.view.physicalSize=const Size(390,500);
  tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  final ledger=Ledger.empty();
  final calculation=ledger.open(duePeriod());
  for(var i=0;i<10;i++){calculation.lines.add(Charge(id:'test'+i.toString(),name:'Услуга '+i.toString(),kind:'fixed',unit:'мес.',icon:'key',color:0xff7086ae,rate:'1'));}
  await tester.pumpWidget(Komunalka(ledger:ledger));
  await tester.pumpAndSettle();
  await tester.drag(find.byType(CustomScrollView).first,const Offset(0,-300));await tester.pumpAndSettle();
  final scroll= tester.widget<CustomScrollView>(find.byType(CustomScrollView).first).controller!;
  final offset=scroll.offset;
  expect(offset,greaterThan(0));
  await tester.tap(find.widgetWithText(NavigationDestination,'История'));await tester.pumpAndSettle();
  await tester.binding.handlePopRoute();await tester.pumpAndSettle();
  expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,0);
  expect(scroll.offset,closeTo(offset,1));
  expect(tester.takeException(),isNull);
 });
}
