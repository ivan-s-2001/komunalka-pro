import 'package:flutter_test/flutter_test.dart';
import 'package:komunalka_flutter/domain.dart';
void main(){
 test('repair is deducted from the entire bill after corrections, not just rent',(){
  final l=Ledger.empty();l.services.removeWhere((s)=>s.id!='rent');l.services.first.rates['2026-12']='12000';
  l.services.add(Service(id:'utilities',name:'ЖКХ',kind:'fixed',unit:'мес.',icon:'category',color:0xff7086ae,start:'2026-12',rates:{'2026-12':'3000'}));
  final c=l.open('2026-12');c.adjustments.add(Adjustment('Скидка',-100000));
  final e=Expense(id:'r',name:'Ремонт',date:'2026-12-09',amount:3000000,approved:3000000,status:'approved',method:'target',start:'2026-12',parameter:500000);
  l.putExpense(e);expect(c.compensationBase,1400000);expect(c.creditTotal,900000);expect(c.total,500000);
  l.putExpense(Expense(id:'r',name:'Ремонт',date:'2026-12-09',amount:3000000,approved:3000000,status:'approved',method:'fixed',start:'2026-12',parameter:1300000));
  expect(c.total,100000);expect(c.creditTotal,1300000);
  l.commitCredits(c);expect(l.remaining(l.expenses.single),1700000);
  final restored=Ledger.decode(l.encode());expect(restored.periods[c.period]!.creditTotal,1300000);
 });
 test('repair percentage is based on all services',(){
  final l=Ledger.empty();l.services.removeWhere((s)=>s.id!='rent');l.services.first.rates['2026-12']='12000';
  l.services.add(Service(id:'utilities',name:'ЖКХ',kind:'fixed',unit:'мес.',icon:'category',color:0xff7086ae,start:'2026-12',rates:{'2026-12':'3000'}));
  final c=l.open('2026-12');
  l.putExpense(Expense(id:'r',name:'Ремонт',date:'2026-12-09',amount:3000000,approved:3000000,status:'approved',method:'percent',start:'2026-12',parameter:3000));
  expect(c.creditTotal,450000);expect(c.total,1050000);
 });

 test('expense credit uses monthly total, previews do not consume, final remainder is capped',(){
  final l=Ledger.empty();l.services.removeWhere((s)=>s.id!='rent');l.services.first.rates['2026-12']='12000';
  final e=Expense(id:'repair',name:'Ремонт',date:'2026-12-09',amount:1000000,approved:1000000,status:'approved',start:'2026-12',parameter:400000);
  l.putExpense(e);
  final a=l.open('2026-12'),b=l.open('2027-01'),c=l.open('2027-02');
  expect(a.total,800000);expect(l.remaining(e),1000000);expect(c.total,800000);
  expect(l.forecastCredits('2026-12').values.map((v)=>v.single.amount).toList(),[400000,400000,200000]);
  expect(l.periods.length,3);
  l.commitCredits(a);expect(l.remaining(e),600000);
  l.commitCredits(a);expect(l.remaining(e),600000);
  l.commitCredits(b);expect(c.total,1000000);
  l.commitCredits(c);expect(l.remaining(e),0);
  final restored=Ledger.decode(l.encode());expect(restored.remaining(restored.expenses.single),0);
  expect(restored.open('2027-03').total,1200000);
 });
 test('forecast does not create records and respects changed tariff',(){
  final l=Ledger.empty();l.services.removeWhere((s)=>s.id!='rent');l.services.first.rates.addAll({'2026-12':'12000','2027-01':'14000'});
  final e=Expense(id:'repair',name:'Ремонт',date:'2026-12-09',amount:2000000,approved:2000000,status:'approved',start:'2026-12',method:'target',parameter:500000);
  l.putExpense(e);final f=l.forecastCredits('2026-12');expect(f.values.map((v)=>v.single.amount).toList(),[700000,900000,400000]);expect(l.periods,isEmpty);expect(l.remaining(e),2000000);
 });
 test('credit strategies use actual monthly charge',(){
  Expense e(String method,int p)=>Expense(id:'e',name:'Ремонт',date:'2026-12-09',amount:3000000,approved:3000000,status:'approved',method:method,start:'2026-12',parameter:p);
  expect(e('target',500000).requested('2026-12',1200000),700000);
  expect(e('target',500000).requested('2027-01',1400000),900000);
  expect(e('percent',3000).requested('2026-12',1200000),360000);
  expect(e('parts',6).requested('2026-12',1200000),500000);
 });
 test('several agreements cannot exceed the total or outstanding balance',(){
  final l=Ledger.empty();l.services.removeWhere((s)=>s.id!='rent');l.services.first.rates['2026-12']='12000';
  for(final id in ['a','b'])l.putExpense(Expense(id:id,name:id,date:'2026-12-09',amount:2000000,approved:2000000,status:'approved',method:'full',start:'2026-12'));
  final c=l.open('2026-12');expect(c.creditTotal,1200000);expect(c.total,0);
  l.commitCredits(c);expect(l.remaining(l.expenses.first),800000);
  final next=l.open('2027-01');expect(next.creditTotal,1200000);expect(next.allCredits.length,2);
 });

 test('period named by start month, boundary clamps',(){
  expect(duePeriod(DateTime(2027,1,5)),'2026-12');
  final c=Calculation('2026-12',5,[]);
  expect(c.start,DateTime(2026,12,5));expect(c.end,DateTime(2027,1,5));
  expect(boundary('2027-02',31),DateTime(2027,2,28));
 });
 test('exact kopecks and blanks',(){
  final c=Charge(id:'x',name:'Electric',kind:'meter',unit:'kWh',icon:'electric_bolt',color:0xff000000,rate:'6.30',previous:'1000',current:'1121');
  expect(c.amount,76230);c.current='';expect(c.amount,isNull);c.current='999';expect(c.amount,isNull);c.current='1000';expect(c.amount,0);
  expect(cost(1,50000),1);expect(scaled('1e3',3),isNull);expect(scaled('1,001',3),1001);
 });
 test('new month inherits only adjacent reading and rate snapshot',(){
  final l=Ledger.empty();final s=l.services[1];s.rates['2026-11']='6.3';
  final a=l.open('2026-11');final e=a.lines[1];e.previous='1000';e.current='1121';
  s.rates['2026-12']='7';l.cycleDay=8;
  final b=l.open('2026-12');
  expect(b.lines[1].previous,'1121');expect(b.lines[1].rate,'7');expect(a.lines[1].rate,'6.3');expect(a.cycleDay,5);expect(b.cycleDay,8);
  expect(l.open('2027-02').lines[1].previous,'');
 });
 test('adjustments separate from charges, round trip',(){
  final l=Ledger.empty();final c=l.open('2026-12');c.lines.first.rate='11500';c.adjustments.add(Adjustment('test',-150000));
  expect(c.total,1000000);expect(c.complete,false);
  final r=Ledger.decode(l.encode());expect(r.periods['2026-12']!.total,1000000);
 });
 test('payment deadline is a snapshot and payment does not hide changed charges',(){
  final l=Ledger.empty()..paymentDay=10;
  final c=l.open('2026-12');
  for(final line in c.lines){line.rate='10';if(line.kind=='meter'){line.previous='10';line.current='12';}}
  expect(c.paymentDeadline,DateTime(2027,1,10));
  expect(c.paid,false);
  c.markPaid(DateTime(2027,1,5));expect(c.paid,true);
  c.lines.first.rate='20';expect(c.paid,false);expect(c.paymentChanged,true);
  l.paymentDay=15;
  expect(l.open('2027-01').paymentDeadline,DateTime(2027,2,15));
  final restored=Ledger.decode(l.encode()).periods['2026-12']!;
  expect(restored.paymentDeadline,DateTime(2027,1,10));expect(restored.paymentChanged,true);
  restored.clearPayment();expect(restored.paymentChanged,false);
 });
 test('v1/v2 migration recalculates without paid field',(){
  final d={'period':'2026-12','rent':'11500','extra':'0','credit':'0','paid':'1000','note':'',
  'meters':{'electricity':{'prev':'1000','curr':'1121','rate':'6.3'},'hotWater':{'prev':'10','curr':'16','rate':'110'},'coldWater':{'prev':'20','curr':'27','rate':'54.25'}}};
  final l=Ledger.legacy({'version':1,'tariffs':{for(final s in Ledger.defaults())s.id:[]},
    'records':{'2026-12':{'draft':d}},'drafts':{}});
  expect(l.periods['2026-12']!.total,1330205);
  expect(l.periods['2026-12']!.complete,true);
 });
}
