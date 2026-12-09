import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komunalka_flutter/domain.dart';
import 'package:komunalka_flutter/serviceEditor.dart';
import 'package:komunalka_flutter/ui.dart';
import 'package:komunalka_flutter/cashew/textInput.dart';

void main(){
 testWidgets('service editor saves a new fixed service and preserves existing ledger', (tester) async{
  tester.view.physicalSize=const Size(390,844);
  tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  final l=Ledger.empty();
  Service? result;
  await tester.pumpWidget(MaterialApp(theme:cashewTheme(const Color(0xff1b447a),Brightness.light),
    home:Builder(builder:(ctx)=>Scaffold(body:TextButton(onPressed:()async{
      result=await Navigator.push<Service>(ctx,MaterialPageRoute(builder:(_)=>ServiceEditor(
       ledger:l,template:const ['Интернет','fixed','мес.','wifi'])));
     },child:const Text('Открыть'))))));
  await tester.tap(find.text('Открыть'));await tester.pumpAndSettle();
  expect(find.text('Интернет'),findsWidgets);
  final input=find.byWidgetPredicate((w)=>w is TextInput&&w.labelText=='Сумма / тариф, ₽');
  await tester.ensureVisible(input);
  await tester.enterText(find.descendant(of:input,matching:find.byType(TextFormField)),'650');
  await tester.testTextInput.receiveAction(TextInputAction.done);await tester.pumpAndSettle();
  await tester.tap(find.text('Добавить услугу').last);await tester.pumpAndSettle();
  expect(result?.name,'Интернет');expect(result?.rateAt(duePeriod()),'650');
  expect(l.services.length,4);expect(tester.takeException(),isNull);
 });
}
