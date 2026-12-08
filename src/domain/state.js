import { METERS, isPeriod, newDraft, finalize, calculate, parseScaled, setTariff, localPeriod, shiftPeriod } from './billing.js';
export const SCHEMA_VERSION=1;
export function emptyState(period=localPeriod()) {
  return {version:SCHEMA_VERSION,revision:0,selected:period,tariffs:Object.fromEntries([...METERS.map(m=>m.id),'rent'].map(id=>[id,[]])),records:{},drafts:{}};
}
export function validateState(input) {
  if(!input||input.version!==SCHEMA_VERSION||!isPeriod(input.selected)||!Number.isSafeInteger(input.revision)||input.revision<0) throw new Error('Неподдерживаемая версия резервной копии');
  const s=emptyState(input.selected);s.revision=input.revision;
  for(const id of Object.keys(s.tariffs)){
    const entries=input.tariffs?.[id];if(!Array.isArray(entries))throw new Error('Некорректные тарифы');
    for(const entry of entries)s.tariffs[id]=setTariff(s.tariffs[id],entry.period,entry.value,id==='rent'?2:4);
  }
  const checkDraft=(d,p)=>{
    if(!d||d.period!==p||!d.meters||typeof d.note!=='string')throw new Error('Некорректный черновик');
    for(const m of METERS)for(const k of ['prev','curr','rate'])if(typeof d.meters[m.id]?.[k]!=='string'||d.meters[m.id][k].length>40)throw new Error('Некорректное показание');
    for(const k of ['rent','extra','credit','paid'])if(typeof d[k]!=='string'||d[k].length>40)throw new Error('Некорректная сумма');
    return structuredClone(d);
  };
  for(const [p,d] of Object.entries(input.drafts||{})){if(!isPeriod(p))throw new Error('Некорректный месяц');s.drafts[p]=checkDraft(d,p);}
  for(const [p,r] of Object.entries(input.records||{})){
    if(!isPeriod(p)||r?.period!==p)throw new Error('Некорректная история');
    const d=checkDraft(r.draft,p);
    if(r.source==='spreadsheet'){
      const fields=['electricity','water','accrued','reportedDue','credit'];
      if(fields.some(k=>!Number.isSafeInteger(r.result?.[k])||r.result[k]<0))throw new Error('Некорректный импортированный месяц');
      for(const m of METERS){parseScaled(d.meters[m.id].prev,3);parseScaled(d.meters[m.id].curr,3);}
      s.records[p]={period:p,draft:d,result:Object.fromEntries(fields.map(k=>[k,r.result[k]])),source:'spreadsheet',savedAt:String(r.savedAt||'')};
    }else if(r.source==='manual'){
      s.records[p]=finalize(d,String(r.savedAt||'')); 
    }else throw new Error('Неизвестный тип записи');
  }
  return s;
}
export function selectMonth(state,period) {
  if(!isPeriod(period))throw new Error('Некорректный период');
  state.selected=period;
  if(!state.records[period]&&!state.drafts[period])state.drafts[period]=newDraft(state,period);
  return state;
}
export function getDraft(state){return state.drafts[state.selected]||null;}
export function saveMonth(state,{rememberTariffs=false}={}){
  const draft=getDraft(state);if(!draft)throw new Error('Нет черновика');
  const record=finalize(draft);
  if(rememberTariffs){
    changeTariff(state,'rent',draft.period,draft.rent);
    for(const meter of METERS)changeTariff(state,meter.id,draft.period,draft.meters[meter.id].rate);
  }
  state.records[draft.period]=record;delete state.drafts[draft.period];return record;
}
export function editMonth(state){
  const record=state.records[state.selected];
  if(!record||record.source!=='manual')throw new Error('Импортированные начисления сохраняются как исходный архив');
  state.drafts[state.selected]=structuredClone(record.draft);
}
export function cancelEdit(state){if(state.records[state.selected])delete state.drafts[state.selected];}
export function changeTariff(state,id,period,value){
  if(!Object.hasOwn(state.tariffs,id))throw new Error('Неизвестная услуга');
  state.tariffs[id]=setTariff(state.tariffs[id],period,value,id==='rent'?2:4);
}
export function applyTariffs(state){
  const d=getDraft(state);if(!d)throw new Error('Сначала откройте черновик');
  const fresh=newDraft(state,d.period);
  d.rent=fresh.rent;for(const m of METERS)d.meters[m.id].rate=fresh.meters[m.id].rate;
}
