import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komunalka_flutter/main.dart';
import 'package:komunalka_flutter/domain.dart';
void main(){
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
