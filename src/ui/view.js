import { METERS, calculate, money, quantity, decimal, periodLabel, parseScaled } from '../domain/billing.js';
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
  const input=el('input',{type:kind==='month'?'month':'text',inputmode:kind==='decimal'?'decimal':'text',value,class:'field__input',autocomplete:'off',maxlength:kind==='text'?500:32,data:{field:key},...(readOnly?{readonly:''}:{})});
  return el('label',{class:'field'},el('span',{class:'field__label',text:label}),input,el('small',{class:'field-error',data:{error:key}}));
}
function serviceHeader(m,amount,subtitle){
  return el('div',{class:'service-card__header'},el('div',{class:'service-identity'},el('span',{class:'service-icon'},icon(m.icon)),el('div',{class:'service-meta'},el('h2',{text:m.name}),el('p',{text:subtitle}))),el('strong',{class:'service-total',data:{amount:m.id},text:amount}));
}
function meterCard(m,d){
  const row=d.meters[m.id];
  return el('article',{class:'service-card meter'},
    serviceHeader(m,'—','По счётчику'),
    el('div',{class:'fields-grid fields-grid--meter'},
      field('Было',m.id+'.prev',row.prev),field('Стало',m.id+'.curr',row.curr),field('Тариф, ₽/'+m.unit,m.id+'.rate',row.rate)),
    el('div',{class:'usage-row'},el('span',{text:'Израсходовано'}),el('strong',{data:{usage:m.id},text:'—'})));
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
  return el('article',{class:'service-card'},serviceHeader({id:'rent',name:'Аренда',icon:'house'},'—','Фиксированный платёж'),field('Сумма, ₽','rent',d.rent));
}
export function monthView(state){
  const p=state.selected,d=getDraft(state),record=state.records[p];
  if(d){
    const r=calculate(d);
    return el('div',{class:'stack'},summary(r,p),sectionTitle('Расчёт','Ежемесячные расходы'),
      record?el('aside',{class:'editing-banner'},el('span',{},icon('pencil')),el('p',{text:'Редактирование сохранённого месяца'})):null,
      el('div',{class:'services'},rentCard(d),...METERS.map(m=>meterCard(m,d))),
      el('section',{class:'service-card stack'},heading('Дополнительно'),el('div',{class:'fields-grid extra-grid'},field('Начисления, ₽','extra',d.extra),field('Зачёт / скидка, ₽','credit',d.credit),field('Уже оплачено, ₽','paid',d.paid)),field('Комментарий','note',d.note,{kind:'text'})),
      el('section',{class:'actions-card calc-actions'},heading('Завершение расчёта'),el('div',{data:{summary:'breakdown'}}),
        el('label',{class:'remember'},el('input',{type:'checkbox',id:'remember-tariffs',...((d.rememberTariffs??!record)?{checked:''}:{})}),'Запомнить эти тарифы для следующих месяцев'),
        el('div',{class:'continuity',data:{summary:'continuity'}}),
        el('div',{class:'actions'},button('Сохранить месяц','save','primary'),button('Поделиться','share-draft')),record?button('Отменить редактирование','cancel'):button('Очистить черновик','discard-draft','text-button'),
        button('Применить тарифы из настроек','apply-tariffs','text-button')));
  }
  if(!record)return el('div',{},summary(null,p),heading('Нет данных'));
  const r=record.result;
  return el('div',{class:'stack'},summary(r,p),sectionTitle('Расчёт','Сохранённый месяц'),
    el('aside',{class:'editing-banner editing-banner--saved'},el('span',{},icon('check')),el('p',{text:'Тарифы и показания зафиксированы.'})),
    el('div',{class:'services'},el('article',{class:'service-card saved-service'},serviceHeader({id:'rent',name:'Аренда',icon:'house'},money(r.rent),'Фиксированный платёж')),
    ...METERS.map(m=>{
      const line=r.lines.find(x=>x.id===m.id);
      return el('article',{class:'service-card saved-service'},serviceHeader(m,money(line.amount),'По счётчику'),el('div',{class:'saved-readings'},el('span',{text:'Было '+quantity(line.prev)}),el('span',{text:'Стало '+quantity(line.curr)})),el('div',{class:'usage-row'},el('span',{text:quantity(line.usage)+' '+m.unit}),el('strong',{text:decimal(line.rate,4)+' ₽ / '+m.unit})));
    })),
    el('section',{class:'actions-card calc-actions'},heading('Расчёт'),[amount('Аренда',r.rent),amount('Коммунальные',r.utilities),amount('Дополнительно',r.extra),amount('Начислено',r.accrued),amount('Зачёт',r.credit),amount('Оплачено',r.paid),amount('Остаток',r.due)],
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
    if(usage)usage.textContent=line?quantity(line.usage)+' '+m.unit:'—';
  }
  const set=(key,text)=>{const n=root.querySelector('[data-summary="'+key+'"]');if(n)n.textContent=text;};
  const rentNode=root.querySelector('[data-amount="rent"]');if(rentNode){try{rentNode.textContent=money(parseScaled(draft.rent,2));}catch{rentNode.textContent='—';}}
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
  return el('div',{class:'stack'},sectionTitle('История','Сохранённые периоды'),
    button('Открыть новый месяц','new-month','primary'),records.length||drafts.length?null:el('div',{class:'empty-state empty',text:'Пока нет расчётов'}),
    ...records.map(r=>el('button',{class:'history-row history-item',type:'button',data:{action:'open-month',period:r.period}},el('span',{class:'grow'},el('strong',{text:periodLabel(r.period)}),el('small',{class:'muted',text:state.drafts[r.period]?'Есть несохранённые изменения':r.result.due?'Остаток '+money(r.result.due):r.result.overpayment?'Переплата '+money(r.result.overpayment):'Нет остатка'})),el('strong',{text:money(r.result.accrued)}),icon('chevron-right'))),
    ...drafts.map(d=>el('button',{class:'history-row history-item',type:'button',data:{action:'open-month',period:d.period}},el('span',{class:'grow'},el('strong',{text:periodLabel(d.period)}),el('small',{class:'muted',text:'Черновик'})),icon('chevron-right'))));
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
  return el('div',{class:'stack'},sectionTitle('Настройки','Управление приложением'),
    el('section',{class:'chart-card stack'},heading('История тарифов','Новый тариф действует с выбранного месяца. Сохранённые расчёты не меняются.'),
      ...[...METERS,{id:'rent',name:'Аренда',unit:'месяц'}].map(m=>el('div',{class:'tariff-group'},el('h3',{text:m.name}),...(state.tariffs[m.id].length?state.tariffs[m.id].map(t=>el('div',{class:'amount-row muted'},el('span',{text:periodLabel(t.period)}),el('strong',{text:t.value+' ₽/'+m.unit}))):[el('p',{class:'muted',text:'Не настроено'})]),el('form',{class:'tariff-form',data:{tariff:m.id}},el('label',{class:'field'},el('span',{class:'field__label',text:'Действует с'}),el('input',{type:'month',class:'field__input',name:'period',value:state.selected,required:''})),el('label',{class:'field'},el('span',{class:'field__label',text:'Сумма / тариф'}),el('input',{name:'value',class:'field__input',type:'text',inputmode:'decimal',required:'',placeholder:'0,00'})),el('button',{type:'submit',class:'button button--secondary'},'Добавить / изменить'))))),
    el('section',{class:'chart-card stack'},heading('Резервная копия','Хранится на устройстве. Скачивайте копию перед удалением приложения.'),button('Скачать JSON','backup'),button('Восстановить JSON','restore')));
}
