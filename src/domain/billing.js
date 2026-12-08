// Pure domain layer. Money is stored as integer kopecks, readings as thousandths.
export const METERS = Object.freeze([
  { id: 'electricity', name: 'Электричество', unit: 'кВт·ч', icon: 'zap' },
  { id: 'hotWater', name: 'Горячая вода', unit: 'м³', icon: 'shower-head' },
  { id: 'coldWater', name: 'Холодная вода', unit: 'м³', icon: 'droplet' }
]);
export const isPeriod = p => typeof p === 'string' && /^\d{4}-(0[1-9]|1[0-2])$/.test(p) && Number(p.slice(0,4)) >= 1900;
export function shiftPeriod(period, delta) {
  if (!isPeriod(period) || !Number.isInteger(delta)) throw new Error('Некорректный период');
  const [year,month] = period.split('-').map(Number);
  const d = new Date(Date.UTC(year,month-1+delta,1));
  const next=d.toISOString().slice(0,7);
  if(!isPeriod(next))throw new Error('Период вне допустимого диапазона');
  return next;
}
export function localPeriod(date = new Date()) {
  return String(date.getFullYear())+'-'+String(date.getMonth()+1).padStart(2,'0');
}
export function periodLabel(period) {
  if (!isPeriod(period)) return '';
  const [year,month] = period.split('-').map(Number);
  return new Intl.DateTimeFormat('ru-RU',{month:'long',year:'numeric',timeZone:'UTC'}).format(new Date(Date.UTC(year,month-1,1)));
}
export function parseScaled(value, places) {
  if (!Number.isInteger(places) || places < 0 || places > 6) throw new Error('Некорректная точность');
  const s = String(value ?? '').trim().replace(/[\s\u00a0\u202f]/g,'').replace(',','.');
  if (!/^\d+(?:\.\d+)?$/.test(s)) throw new Error('Введите неотрицательное число');
  if(s.length>40)throw new Error('Слишком большое число');
  const [whole,fraction=''] = s.split('.');
  if (fraction.length > places) throw new Error('Слишком много знаков после запятой');
  const n = BigInt(whole)*10n**BigInt(places)+BigInt(fraction.padEnd(places,'0')||'0');
  if (n > BigInt(Number.MAX_SAFE_INTEGER)) throw new Error('Слишком большое число');
  return Number(n);
}
export function decimal(value, places) {
  if (!Number.isSafeInteger(value)) throw new Error('Некорректное число');
  const sign=value<0?'-':'', abs=Math.abs(value), scale=10**places;
  const fraction=String(abs%scale).padStart(places,'0').replace(/0+$/,'');
  return sign+String(Math.floor(abs/scale))+(fraction?','+fraction:'');
}
export function money(value) {
  if(!Number.isSafeInteger(value))throw new Error('Некорректная денежная сумма');
  const abs=Math.abs(value);
  return (value<0?'−':'')+new Intl.NumberFormat('ru-RU',{maximumFractionDigits:0}).format(Math.floor(abs/100))+','+String(abs%100).padStart(2,'0')+' ₽';
}
export function quantity(value) { return decimal(value,3); }
export function chargeForUsage(usage, rate) {
  // Rate: 1/10000 RUB per unit, usage: 1/1000 unit. Round each charge half-up to kopecks.
  if (![usage,rate].every(n=>Number.isSafeInteger(n)&&n>=0)) throw new Error('Некорректный расход или тариф');
  const result=(BigInt(usage)*BigInt(rate)+50000n)/100000n;
  if (result>BigInt(Number.MAX_SAFE_INTEGER)) throw new Error('Слишком большая сумма');
  return Number(result);
}
function sumSafe(values) {
  const total=values.reduce((a,b)=>a+BigInt(b),0n);
  if(total>BigInt(Number.MAX_SAFE_INTEGER)||total<BigInt(Number.MIN_SAFE_INTEGER))throw new Error('Слишком большая сумма');
  return Number(total);
}
export function calculate(draft) {
  const errors = {}, lines = [];
  const read=(key,value,places)=>{
    try { return parseScaled(value,places); }
    catch(e){ errors[key]=e.message; return null; }
  };
  for (const meter of METERS) {
    const row=draft.meters?.[meter.id]||{};
    const prev=read(meter.id+'.prev',row.prev,3), curr=read(meter.id+'.curr',row.curr,3), rate=read(meter.id+'.rate',row.rate,4);
    if(prev!==null&&curr!==null&&curr<prev) errors[meter.id+'.curr']='Меньше предыдущего показания';
    if(prev!==null&&curr!==null&&curr>=prev&&rate!==null) {
      try { lines.push({id:meter.id,prev,curr,rate,usage:curr-prev,amount:chargeForUsage(curr-prev,rate)}); }
      catch(e){errors[meter.id+'.rate']=e.message;}
    }
  }
  const rent=read('rent',draft.rent,2), extra=read('extra',draft.extra,2), credit=read('credit',draft.credit,2), paid=read('paid',draft.paid,2);
  if(Object.keys(errors).length) return {ok:false,errors,lines};
  try {
    const utilities=sumSafe(lines.map(x=>x.amount));
    const accrued=sumSafe([rent,utilities,extra]);
    const net=sumSafe([accrued,-credit]);
    const balance=sumSafe([net,-paid]);
    return {ok:true,errors,lines,rent,extra,credit,paid,utilities,accrued,net,balance,due:Math.max(0,balance),overpayment:Math.max(0,-balance)};
  }catch(e){return {ok:false,errors:{total:e.message},lines};}
}
export function resolveTariff(entries,period) {
  if(!isPeriod(period))throw new Error('Некорректный период');
  return [...(entries||[])].filter(x=>isPeriod(x.period)&&x.period<=period).sort((a,b)=>a.period.localeCompare(b.period)).at(-1)?.value ?? '';
}
export function setTariff(entries,period,value,places) {
  if(!isPeriod(period))throw new Error('Некорректный период');
  parseScaled(value,places);
  return [...(entries||[]).filter(x=>x.period!==period),{period,value:String(value)}].sort((a,b)=>a.period.localeCompare(b.period));
}
export function newDraft(state,period) {
  if(!isPeriod(period))throw new Error('Некорректный период');
  const prior=Object.values(state.records).filter(x=>x.period<period).sort((a,b)=>a.period.localeCompare(b.period)).at(-1);
  const adjacent=period!=='1900-01'&&prior?.period===shiftPeriod(period,-1);
  return {period,meters:Object.fromEntries(METERS.map(m=>{
    const row=adjacent?prior.draft?.meters?.[m.id]:null;
    return [m.id,{prev:row?.curr??'',curr:'',rate:resolveTariff(state.tariffs[m.id],period)}];
  })),rent:resolveTariff(state.tariffs.rent,period),extra:'0',credit:'0',paid:'0',note:''};
}
export function finalize(draft,now=new Date().toISOString()) {
  if(!isPeriod(draft.period))throw new Error('Некорректный период');
  const result=calculate(draft);
  if(!result.ok)throw new Error('Исправьте ошибки расчёта');
  return {period:draft.period,draft:structuredClone(draft),result,savedAt:now,source:'manual'};
}
export function paymentText(record) {
  const {result:r,period}=record;
  return [periodLabel(period),...METERS.map(m=>{
    const x=r.lines.find(l=>l.id===m.id);
    return m.name+': '+quantity(x.prev)+' → '+quantity(x.curr)+' '+m.unit+'\nРасход '+quantity(x.usage)+' '+m.unit+' × '+decimal(x.rate,4)+' ₽ = '+money(x.amount);
  }),'Аренда: '+money(r.rent),...(r.extra?['Доп. начисления: '+money(r.extra)]:[]),...(r.credit?['Зачёт: −'+money(r.credit)]:[]),'Начислено: '+money(r.accrued),'Оплачено: '+money(r.paid),'К оплате: '+money(r.due),...(r.overpayment?['Переплата: '+money(r.overpayment)]:[])].join('\n');
}
