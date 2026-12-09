import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komunalka_flutter/domain.dart';
import 'package:komunalka_flutter/history.dart';
import 'package:komunalka_flutter/ui.dart';
import 'package:komunalka_flutter/cashew/monthSelector.dart';

void main(){
 test('period indices round trip and filter does not include empty snapshots',(){
  expect(monthAt(monthIndex('2026-12')+1),'2027-01');
  expect(monthAt(monthIndex('1900-01')),'1900-01');
  expect(monthAt(historyMonthCount-1),'9999-11');
  final ledger=Ledger.empty();
  final c=ledger.open('2026-10');
  expect(const HistoryFilters().matches(c),false);
  c.lines.first.rate='11500';
  c.lines[1].previous='10';
  c.lines[1].current='12';
  expect(const HistoryFilters(status:'draft').matches(c),true);
  expect(const HistoryFilters(status:'complete').matches(c),false);
  expect(const HistoryFilters(service:'unknown').matches(c),false);
 });
 testWidgets('history page swipe synchronizes month selector without creating records',(tester)async{
  tester.view.physicalSize=const Size(390,844);
  tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  final l=Ledger.empty();
  final c=l.open('2026-10');
  for(final line in c.lines){
   if(line.kind=='fixed'){line.rate='11500';}
   else{line.previous='10';line.current='12';line.rate='10';}
  }
  String? opened;
  await tester.pumpWidget(MaterialApp(theme:cashewTheme(const Color(0xff1b447a),Brightness.light),
   home:Scaffold(body:HistoryPage(ledger:l,selectedPeriod:'2026-10',actions:const [],onOpen:(p)=>opened=p))));
  await tester.pumpAndSettle();
  expect(tester.widget<MonthSelector>(find.byType(MonthSelector)).period,'2026-10');
  await tester.fling(find.byType(PageView),const Offset(-350,0),1000);
  await tester.pumpAndSettle();
  expect(tester.widget<MonthSelector>(find.byType(MonthSelector)).period,'2026-11');
  expect(l.periods.length,1);
  expect(opened,isNull);
  expect(tester.takeException(),isNull);
 });
}
