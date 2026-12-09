import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komunalka_flutter/domain.dart';
import 'package:komunalka_flutter/main.dart';
import 'package:komunalka_flutter/cashew/navigationSidebar.dart';

void main(){
 testWidgets('wide layout uses Cashew sidebar and opens history',(tester)async{
  tester.view.physicalSize=const Size(1200,850);tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(Komunalka(ledger:Ledger.empty()));
  await tester.pumpAndSettle();
  expect(find.byType(UtilitySidebar),findsOneWidget);
  expect(find.byType(NavigationBar),findsNothing);
  await tester.tap(find.byTooltip('История'));await tester.pumpAndSettle();
  expect(tester.widget<UtilitySidebar>(find.byType(UtilitySidebar)).index,1);
  expect(find.text('Пока нет расчётов'),findsOneWidget);
  expect(tester.takeException(),isNull);
 });
 testWidgets('selecting the current tab returns to start',(tester)async{
  tester.view.physicalSize=const Size(390,844);tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  final ledger=Ledger.empty();
  final calculation=ledger.open(duePeriod());
  for(var i=0;i<10;i++){calculation.lines.add(Charge(id:'test'+i.toString(),name:'Услуга '+i.toString(),kind:'fixed',unit:'мес.',icon:'key',color:0xff7086ae,rate:'1'));}
  await tester.pumpWidget(Komunalka(ledger:ledger));
  await tester.pumpAndSettle();
  final scroll=tester.widget<CustomScrollView>(find.byType(CustomScrollView).first).controller!;
  await tester.drag(find.byType(CustomScrollView).first,const Offset(0,-260));await tester.pumpAndSettle();
  expect(scroll.offset,greaterThan(0));
  await tester.tap(find.widgetWithText(NavigationDestination,'Главная'));await tester.pumpAndSettle();
  expect(scroll.offset,closeTo(0,1));
  expect(tester.takeException(),isNull);
 });
}
