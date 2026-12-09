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
  expect(find.text('Показания счётчиков'),findsOneWidget);
  expect(find.text('Расчёт'),findsWidgets);
  await tester.ensureVisible(find.byTooltip('Ввести показания'));await tester.tap(find.byTooltip('Ввести показания'));await tester.pumpAndSettle();
  expect(find.byType(TextFormField),findsWidgets);
  await tester.tap(find.byTooltip('Закрыть'));await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(NavigationDestination,'История'));await tester.pumpAndSettle();
  expect(find.text('Пока нет расчётов'),findsOneWidget);
  expect(tester.takeException(),isNull);
 });
}
