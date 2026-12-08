import { METERS, calculate, money, quantity, decimal, periodLabel, parseScaled, resolveTariff } from '../domain/billing.js';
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
const button=(text,action,style='secondary',data={})=>el('button',{type:'button',class:'button '+({'primary':'button--primary','secondary':'button--secondary','text-button':'button--text','icon-button':'icon-button'}[style]||style),data:{action,...data}},text);
const heading=(text,sub)=>el('header',{class:'section-head'},el('h2',{text}),sub?el('p',{class:'muted',text:sub}):null);
const amount=(label,n)=>el('div',{class:'amount-row'},el('span',{text:label}),el('strong',{text:money(n)}));
function field(label,key,value,{kind='decimal',readOnly=false}={}){
  const input=el('input',{type:kind==='month'?'month':'text',inputmode:kind==='decimal'?'decimal':'text',value,class:'field__input',autocomplete:'off',maxlength:kind==='text'?500:32,data:{field:key},...(key.endsWith('.curr')?{enterkeyhint:key.startsWith('coldWater')?'done':'next'}:{}),...(readOnly?{readonly:''}:{})});
  return el('label',{class:'field'},el('span',{class:'field__label',text:label}),input,el('small',{class:'field-error',data:{error:key}}));
}
function serviceHeader(m,amount,subtitle){
  return el('div',{class:'service-card__header'},el('div',{class:'service-identity'},el('span',{class:'service-icon'},icon(m.icon)),el('div',{class:'service-meta'},el('h2',{text:m.name}),el('p',{text:subtitle}))),el('strong',{class:'service-total',data:{amount:m.id},text:amount}));
}
function expandable(title,subtitle,content,{open=false,className=''}={}){
  return el('details',{class:'disclosure '+className,...(open?{open:''}:{})},
    el('summary',{},el('span',{class:'disclosure-copy'},el('strong',{text:title}),subtitle?el('small',{text:subtitle}):null),icon('chevron-down')),
    el('div',{class:'disclosure-body'},content));
}
function valid(value,places){try{parseScaled(value,places);return true;}catch{return false;}}
function meterCard(m,d){
  const row=d.meters[m.id], needsSetup=!valid(row.prev,3)||!valid(row.rate,4);
  return el('article',{class:'service-card meter'},
    serviceHeader(m,'—','По счётчику'),
    el('div',{class:'reading-row'},
      el('div',{class:'previous-reading'},el('span',{class:'field__label',text:'Предыдущее'}),el('strong',{data:{previous:m.id},text:row.prev||'—'}),el('small',{class:'muted',text:m.unit})),
      field('Текущее, '+m.unit,m.id+'.curr',row.curr)),
    el('div',{class:'usage-row'},el('span',{text:'Расход'}),el('strong',{data:{usage:m.id},text:'—'})),
    expandable('Изменить предыдущие показания и тариф',null,el('div',{class:'fields-grid two-columns'},field('Предыдущее',m.id+'.prev',row.prev),field('Тариф, ₽/'+m.unit,m.id+'.rate',row.rate)),{open:needsSetup,className:'meter-disclosure'}));
}
function periodNav(period){
  return el('div',{class:'period-row'},el('button',{type:'button',class:'period-picker',data:{action:'choose-period'},'aria-haspopup':'dialog'},
    el('span',{class:'period-picker__icon'},icon('calendar-days')),
    el('span',{class:'period-picker__copy'},el('small',{text:'Расчётный период'}),el('strong',{class:'period-picker__label',text:periodLabel(period)})),
    el('span',{class:'period-picker__chevron'},icon('chevron-down'))));
}
function summary(r,period){
  return el('section',{class:'total-card','aria-label':'Итог расчёта'},
    el('div',{class:'total-card__glow','aria-hidden':'true'}),
    periodNav(period),
    el('div',{class:'total-row'},el('div',{class:'total-main'},el('p',{class:'total-label',data:{summary:'label'},text:r?.ok?'Осталось оплатить':'К оплате'}),el('p',{class:'total-value',data:{summary:'due'},text:r?.ok?money(r.due):'—'}))),
    el('div',{class:'total-footer'},el('span',{data:{summary:'details'},text:r?.ok?'Начислено '+money(r.accrued)+' · оплачено '+money(r.paid):'Введите показания и тарифы'})),
    el('p',{class:'total-overpayment',data:{summary:'overpayment'},text:r?.overpayment?'Переплата '+money(r.overpayment):''}));
}
function sectionTitle(title,kicker){
  return el('div',{class:'section-heading'},el('div',{},el('p',{class:'section-kicker',text:kicker}),el('h1',{text:title})));
}
function rentCard(d){
  return el('article',{class:'service-card rent-card'},serviceHeader({id:'rent',name:'Аренда',icon:'house'},'—','Фиксированный платёж'),
    expandable('Изменить сумму',null,field('Аренда, ₽','rent',d.rent),{open:!valid(d.rent,2)}));
}
function breakdown(r){
  return [amount('Аренда',r.rent),amount('Коммунальные услуги',r.utilities),
    ...(r.extra?[amount('Дополнительные начисления',r.extra)]:[]),
    amount('Начислено',r.accrued),...(r.credit?[amount('Зачёт',r.credit)]:[]),
    ...(r.paid?[amount('Оплачено',r.paid)]:[]),amount('К оплате',r.due),
    ...(r.overpayment?[amount('Переплата',r.overpayment)]:[])];
}
export function monthView(state){
  const p=state.selected,d=getDraft(state),record=state.records[p];
  if(d){
    const r=calculate(d);
    return el('div',{class:'stack'},summary(r,p),sectionTitle('Расчёт','Ежемесячные расходы'),
      record?el('aside',{class:'editing-banner'},el('span',{},icon('pencil')),el('p',{text:'Редактирование сохранённого месяца'})):null,
      el('p',{class:'entry-hint muted',text:'Введите текущие показания. Предыдущие значения и тарифы подставляются, если уже известны.'}),
      el('div',{class:'services'},...METERS.map(m=>meterCard(m,d)),rentCard(d)),
      el('section',{class:'service-card stack adjustment-card'},
        expandable('Дополнительные начисления и зачёты','При необходимости',[
          el('div',{class:'fields-grid two-columns'},field('Начисления, ₽','extra',d.extra),field('Зачёт / скидка, ₽','credit',d.credit),field('Уже оплачено, ₽','paid',d.paid)),
          field('Комментарий','note',d.note,{kind:'text'})],{open:!['extra','credit','paid'].every(k=>d[k]==='0')||Boolean(d.note)})),
      el('section',{class:'actions-card calc-actions'},
        el('div',{class:'continuity',data:{summary:'continuity'}}),
        el('div',{class:'action-total'},el('span',{text:'К оплате'}),el('strong',{data:{summary:'bottom-total'},text:'—'})),
        button('Сохранить месяц','save','primary'),
        button('Сохранить и поделиться','save-share'),
        expandable('Детали расчёта',null,el('div',{data:{summary:'breakdown'}})),
        expandable('Настройки расчёта',null,[
          el('label',{class:'remember'},el('input',{type:'checkbox',id:'remember-tariffs',...((d.rememberTariffs??!record)?{checked:''}:{})}),'Запомнить тарифы для следующих месяцев'),
          button('Применить тарифы из настроек','apply-tariffs','text-button'),
          record?button('Отменить редактирование','cancel','text-button'):button('Очистить черновик','discard-draft','text-button')],{open:Boolean(record)})));
  }
  if(!record)return el('div',{},summary(null,p),heading('Нет данных'));
  const r=record.result;
  return el('div',{class:'stack'},summary(r,p),
    el('div',{class:'quick-actions'},button(r.due?'Внести оплату':'Записать оплату','payment','primary'),button('Поделиться','share-record')),
    sectionTitle('Расчёт','Сохранённый месяц'),
    el('aside',{class:'editing-banner editing-banner--saved'},el('span',{},icon('check')),el('p',{text:'Тарифы и показания зафиксированы.'})),
    el('div',{class:'services'},el('article',{class:'service-card saved-service'},serviceHeader({id:'rent',name:'Аренда',icon:'house'},money(r.rent),'Фиксированный платёж')),
    ...METERS.map(m=>{
      const line=r.lines.find(x=>x.id===m.id);
      return el('article',{class:'service-card saved-service'},serviceHeader(m,money(line.amount),'По счётчику'),el('div',{class:'saved-readings'},el('span',{text:'Было '+quantity(line.prev)}),el('span',{text:'Стало '+quantity(line.curr)})),el('div',{class:'usage-row'},el('span',{text:quantity(line.usage)+' '+m.unit}),el('strong',{text:decimal(line.rate,4)+' ₽ / '+m.unit})));
    })),
    el('section',{class:'actions-card calc-actions'},heading('Расчёт'),breakdown(r),button('Редактировать расчёт','edit','text-button'),record.draft.note?el('p',{class:'muted',text:record.draft.note}):null));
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
    const previous=root.querySelector('[data-previous="'+m.id+'"]');if(previous)previous.textContent=draft.meters[m.id].prev||'—';
    if(usage)usage.textContent=line?quantity(line.usage)+' '+m.unit:'—';
  }
  const set=(key,text)=>{const n=root.querySelector('[data-summary="'+key+'"]');if(n)n.textContent=text;};
  const rentNode=root.querySelector('[data-amount="rent"]');if(rentNode){try{rentNode.textContent=money(parseScaled(draft.rent,2));}catch{rentNode.textContent='—';}}
  set('label',r.ok?'Осталось оплатить':'К оплате');set('due',r.ok?money(r.due):'—');set('details',r.ok?'Начислено '+money(r.accrued)+' · оплачено '+money(r.paid):'Заполните все значения');
  set('bottom-total',r.ok?money(r.due):'—');
  set('overpayment',r.ok&&r.overpayment?'Переплата '+money(r.overpayment):'');
  const b=root.querySelector('[data-summary="breakdown"]');
  if(b)b.replaceChildren(...(r.ok?breakdown(r):[el('p',{class:'muted',text:'Расчёт появится после заполнения полей.'})]));
  for(const node of root.querySelectorAll('[data-error]')){
    const key=node.dataset.error,error=r.errors[key];
    node.textContent=showErrors?error||'':'';
    if(showErrors&&error){const details=node.closest('details');if(details)details.open=true;}
    const input=node.parentElement.querySelector('input');if(input)input.setAttribute('aria-invalid',String(Boolean(showErrors&&error)));
  }
  if(showErrors&&r.errors.total&&b)b.append(el('p',{class:'error',text:r.errors.total}));
  return r;
}
export function historyView(state){
  const periods=[...new Set([...Object.keys(state.records),...Object.values(state.drafts).filter(d=>isMeaningfulDraft(state,d)).map(d=>d.period)])].sort((a,b)=>b.localeCompare(a));
  const groups=new Map();
  for(const p of periods){
    const y=p.slice(0,4);if(!groups.has(y))groups.set(y,[]);groups.get(y).push(p);
  }
  return el('div',{class:'stack'},sectionTitle('История','Сохранённые периоды'),
    el('div',{class:'quick-actions'},button('Новый месяц','new-month','primary'),button('Выбрать месяц','choose-period')),
    !periods.length?el('div',{class:'empty-state'},el('div',{class:'empty-state__icon'},icon('history')),el('h2',{text:'Пока нет расчётов'}),el('p',{text:'Сохраните первый месяц, чтобы он появился в истории.'})):null,
    ...[...groups].map(([year,months])=>el('section',{class:'stack history-group'},el('h2',{class:'year-heading',text:year}),...months.map(p=>{
      const r=state.records[p],d=state.drafts[p];
      const label=d?(r?'Редактируется':'Черновик'):r.result.due?'К оплате '+money(r.result.due):r.result.overpayment?'Переплата '+money(r.result.overpayment):'Нет остатка';
      return el('button',{class:'history-row history-item',type:'button',data:{action:'open-month',period:p}},el('span',{class:'service-icon'},icon('calendar-days')),el('span',{class:'grow'},el('strong',{text:periodLabel(p)}),el('small',{class:'muted',text:label})),r?el('strong',{text:money(r.result.accrued)}):null,icon('chevron-right'));
    }))));
}
export function analyticsView(state){
  const records=Object.values(state.records).sort((a,b)=>a.period.localeCompare(b.period)).slice(-12);
  const max=Math.max(1,...records.map(r=>r.result.accrued));
  const sum=records.reduce((n,r)=>n+BigInt(r.result.accrued),0n);
  return el('div',{class:'stack'},sectionTitle('Статистика','Последние 12 сохранённых месяцев'),
    el('section',{class:'chart-card stack'},el('p',{class:'muted',text:'Всего начислено'}),el('h2',{class:'metric',text:sum<=BigInt(Number.MAX_SAFE_INTEGER)?money(Number(sum)):'Сумма слишком велика'}),records.length?records.map(r=>el('div',{class:'chart-row'},el('div',{class:'amount-row'},el('span',{text:periodLabel(r.period)}),el('strong',{text:money(r.result.accrued)})),el('div',{class:'bar-track'},el('div',{class:'bar',style:'width:'+Math.max(0,100*r.result.accrued/max)+'%'})))):el('p',{class:'muted',text:'Нет данных'})),
    el('section',{class:'chart-card stack'},heading('Потребление'),...METERS.map(m=>el('div',{class:'stack compact'},el('h3',{text:m.name}),...records.slice(-3).map(r=>{const x=r.result.lines.find(l=>l.id===m.id);return el('div',{class:'amount-row'},el('span',{text:periodLabel(r.period)}),el('strong',{text:quantity(x.usage)+' '+m.unit}));})))));
}
export function settingsView(state){
  const items=[...METERS,{id:'rent',name:'Аренда',unit:'месяц',icon:'house'}];
  return el('div',{class:'stack'},sectionTitle('Настройки','Управление приложением'),
    heading('Тарифы и аренда','Действующие значения для '+periodLabel(state.selected)),
    button('Выбрать расчётный период','choose-period'),
    ...items.map(m=>{
      const rate=resolveTariff(state.tariffs[m.id],state.selected);
      return el('article',{class:'service-card tariff-card'},serviceHeader(m,rate===''?'—':rate+' ₽',rate===''?'Не настроено':'За '+m.unit),
        expandable('Изменить тариф','История и дата начала действия',[
          ...state.tariffs[m.id].map(t=>el('div',{class:'amount-row muted'},el('span',{text:periodLabel(t.period)}),el('strong',{text:t.value+' ₽'}))),
          el('form',{class:'tariff-form',data:{tariff:m.id}},
            el('label',{class:'field'},el('span',{class:'field__label',text:'Действует с'}),el('input',{type:'month',class:'field__input',name:'period',value:state.selected,required:''})),
            el('label',{class:'field'},el('span',{class:'field__label',text:'Сумма / тариф'}),el('input',{name:'value',class:'field__input',type:'text',inputmode:'decimal',value:rate,required:'',placeholder:'0,00'})),
            el('button',{type:'submit',class:'button button--primary'},'Сохранить тариф'))],{open:rate===''}));
    }),
    heading('Данные'),
    el('section',{class:'service-card stack'},heading('Резервная копия','Все данные хранятся на устройстве.'),button('Скачать резервную копию','backup'),button('Восстановить из копии','restore')));
}
