import { METERS, isPeriod, newDraft, finalize, setTariff, localPeriod, shiftPeriod, parseScaled, resolveTariff, decimal, calculate } from './billing.js';
export const SCHEMA_VERSION=1;
export function emptyState(period=localPeriod()) {
  return {version:SCHEMA_VERSION,revision:0,selected:period,tariffs:Object.fromEntries([...METERS.map(m=>m.id),'rent'].map(id=>[id,[]])),records:{},drafts:{}};
}
export function validateState(input) {
  if(!input||input.version!==SCHEMA_VERSION||!isPeriod(input.selected)||!Number.isSafeInteger(input.revision)||input.revision<0) throw new Error('Неподдерживаемая версия резервной копии');
  const map=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
  if(!map(input.records)||!map(input.drafts)||!map(input.tariffs))throw new Error('Некорректная структура резервной копии');
  const s=emptyState(input.selected);s.revision=input.revision;
  for(const id of Object.keys(s.tariffs)){
    const entries=input.tariffs?.[id];if(!Array.isArray(entries))throw new Error('Некорректные тарифы');
    for(const entry of entries)s.tariffs[id]=setTariff(s.tariffs[id],entry.period,entry.value,id==='rent'?2:4);
  }
  const checkDraft=(d,p)=>{
    if(!map(d)||d.period!==p||!map(d.meters)||typeof d.note!=='string'||d.note.length>500)throw new Error('Некорректный черновик');
    for(const m of METERS)for(const k of ['prev','curr','rate'])if(typeof d.meters[m.id]?.[k]!=='string'||d.meters[m.id][k].length>40)throw new Error('Некорректное показание');
    for(const k of ['rent','extra','credit','paid'])if(typeof d[k]!=='string'||d[k].length>40)throw new Error('Некорректная сумма');
    return {period:p,meters:Object.fromEntries(METERS.map(m=>[m.id,Object.fromEntries(['prev','curr','rate'].map(k=>[k,d.meters[m.id][k]]))])),rent:d.rent,extra:d.extra,credit:d.credit,paid:d.paid,note:d.note,rememberTariffs:typeof d.rememberTariffs==='boolean'?d.rememberTariffs:undefined};
  };
  for(const [p,d] of Object.entries(input.drafts||{})){if(!isPeriod(p))throw new Error('Некорректный месяц');s.drafts[p]=checkDraft(d,p);}
  for(const [p,r] of Object.entries(input.records||{})){
    if(!isPeriod(p)||r?.period!==p)throw new Error('Некорректная история');
    const d=checkDraft(r.draft,p);
    if(r.source==='manual'){
      s.records[p]=finalize(d,String(r.savedAt||''));
      if(typeof r.updatedAt==='string')s.records[p].updatedAt=r.updatedAt; 
    }else throw new Error('Неизвестный тип записи');
  }
  return s;
}
export function selectMonth(state,period) {
  if(!isPeriod(period))throw new Error('Некорректный период');
  state.selected=period;
  if(!state.records[period]&&!state.drafts[period])state.drafts[period]=newDraft(state,period);
  if(state.drafts[period]&&!state.records[period])fillMissingDefaults(state,state.drafts[period]);
  return state;
}
export function fillMissingDefaults(state,draft){
  const fresh=newDraft(state,draft.period);
  for(const meter of METERS){
    const row=draft.meters[meter.id];
    for(const field of ['prev','rate'])if(row[field]==='')row[field]=fresh.meters[meter.id][field];
  }
  if(draft.rent==='')draft.rent=fresh.rent;
}
export function readingConflicts(state,draft){
  const issues=[];
  const prior=draft.period==='1900-01'?null:state.records[shiftPeriod(draft.period,-1)];
  const next=draft.period==='9999-12'?null:state.records[shiftPeriod(draft.period,1)];
  const equal=(a,b)=>{try{return parseScaled(a,3)===parseScaled(b,3);}catch{return false;}};
  for(const m of METERS){
    const row=draft.meters[m.id];
    if(prior&&!equal(prior.draft.meters[m.id].curr,row.prev))issues.push({meter:m.id,side:'previous',message:m.name+': начальное показание отличается от конца предыдущего месяца'});
    if(next&&!equal(next.draft.meters[m.id].prev,row.curr))issues.push({meter:m.id,side:'next',message:m.name+': конечное показание отличается от начала следующего сохранённого месяца'});
  }
  return issues;
}
export function syncPreviousReadings(state){
  const d=getDraft(state);if(!d)throw new Error('Нет черновика');
  if(d.period==='1900-01')throw new Error('Нет предыдущего месяца');
  const prior=state.records[shiftPeriod(d.period,-1)];
  if(!prior)throw new Error('Предыдущий месяц не сохранён');
  for(const m of METERS)d.meters[m.id].prev=prior.draft.meters[m.id].curr;
}
export function getDraft(state){return state.drafts[state.selected]||null;}
export function saveMonth(state,{rememberTariffs=false,allowDiscontinuity=false}={}){
  const draft=getDraft(state);if(!draft)throw new Error('Нет черновика');
  const record=finalize(draft);
  if(!allowDiscontinuity&&readingConflicts(state,draft).length)throw new Error('Показания соседних месяцев расходятся');
  const previous=state.records[draft.period];
  if(previous)record.savedAt=previous.savedAt;
  record.updatedAt=new Date().toISOString();
  if(rememberTariffs){
    changeTariff(state,'rent',draft.period,draft.rent);
    for(const meter of METERS)changeTariff(state,meter.id,draft.period,draft.meters[meter.id].rate);
  }
  state.records[draft.period]=record;delete state.drafts[draft.period];
  if(draft.period!=='9999-12'){
    const following=shiftPeriod(draft.period,1), next=state.drafts[following];
    if(next&&!state.records[following]){
      for(const m of METERS){
        const row=next.meters[m.id], old=previous?.draft.meters[m.id].curr;
        // Never overwrite explicit user input or an already recorded current reading.
        if(!row.curr&&(row.prev===''||(old!==undefined&&row.prev===old)))row.prev=draft.meters[m.id].curr;
      }
      fillMissingDefaults(state,next);
    }
  }
  return record;
}
export function editMonth(state){
  const record=state.records[state.selected];
  if(!record||record.source!=='manual')throw new Error('Нет сохранённого расчёта для редактирования');
  if(!state.drafts[state.selected])state.drafts[state.selected]={...structuredClone(record.draft),rememberTariffs:false};
}
export function cancelEdit(state){if(state.records[state.selected])delete state.drafts[state.selected];}
export function changeTariff(state,id,period,value){
  if(!Object.hasOwn(state.tariffs,id))throw new Error('Неизвестная услуга');
  state.tariffs[id]=setTariff(state.tariffs[id],period,value,id==='rent'?2:4);
}
export function applyTariffs(state){
  const d=getDraft(state);if(!d)throw new Error('Сначала откройте черновик');
  const rent=resolveTariff(state.tariffs.rent,d.period);
  if(rent!=='')d.rent=rent;
  for(const m of METERS){const rate=resolveTariff(state.tariffs[m.id],d.period);if(rate!=='')d.meters[m.id].rate=rate;}
}

export function recordPayment(state,period,value){
  const record=state.records[period];
  if(!record||state.drafts[period])throw new Error('Сначала завершите редактирование месяца');
  const added=parseScaled(value,2);
  if(added<=0)throw new Error('Введите сумму больше нуля');
  const total=record.result.paid+added;
  if(!Number.isSafeInteger(total))throw new Error('Слишком большая сумма');
  const draft=structuredClone(record.draft);draft.paid=decimal(total,2);
  const updated=finalize(draft,record.savedAt);updated.updatedAt=new Date().toISOString();
  state.records[period]=updated;return updated;
}
export function nextOpenPeriod(state,today=localPeriod()){
  if(!state.records[today])return today;
  let p=today;
  while(state.records[p]){
    if(p==='9999-12')throw new Error('Нет следующего периода');
    p=shiftPeriod(p,1);
  }
  return p;
}
export function isMeaningfulDraft(state,draft){
  if(state.records[draft.period])return true;
  const fresh=newDraft(state,draft.period);
  const differs=(value,defaultValue)=>value.trim()!==''&&value!==defaultValue;
  return Boolean(draft.note.trim())||['rent','extra','credit','paid'].some(k=>differs(draft[k],fresh[k]))||
    METERS.some(m=>['prev','curr','rate'].some(k=>differs(draft.meters[m.id][k],fresh.meters[m.id][k])));
}
export function discardMonthDraft(state,period){
  if(!state.drafts[period])throw new Error('Черновик не найден');
  delete state.drafts[period];
  if(state.selected===period&&!state.records[period])state.drafts[period]=newDraft(state,period);
}
