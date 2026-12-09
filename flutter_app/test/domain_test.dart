import 'package:flutter_test/flutter_test.dart';
import 'package:komunalka_flutter/domain.dart';
void main(){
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
