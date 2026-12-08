import test from 'node:test';
import assert from 'node:assert/strict';
import { calculate, chargeForUsage, parseScaled, resolveTariff, newDraft, finalize, shiftPeriod, reportText, money } from '../src/domain/billing.js';
import { emptyState, selectMonth, changeTariff, saveMonth, editMonth, cancelEdit, validateState, readingConflicts, syncPreviousReadings, applyTariffs, nextOpenPeriod, isMeaningfulDraft, discardMonthDraft } from '../src/domain/state.js';
const example=()=>({period:'2026-10',meters:{electricity:{prev:'100',curr:'121',rate:'6,30'},hotWater:{prev:'10',curr:'16',rate:'110'},coldWater:{prev:'20',curr:'27',rate:'54,25'}},rent:'11500',extra:'0',credit:'0',note:''});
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
test('explicit credits reduce the calculated total',()=>{
 const d=example();d.credit='1000';const r=calculate(d);
 assert.equal(r.total,1167205);assert.equal(r.unusedCredit,0);
 d.credit='13000';const excess=calculate(d);assert.equal(excess.total,0);assert.equal(excess.unusedCredit,32795);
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
 assert.match(reportText(restored.records['2026-10']),/Горячая вода/);
});
test('no tariff or personal defaults embedded',()=>{
 const s=emptyState('2026-12');selectMonth(s,s.selected);assert.equal(calculate(s.drafts[s.selected]).ok,false);
});

test('remember rates only by explicit selection',()=>{
 const s=emptyState('2026-10');s.drafts['2026-10']=example();saveMonth(s,{rememberTariffs:true});
 assert.equal(newDraft(s,'2026-11').meters.hotWater.rate,'110');
 assert.equal(newDraft(s,'2026-11').rent,'11500');
});

test('precreated next draft is refreshed after previous month is saved',()=>{
 const s=emptyState('2026-11');selectMonth(s,'2026-11');selectMonth(s,'2026-10');s.drafts['2026-10']=example();saveMonth(s,{rememberTariffs:true});
 selectMonth(s,'2026-11');assert.equal(s.drafts['2026-11'].meters.hotWater.prev,'16');assert.equal(s.drafts['2026-11'].meters.hotWater.rate,'110');
});
test('editing old month cannot silently change adjacent saved records',()=>{
 const s=emptyState('2026-10');s.drafts['2026-10']=example();saveMonth(s,{rememberTariffs:true});
 selectMonth(s,'2026-11');const d=s.drafts['2026-11'];for(const m of Object.values(d.meters))m.curr=m.prev;saveMonth(s);
 selectMonth(s,'2026-10');editMonth(s);s.drafts['2026-10'].meters.hotWater.curr='17';assert.equal(readingConflicts(s,s.drafts['2026-10']).length,1);assert.throws(()=>saveMonth(s));saveMonth(s,{allowDiscontinuity:true});assert.equal(s.records['2026-11'].draft.meters.hotWater.prev,'16');
});
test('explicit synchronization preserves current readings',()=>{
 const s=emptyState('2026-10');s.drafts['2026-10']=example();saveMonth(s,{rememberTariffs:true});selectMonth(s,'2026-11');
 const d=s.drafts['2026-11'];d.meters.hotWater.prev='15';d.meters.hotWater.curr='20';syncPreviousReadings(s);assert.equal(d.meters.hotWater.prev,'16');assert.equal(d.meters.hotWater.curr,'20');
});
test('applying missing tariffs does not erase manually entered values',()=>{
 const s=emptyState('2026-10');s.drafts['2026-10']=example();applyTariffs(s);assert.equal(s.drafts['2026-10'].rent,'11500');
});
test('strict backup root and period bounds',()=>{
 assert.throws(()=>validateState({...emptyState(),records:[]}));assert.throws(()=>shiftPeriod('1900-01',-1));assert.throws(()=>shiftPeriod('9999-12',1));assert.equal(money(9007199254740991).slice(-5),',91 ₽');
});

test('v1 backups migrate without treating actual payments as credits',()=>{
 const s=emptyState('2026-10');s.drafts['2026-10']=example();saveMonth(s);
 s.version=1;s.records['2026-10'].draft.paid='1000';s.records['2026-10'].result.due=1167205;
 const restored=validateState(s);
 assert.equal(restored.version,2);assert.equal(restored.records['2026-10'].result.total,1267205);
 assert.equal('paid' in restored.records['2026-10'].draft,false);
 assert.equal('paid' in restored.records['2026-10'].result,false);
 assert.equal(validateState(restored).records['2026-10'].result.total,1267205);
});
test('new month skips saved current period and blank drafts are hidden',()=>{
 const s=emptyState('2026-10');s.drafts['2026-10']=example();saveMonth(s,{rememberTariffs:true});
 assert.equal(nextOpenPeriod(s,'2026-10'),'2026-11');
 selectMonth(s,'2026-11');assert.equal(isMeaningfulDraft(s,s.drafts['2026-11']),false);
 s.drafts['2026-11'].meters.hotWater.curr='20';assert.equal(isMeaningfulDraft(s,s.drafts['2026-11']),true);
 discardMonthDraft(s,'2026-11');assert.equal(isMeaningfulDraft(s,s.drafts['2026-11']),false);
});

test('an untouched empty draft does not appear when tariffs are added later',()=>{
 const s=emptyState('2026-12');selectMonth(s,'2026-12');changeTariff(s,'rent','2026-10','11500');changeTariff(s,'hotWater','2026-10','110');assert.equal(isMeaningfulDraft(s,s.drafts['2026-12']),false);
});
