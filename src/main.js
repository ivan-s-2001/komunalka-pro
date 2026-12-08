import {calculate,finalize,shiftPeriod,localPeriod,paymentText,decimal,money} from './domain/billing.js';
import {selectMonth,getDraft,saveMonth,editMonth,cancelEdit,changeTariff,applyTariffs,validateState,readingConflicts,syncPreviousReadings,fillMissingDefaults,recordPayment,nextOpenPeriod,discardMonthDraft} from './domain/state.js';
import {Repository} from './data/repository.js';
import {el,monthView,historyView,analyticsView,settingsView,updateCalculation} from './ui/view.js';
import {download,copyText,paymentImage,shareFile} from './ui/share.js';
const root=document.querySelector('#view'),status=document.querySelector('#save-status'),notice=document.querySelector('#notice'),nav=document.querySelector('nav');
const dialog=document.querySelector('#dialog'),dialogBody=document.querySelector('#dialog-content'),dialogTitle=document.querySelector('#dialog-title');
let state,repo,tab='month',revision=0,queue=Promise.resolve(),blocked=false,showErrors=false,noticeTimer,pending=0,busy=false;
const views={month:monthView,history:historyView,analytics:analyticsView,settings:settingsView};
function toast(message,error=false){if(dialog.open){const feedback=dialog.querySelector('[data-dialog-feedback]');if(feedback){feedback.textContent=message;feedback.classList.toggle('error',error);return;}}notice.textContent=message;notice.classList.toggle('error',error);notice.hidden=false;clearTimeout(noticeTimer);noticeTimer=setTimeout(()=>notice.hidden=true,4500);}
function storageFailure(e){
  blocked=true;status.textContent='Ошибка сохранения';
  toast(e.message+' Скачайте резервную копию перед выходом.',true);
  lockFields();
}
function lockFields(){
  root.querySelectorAll('input,textarea,select').forEach(x=>x.disabled=blocked||busy);
  nav.inert=busy;root.inert=busy;
  dialog.querySelectorAll('button,input,select').forEach(x=>x.disabled=busy);
}
function persist(){
  if(blocked)return Promise.resolve(false);
  const snapshot=structuredClone(state);pending++;status.textContent='Сохранение…';
  queue=queue.then(async()=>{
    try{
      if(blocked)return false;
      revision=await repo.save(snapshot,revision);state.revision=revision;return true;
    }catch(e){storageFailure(e);return false;}
    finally{pending--;if(!blocked&&!pending&&!busy)status.textContent='Сохранено на устройстве';}
  });
  return queue;
}
async function commitState(next){
  if(busy||blocked)throw new Error('Сохранение недоступно');
  busy=true;lockFields();status.textContent='Сохранение…';
  try{
    await queue;
    if(blocked)return false;
    revision=await repo.save(next,revision);
    next.revision=revision;state=next;status.textContent='Сохранено на устройстве';return true;
  }catch(e){storageFailure(e);return false;}
  finally{busy=false;lockFields();}
}
function render(){
  root.replaceChildren(views[tab](state));
  for(const button of nav.querySelectorAll('button')){const active=button.dataset.tab===tab;button.classList.toggle('is-active',active);if(active)button.setAttribute('aria-current','page');else button.removeAttribute('aria-current');}
  if(tab==='month')updateCalculation(root,getDraft(state),showErrors,state);
  lockFields();
}
function openTab(next){if(!views[next])return;tab=next;showErrors=false;render();window.scrollTo(0,0);}
function openMonth(period){if(busy)return;if(blocked)throw new Error('Сохранение заблокировано');selectMonth(state,period);persist();openTab('month');}
function modal(title,...body){dialogTitle.textContent=title;dialogBody.replaceChildren(...body,el('p',{class:'dialog-feedback muted',data:{dialogFeedback:''},role:'status'}));if(!dialog.open)dialog.showModal();}
function closeModal(){if(dialog.open)dialog.close();}
function actionButton(label,action,primary=false){return el('button',{type:'button',class:'button '+(primary?'button--primary':'button--secondary'),data:{action}},label);}
function showShare(record){
  const text=paymentText(record);
  const pre=el('pre',{class:'share-preview',text});
  modal('Поделиться расчётом',pre,
    el('div',{class:'actions'},actionButton('Копировать текст','copy-share',true),actionButton('Поделиться PNG','png-share')),
    actionButton('Скачать PNG','download-png'));
  dialog.record=record;
}
function filePicker(accept,handler){
  const file=document.createElement('input');file.type='file';file.accept=accept;
  file.addEventListener('change',()=>{if(file.files[0])handler(file.files[0]).catch(e=>toast(e.message,true));},{once:true});file.click();
}
async function replaceState(next){
  next=structuredClone(next);selectMonth(next,next.selected);
  if(await commitState(next)){closeModal();openTab('month');toast('Данные восстановлены');}
}
async function saveCurrent(allowDiscontinuity=false,shareAfter=false){
  const d=getDraft(state);
  showErrors=true;
  const r=updateCalculation(root,d,true,state);
  if(!r?.ok){root.querySelector('[aria-invalid="true"]')?.focus();throw new Error('Проверьте значения');}
  const issues=readingConflicts(state,d);
  if(issues.length&&!allowDiscontinuity){
    modal('Показания не совпадают',el('p',{text:'Соседние сохранённые месяцы не будут изменены. Проверьте показания или подтвердите осознанное расхождение.'}),el('ul',{},...issues.map(i=>el('li',{text:i.message}))),actionButton('Сохранить с расхождением',shareAfter?'confirm-save-share':'confirm-save',true));
    return;
  }
  const next=structuredClone(state);
  saveMonth(next,{rememberTariffs:d.rememberTariffs??!state.records[d.period],allowDiscontinuity});
  if(await commitState(next)){showErrors=false;closeModal();render();window.scrollTo(0,0);if(shareAfter)showShare(state.records[d.period]);else toast('Месяц сохранён');}
}
async function onAction(a,button){
  if(busy)return;
  if(blocked&&!['backup','share-record','copy-share','png-share','download-png'].includes(a))throw new Error('Сохранение заблокировано. Скачайте резервную копию.');
  switch(a){
    case 'choose-period':{
      const input=el('input',{id:'period-value',class:'field__input',type:'month',value:state.selected,min:'1900-01',max:'9999-12','aria-label':'Расчётный период'});
      modal('Расчётный период',el('div',{class:'period-controls'},actionButton('‹','period-back'),input,actionButton('›','period-forward')),actionButton('Открыть месяц','confirm-period',true));break;
    }
    case 'period-back':case 'period-forward':{
      const input=document.querySelector('#period-value');input.value=shiftPeriod(input.value,a==='period-back'?-1:1);break;
    }
    case 'confirm-period':{
      const period=document.querySelector('#period-value').value;if(tab==='settings'){selectMonth(state,period);persist();render();}else openMonth(period);closeModal();break;
    }
    case 'previous':openMonth(shiftPeriod(state.selected,-1));break;
    case 'next':openMonth(shiftPeriod(state.selected,1));break;
    case 'new-month':openMonth(nextOpenPeriod(state));break;
    case 'open-month':openMonth(button.dataset.period);break;
    case 'save':await saveCurrent();break;
    case 'save-share':await saveCurrent(false,true);break;
    case 'confirm-save-share':await saveCurrent(true,true);break;
    case 'confirm-save':await saveCurrent(true);break;
    case 'sync-previous':syncPreviousReadings(state);persist();render();break;
    case 'payment':{
      const rec=state.records[state.selected];if(!rec)throw new Error('Нет сохранённого расчёта');
      const input=el('input',{id:'payment-value',class:'field__input',type:'text',inputmode:'decimal',value:rec.result.due?decimal(rec.result.due,2):'',maxlength:'32',placeholder:'0,00'});
      dialog.paymentPeriod=rec.period;
      modal('Внести оплату',el('p',{text:'Остаток к оплате: '+money(rec.result.due)}),el('label',{class:'field'},el('span',{class:'field__label',text:'Сумма нового платежа, ₽'}),input),actionButton('Записать платёж','confirm-payment',true));
      input.focus();input.select();break;
    }
    case 'confirm-payment':{
      const input=document.querySelector('#payment-value'),next=structuredClone(state);
      recordPayment(next,dialog.paymentPeriod,input.value);
      if(await commitState(next)){closeModal();render();toast('Оплата учтена');}break;
    }
    case 'discard-draft':modal('Очистить черновик?',el('p',{text:'Введённые показания и суммы этого черновика будут удалены. Сохранённая история и тарифы не изменятся.'}),actionButton('Очистить','confirm-discard'));break;
    case 'confirm-discard':{
      const next=structuredClone(state);discardMonthDraft(next,state.selected);
      if(await commitState(next)){showErrors=false;closeModal();render();toast('Черновик очищен');}break;
    }
    case 'edit':editMonth(state);persist();render();break;
    case 'cancel':cancelEdit(state);persist();render();break;
    case 'apply-tariffs':modal('Применить тарифы?',el('p',{text:'Тарифы в открытом черновике будут заменены тарифами из настроек за этот месяц.'}),actionButton('Применить','confirm-tariffs',true));break;
    case 'confirm-tariffs':applyTariffs(state);persist();closeModal();render();break;
    case 'share-draft':{
      const d=getDraft(state);if(!calculate(d).ok){showErrors=true;updateCalculation(root,d,true,state);throw new Error('Заполните расчёт');}
      showShare(finalize(d));break;
    }
    case 'share-record':showShare(state.records[state.selected]);break;
    case 'copy-share':await copyText(paymentText(dialog.record));toast('Текст скопирован');break;
    case 'png-share':case 'download-png':{
      const rec=dialog.record,blob=await paymentImage(rec),name='kvartplata-'+rec.period+'.png';
      if(a==='download-png')await download(blob,name);else await shareFile(blob,name);break;
    }
    case 'backup':await download(new Blob([JSON.stringify(state,null,2)],{type:'application/json'}),'kvartplata-backup.json');break;
    case 'restore':filePicker('.json,application/json',async file=>{
      if(file.size>15*1024*1024)throw new Error('Слишком большой файл');
      const next=validateState(JSON.parse(await file.text()));
      dialog.pendingState=next;modal('Восстановление',el('p',{text:'В резервной копии месяцев: '+Object.keys(next.records).length+'. Текущие данные будут заменены. Сначала сохраните резервную копию.'}),actionButton('Скачать текущую копию','backup'),actionButton('Заменить данные','confirm-restore',true));
    });break;
    case 'confirm-restore':await replaceState(dialog.pendingState);break;
  }
}
document.addEventListener('click',e=>{
  const button=e.target.closest('button');
  if(!button||!state||busy)return;
  if(button.dataset.tab){openTab(button.dataset.tab);return;}
  if(button.dataset.action)onAction(button.dataset.action,button).catch(err=>{if(err.name!=='AbortError')toast(err.message,true);});
});
root.addEventListener('input',e=>{
  if(!state||blocked||busy||!e.target.dataset.field)return;
  const d=getDraft(state);if(!d)return;
  const key=e.target.dataset.field,value=e.target.value;
  if(key.includes('.')){const [id,field]=key.split('.');d.meters[id][field]=value;}else d[key]=value;
  persist();updateCalculation(root,d,showErrors,state);
});
root.addEventListener('keydown',e=>{
  if(e.key!=='Enter'||e.isComposing||e.target.tagName!=='INPUT'||!e.target.dataset.field?.endsWith('.curr'))return;
  e.preventDefault();
  const inputs=[...root.querySelectorAll('input[data-field$=".curr"]')],index=inputs.indexOf(e.target);
  if(index>=0&&index<inputs.length-1)inputs[index+1].focus();else root.querySelector('[data-action="save"]')?.focus();
});
root.addEventListener('change',e=>{
  if(busy||blocked)return;
  if(e.target.id==='remember-tariffs'&&getDraft(state)){getDraft(state).rememberTariffs=e.target.checked;persist();}
  if(e.target.dataset.control==='period'&&e.target.value)try{openMonth(e.target.value);}catch(err){toast(err.message,true);render();}
});
root.addEventListener('submit',e=>{
  if(!e.target.dataset.tariff)return;e.preventDefault();
  if(blocked||busy){toast('Сохранение заблокировано',true);return;}
  const data=new FormData(e.target);
  try{changeTariff(state,e.target.dataset.tariff,data.get('period'),data.get('value'));const draft=getDraft(state);if(draft&&!state.records[draft.period])fillMissingDefaults(state,draft);render();persist().then(ok=>{if(ok)toast('Тариф добавлен');});}
  catch(err){toast(err.message,true);}
});
document.querySelector('#dialog-close').addEventListener('click',()=>{if(!busy)closeModal();});
dialog.addEventListener('keydown',e=>{
  if(e.key!=='Enter'||e.isComposing||e.target.tagName!=='INPUT')return;
  const action=e.target.id==='payment-value'?'confirm-payment':e.target.id==='period-value'?'confirm-period':null;
  if(action){e.preventDefault();onAction(action,e.target).catch(err=>toast(err.message,true));}
});
dialog.addEventListener('cancel',e=>{if(busy)e.preventDefault();});
dialog.addEventListener('click',e=>{if(e.target===dialog&&!busy)closeModal();});
globalThis.onNativeBack=async()=>{
  if(busy)return true;
  if(dialog.open){closeModal();return true;}
  if(state&&tab!=='month'){openTab('month');return true;}
  await queue;
  if(blocked){toast('Данные не сохранены. Скачайте резервную копию.',true);return true;}
  return false;
};
window.addEventListener('beforeunload',event=>{
  if(pending||busy||blocked){event.preventDefault();event.returnValue='';}
});
async function initialize(){
  try{repo=await Repository.open();state=await repo.load();revision=state.revision;selectMonth(state,state.selected);render();await persist();}
  catch(e){root.replaceChildren(el('div',{class:'card stack'},el('h2',{text:'Не удалось открыть хранилище'}),el('p',{text:e.message})));status.textContent='Хранилище недоступно';}
}
initialize();
if('serviceWorker' in navigator&&location.protocol!=='file:'&&!window.Capacitor?.isNativePlatform?.())navigator.serviceWorker.register('./service-worker.js').catch(()=>{});
