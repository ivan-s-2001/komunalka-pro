import test from 'node:test';
import assert from 'node:assert/strict';
import { calculate, chargeForUsage, parseScaled, resolveTariff, newDraft, finalize, shiftPeriod, paymentText } from '../src/domain/billing.js';
import { emptyState, selectMonth, changeTariff, saveMonth, editMonth, cancelEdit, validateState } from '../src/domain/state.js';
const example=()=>({period:'2026-10',meters:{electricity:{prev:'100',curr:'121',rate:'6,30'},hotWater:{prev:'10',curr:'16',rate:'110'},coldWater:{prev:'20',curr:'27',rate:'54,25'}},rent:'11500',extra:'0',credit:'0',paid:'0',note:''});
test('integer kopecks and fractional readings',()=>{
 assert.equal(parseScaled('1 234,567',3),1234567);
 assert.equal(chargeForUsage(1500,100),2);
 assert.equal(calculate(example()).accrued,1267205);
});
test('missing readings and negative usage are invalid',()=>{
 const d=example();d.meters.hotWater.curr='';assert.equal(calculate(d).ok,false);
 d.meters.hotWater.curr='9';assert.equal(calculate(d).ok,false);
 d.meters.hotWater.curr='10';assert.equal(calculate(d).ok,true);
});
test('reject invalid amounts and precision',()=>{
 for(const value of ['','-1','2e4','1.999'])assert.throws(()=>parseScaled(value,2));
});
test('effective tariff cannot leak into past month',()=>{
 const entries=[{period:'2026-01',value:'5'},{period:'2026-10',value:'6.3'}];
 assert.equal(resolveTariff(entries,'2026-09'),'5');assert.equal(resolveTariff(entries,'2025-12'),'');
});
test('credits and payments are separate',()=>{
 const d=example();d.credit='1000';d.paid='13000';const r=calculate(d);
 assert.equal(r.due,0);assert.equal(r.overpayment,132795);
});
test('carry readings only from adjacent month',()=>{
 const s=emptyState('2026-10');s.records['2026-10']=finalize(example());
 assert.equal(newDraft(s,'2026-11').meters.hotWater.prev,'16');
 assert.equal(newDraft(s,'2026-12').meters.hotWater.prev,'');
 assert.equal(shiftPeriod('2026-12',1),'2027-01');
});
test('editing never changes historical rates automatically',()=>{
 const s=emptyState('2026-10');s.drafts['2026-10']=example();saveMonth(s);
 changeTariff(s,'hotWater','2026-11','200');editMonth(s);
 assert.equal(s.drafts['2026-10'].meters.hotWater.rate,'110');cancelEdit(s);
 assert.equal(s.records['2026-10'].result.accrued,1267205);
});
test('backup validation recalculates manual totals, retains snapshots',()=>{
 const s=emptyState('2026-10');s.drafts['2026-10']=example();saveMonth(s);
 s.records['2026-10'].result.accrued=1;const restored=validateState(s);
 assert.equal(restored.records['2026-10'].result.accrued,1267205);
 assert.match(paymentText(restored.records['2026-10']),/Горячая вода/);
});
test('no tariff or personal defaults embedded',()=>{
 const s=emptyState('2026-12');selectMonth(s,s.selected);assert.equal(calculate(s.drafts[s.selected]).ok,false);
});

test('remember rates only by explicit selection',()=>{
 const s=emptyState('2026-10');s.drafts['2026-10']=example();saveMonth(s,{rememberTariffs:true});
 assert.equal(newDraft(s,'2026-11').meters.hotWater.rate,'110');
 assert.equal(newDraft(s,'2026-11').rent,'11500');
});
