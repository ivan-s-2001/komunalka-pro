import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komunalka_flutter/domain.dart';
import 'package:komunalka_flutter/main.dart';
import 'package:komunalka_flutter/onboarding.dart';
import 'package:komunalka_flutter/ui.dart';
import 'package:komunalka_flutter/cashew/globalSnackbar.dart';

void main(){
 test('UI preferences survive JSON round trip and old copies use defaults',(){
  final l=Ledger.empty()..numberAnimation=false..compactHeaders=true..closeHaptics=false;
  final restored=Ledger.decode(l.encode());
  expect(restored.numberAnimation,false);expect(restored.compactHeaders,true);expect(restored.closeHaptics,false);
  final empty=Ledger.decode(Ledger.empty().encode());expect(empty.numberAnimation,true);expect(empty.compactHeaders,false);
 });
 testWidgets('onboarding completes once and opens the utility app',(tester)async{
  tester.view.physicalSize=const Size(390,844);tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(Komunalka(ledger:Ledger.empty(),firstLaunch:true));
  await tester.pumpAndSettle();
  expect(find.byType(Onboarding),findsOneWidget);
  await tester.tap(find.byTooltip('Следующий шаг'));await tester.pumpAndSettle();
  expect(find.text('Расчётный цикл'),findsOneWidget);
  await tester.tap(find.byTooltip('Следующий шаг'));await tester.pumpAndSettle();
  await tester.tap(find.text('Начать'));await tester.pumpAndSettle();
  expect(find.byType(Onboarding),findsNothing);
  expect(find.byType(NavigationBar),findsOneWidget);
  expect(tester.takeException(),isNull);
 });
 testWidgets('global snackbar drains its queue and removes invisible overlay',(tester)async{
  final key=GlobalKey<GlobalSnackbarState>();
  await tester.pumpWidget(MaterialApp(theme:cashewTheme(const Color(0xff1b447a),Brightness.light),
   home:Scaffold(body:Stack(children:[Positioned(top:0,left:0,right:0,child:GlobalSnackbar(key:key))]))));
  key.currentState!.post(SnackbarMessage(title:'Первое',timeout:const Duration(milliseconds:1500)));
  key.currentState!.post(SnackbarMessage(title:'Второе',timeout:const Duration(milliseconds:1500)));
  await tester.pump();await tester.pump(const Duration(milliseconds:1300));
  expect(find.text('Первое'),findsOneWidget);
  await tester.pump(const Duration(milliseconds:300));await tester.pump(const Duration(milliseconds:200));await tester.pump();
  expect(find.text('Второе'),findsOneWidget);
  await tester.pump(const Duration(seconds:2));await tester.pump(const Duration(seconds:3));await tester.pumpAndSettle();
  expect(find.text('Второе'),findsNothing);
  expect(tester.takeException(),isNull);
 });
}
