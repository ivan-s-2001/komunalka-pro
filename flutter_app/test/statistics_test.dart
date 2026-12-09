import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komunalka_flutter/domain.dart';
import 'package:komunalka_flutter/statistics.dart';
import 'package:komunalka_flutter/ui.dart';
import 'package:komunalka_flutter/cashew/barGraph.dart';
import 'package:komunalka_flutter/cashew/pieGraph.dart';

void main(){
 test('aggregate money formatting remains exact beyond safe double precision',(){
  expect(exactMoney(BigInt.parse('900719925474099199')), '9\u00a0007\u00a0199\u00a0254\u00a0740\u00a0991,99 ₽');
  expect(exactMoney(BigInt.from(-1)), '−0,01 ₽');
 });
 testWidgets('statistics preserves missing months instead of creating readings', (tester) async{
  tester.view.physicalSize=const Size(390,844);
  tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  final l=Ledger.empty();
  for(final p in ['2026-08','2026-10']){
   final c=l.open(p);
   for(final line in c.lines){
    if(line.kind=='fixed'){line.rate='11500';}
    else{line.previous='10';line.current='12';line.rate='10';}
   }
   expect(c.complete,true);
  }
  await tester.pumpWidget(MaterialApp(theme:cashewTheme(const Color(0xff1b447a),Brightness.light),
   home:Scaffold(body:StatisticsPage(ledger:l,actions:const [],onPeriod:(_){ }))));
  await tester.pumpAndSettle();
  expect(find.text('Завершено 2 из 6 расчётов'),findsOneWidget);
  expect(find.text('23\u00a0120,00 ₽'),findsOneWidget);
  final graph=find.byType(BarGraph);
  await tester.scrollUntilVisible(graph,150,scrollable:find.byType(Scrollable).first);
  await tester.pumpAndSettle();
  final g=tester.widget<BarGraph>(graph);
  expect(g.present,[false,false,false,true,false,true]);
  expect(g.bars[4].barRods.first.toY,0);
  expect(l.periods.length,2);
  await tester.scrollUntilVisible(find.byType(CashewPieGraph),180,scrollable:find.byType(Scrollable).first);
  await tester.pumpAndSettle();
  final pie=tester.widget<CashewPieGraph>(find.byType(CashewPieGraph));
  expect(pie.data.length,4);
  expect(tester.takeException(),isNull);
 });
}
