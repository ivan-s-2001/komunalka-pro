import { METERS, calculate, money, quantity, decimal, periodLabel, paymentText } from '../domain/billing.js';
import {getDraft,readingConflicts,isMeaningfulDraft} from '../domain/state.js';
export function el(tag,props={},...children){
  const node=document.createElement(tag);
  for(const [key,value] of Object.entries(props)){
    if(key==='class')node.className=value;
    else if(key==='text')node.textContent=value;
    else if(key==='data')Object.assign(node.dataset,value);
    else if(key==='value')node.value=value??'';
    else if(value!==null&&value!==undefined)node.setAttribute(key,String(value));
  }
  for(const child of children.flat(Infinity))if(child!==null&&child!==undefined)node.append(child instanceof Node?child:document.createTextNode(String(child)));
  return node;
}
const icon=name=>el('span',{class:'icon','aria-hidden':'true',style:'--icon:url("'+new URL("./icons/ui/"+name+".svg",document.baseURI).href+'")'});
const button=(text,action,style='secondary',data={})=>el('button',{type:'button',class:'button '+style,data:{action,...data}},text);
const heading=(text,sub)=>el('header',{class:'section-head'},el('h2',{text}),sub?el('p',{class:'muted',text:sub}):null);
const amount=(label,n)=>el('div',{class:'amount-row'},el('span',{text:label}),el('strong',{text:money(n)}));
function field(label,key,value,{kind='decimal',readOnly=false}={}){
  const input=el('input',{type:kind==='month'?'month':'text',inputmode:kind==='decimal'?'decimal':'text',value,class:'input',autocomplete:'off',maxlength:kind==='text'?500:32,data:{field:key},...(readOnly?{readonly:''}:{})});
  return el('label',{class:'field'},el('span',{class:'field-label',text:label}),input,el('small',{class:'field-error',data:{error:key}}));
}
function meterCard(m,d){
  const row=d.meters[m.id];
  return el('section',{class:'card meter'},
    el('div',{class:'meter-head'},el('span',{class:'meter-icon '+m.id},icon(m.icon)),el('div',{class:'grow'},el('h3',{text:m.name}),el('p',{class:'muted meter-usage',data:{usage:m.id},text:'Расход —'})),el('strong',{class:'meter-price',data:{amount:m.id},text:'—'})),
    el('div',{class:'fields two'},field('Предыдущее',m.id+'.prev',row.prev),field('Текущее',m.id+'.curr',row.curr)),
    field('Тариф, ₽/'+m.unit,m.id+'.rate',row.rate));
}
function periodNav(period){
  return el('div',{class:'period-nav'},button('‹','previous','icon-button'),el('label',{class:'period-picker'},el('span',{text:periodLabel(period)}),el('input',{type:'month',value:period,'aria-label':'Расчётный месяц',data:{control:'period'}})),button('›','next','icon-button'));
}
function summary(r){
  return el('section',{class:'hero','aria-live':'polite'},
    el('div',{class:'hero-label',data:{summary:'label'},text:r?.ok?'Осталось оплатить':'К оплате'}),
    el('div',{class:'hero-value',data:{summary:'due'},text:r?.ok?money(r.due):'—'}),
    el('p',{class:'hero-description',data:{summary:'details'},text:r?.ok?'Начислено '+money(r.accrued)+' · оплачено '+money(r.paid):'Введите показания и тарифы'}),
    el('p',{class:'hero-description',data:{summary:'overpayment'},text:r?.overpayment?'Переплата '+money(r.overpayment):''}));
}
export function monthView(state){
  const p=state.selected,d=getDraft(state),record=state.records[p];
  if(d){
    const r=calculate(d);
    return el('div',{class:'stack'},periodNav(p),summary(r),
      record?el('p',{class:'muted',text:'Редактирование сохранённого месяца'}):null,
      heading('Показания','Предыдущие значения переносятся из соседнего месяца.'),
      METERS.map(m=>meterCard(m,d)),
      el('section',{class:'card stack'},heading('Начисления и оплата'),field('Аренда, ₽','rent',d.rent),field('Дополнительные начисления, ₽','extra',d.extra),field('Зачёт / скидка, ₽','credit',d.credit),field('Уже оплачено, ₽','paid',d.paid),field('Комментарий','note',d.note,{kind:'text'})),
      el('section',{class:'card stack'},heading('Итого'),el('div',{data:{summary:'breakdown'}}),
        el('label',{class:'remember'},el('input',{type:'checkbox',id:'remember-tariffs',...((d.rememberTariffs??!record)?{checked:''}:{})}),'Запомнить эти тарифы для следующих месяцев'),
        el('div',{class:'continuity',data:{summary:'continuity'}}),
        el('div',{class:'actions'},button('Сохранить месяц','save','primary'),button('Поделиться','share-draft')),record?button('Отменить редактирование','cancel'):button('Очистить черновик','discard-draft','text-button'),
        button('Применить тарифы из настроек','apply-tariffs','text-button')));
  }
  if(!record)return el('div',{},periodNav(p),heading('Нет данных'));
  const r=record.result;
  return el('div',{class:'stack'},periodNav(p),summary(r),
    heading('Сохранённый расчёт','Тарифы и показания зафиксированы.'),
    METERS.map(m=>{
      const row=record.draft.meters[m.id],line=r.lines?.find(x=>x.id===m.id);
      return el('section',{class:'card meter'},el('div',{class:'meter-head'},el('span',{class:'meter-icon '+m.id},icon(m.icon)),el('div',{class:'grow'},el('h3',{text:m.name}),el('p',{class:'muted',text:row.prev+' → '+row.curr+' '+m.unit})),line?el('strong',{text:money(line.amount)}):null),line?el('p',{class:'muted',text:quantity(line.usage)+' '+m.unit+' × '+decimal(line.rate,4)+' ₽'}):null);
    }),
    el('section',{class:'card stack'},heading('Расчёт'),[amount('Аренда',r.rent),amount('Коммунальные',r.utilities),amount('Дополнительно',r.extra),amount('Начислено',r.accrued),amount('Зачёт',r.credit),amount('Оплачено',r.paid),amount('Остаток',r.due)],
      el('div',{class:'actions'},button('Внести оплату','payment','primary'),button('Поделиться','share-record')),button('Редактировать расчёт','edit','text-button'),record.draft.note?el('p',{class:'muted',text:record.draft.note}):null));
}
export function updateCalculation(root,draft,showErrors=false,state=null){
  if(!draft)return;
  const r=calculate(draft);
  const continuity=root.querySelector('[data-summary="continuity"]');
  if(continuity&&state){
    const issues=readingConflicts(state,draft).filter(x=>x.side==='previous'||r.ok);
    continuity.replaceChildren(...(issues.length?[el('p',{class:'error',text:'Проверьте стыковку показаний:'}),...issues.map(x=>el('p',{class:'muted',text:x.message})),...(issues.some(x=>x.side==='previous')?[button('Взять из предыдущего месяца','sync-previous','text-button')]:[])]:[]));
  }
  for(const m of METERS){
    const line=r.lines.find(x=>x.id===m.id);
    const price=root.querySelector('[data-amount="'+m.id+'"]'),usage=root.querySelector('[data-usage="'+m.id+'"]');
    if(price)price.textContent=line?money(line.amount):'—';
    if(usage)usage.textContent=line?'Расход '+quantity(line.usage)+' '+m.unit:'Расход —';
  }
  const set=(key,text)=>{const n=root.querySelector('[data-summary="'+key+'"]');if(n)n.textContent=text;};
  set('label',r.ok?'Осталось оплатить':'К оплате');set('due',r.ok?money(r.due):'—');set('details',r.ok?'Начислено '+money(r.accrued)+' · оплачено '+money(r.paid):'Заполните все значения');
  set('overpayment',r.ok&&r.overpayment?'Переплата '+money(r.overpayment):'');
  const b=root.querySelector('[data-summary="breakdown"]');
  if(b)b.replaceChildren(...(r.ok?[amount('Коммунальные услуги',r.utilities),amount('Аренда',r.rent),amount('Дополнительно',r.extra),amount('Начислено',r.accrued),amount('Зачёт',r.credit),amount('Оплачено',r.paid),amount('К оплате',r.due)]:[el('p',{class:'muted',text:'Расчёт появится после заполнения полей.'})]));
  for(const node of root.querySelectorAll('[data-error]')){
    const key=node.dataset.error,error=r.errors[key];
    node.textContent=showErrors?error||'':'';
    const input=node.parentElement.querySelector('input');if(input)input.setAttribute('aria-invalid',String(Boolean(showErrors&&error)));
  }
  if(showErrors&&r.errors.total&&b)b.append(el('p',{class:'error',text:r.errors.total}));
  return r;
}
export function historyView(state){
  const records=Object.values(state.records).sort((a,b)=>b.period.localeCompare(a.period));
  const drafts=Object.values(state.drafts).filter(d=>!state.records[d.period]&&isMeaningfulDraft(state,d)).sort((a,b)=>b.period.localeCompare(a.period));
  return el('div',{class:'stack'},heading('История','Сохранённые месяцы и заполненные черновики'),
    button('Открыть новый месяц','new-month','primary'),records.length||drafts.length?null:el('div',{class:'card empty',text:'Пока нет расчётов'}),
    ...records.map(r=>el('button',{class:'history-row card',type:'button',data:{action:'open-month',period:r.period}},el('span',{class:'grow'},el('strong',{text:periodLabel(r.period)}),el('small',{class:'muted',text:state.drafts[r.period]?'Есть несохранённые изменения':r.result.due?'Остаток '+money(r.result.due):r.result.overpayment?'Переплата '+money(r.result.overpayment):'Нет остатка'})),el('strong',{text:money(r.result.accrued)}),icon('chevron-right'))),
    ...drafts.map(d=>el('button',{class:'history-row card',type:'button',data:{action:'open-month',period:d.period}},el('span',{class:'grow'},el('strong',{text:periodLabel(d.period)}),el('small',{class:'muted',text:'Черновик'})),icon('chevron-right'))));
}
export function analyticsView(state){
  const records=Object.values(state.records).sort((a,b)=>a.period.localeCompare(b.period)).slice(-12);
  const max=Math.max(1,...records.map(r=>r.result.accrued));
  const sum=records.reduce((n,r)=>n+BigInt(r.result.accrued),0n);
  return el('div',{class:'stack'},heading('Статистика','Последние 12 сохранённых месяцев'),
    el('section',{class:'card stack'},el('p',{class:'muted',text:'Всего начислено'}),el('h2',{class:'metric',text:sum<=BigInt(Number.MAX_SAFE_INTEGER)?money(Number(sum)):'Сумма слишком велика'}),records.length?records.map(r=>el('div',{class:'chart-row'},el('div',{class:'amount-row'},el('span',{text:periodLabel(r.period)}),el('strong',{text:money(r.result.accrued)})),el('div',{class:'bar-track'},el('div',{class:'bar',style:'width:'+Math.max(0,100*r.result.accrued/max)+'%'})))):el('p',{class:'muted',text:'Нет данных'})),
    el('section',{class:'card stack'},heading('Потребление'),...METERS.map(m=>el('div',{class:'stack compact'},el('h3',{text:m.name}),...records.slice(-3).map(r=>{const x=r.result.lines.find(l=>l.id===m.id);return el('div',{class:'amount-row'},el('span',{text:periodLabel(r.period)}),el('strong',{text:quantity(x.usage)+' '+m.unit}));})))));
}
export function settingsView(state){
  return el('div',{class:'stack'},heading('Настройки','Тарифы, данные и резервные копии'),
    el('section',{class:'card stack'},heading('История тарифов','Новый тариф действует с выбранного месяца. Сохранённые расчёты не меняются.'),
      ...[...METERS,{id:'rent',name:'Аренда',unit:'месяц'}].map(m=>el('div',{class:'tariff-group'},el('h3',{text:m.name}),...(state.tariffs[m.id].length?state.tariffs[m.id].map(t=>el('div',{class:'amount-row muted'},el('span',{text:periodLabel(t.period)}),el('strong',{text:t.value+' ₽/'+m.unit}))):[el('p',{class:'muted',text:'Не настроено'})]),el('form',{class:'tariff-form',data:{tariff:m.id}},el('label',{class:'field'},el('span',{class:'field-label',text:'Действует с'}),el('input',{type:'month',name:'period',value:state.selected,required:''})),el('label',{class:'field'},el('span',{class:'field-label',text:'Сумма / тариф'}),el('input',{name:'value',type:'text',inputmode:'decimal',required:'',placeholder:'0,00'})),el('button',{type:'submit',class:'button secondary'},'Добавить / изменить'))))),
    el('section',{class:'card stack'},heading('Резервная копия','Хранится на устройстве. Скачивайте копию перед удалением приложения.'),button('Скачать JSON','backup'),button('Восстановить JSON','restore')));
}
