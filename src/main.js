import {calculate,finalize,shiftPeriod,localPeriod,paymentText} from './domain/billing.js';
import {selectMonth,getDraft,saveMonth,editMonth,cancelEdit,changeTariff,applyTariffs,validateState} from './domain/state.js';
import {Repository} from './data/repository.js';
import {importWorkbook} from './data/spreadsheet.js';
import {el,monthView,historyView,analyticsView,settingsView,updateCalculation} from './ui/view.js';
import {download,copyText,paymentImage,shareFile} from './ui/share.js';
const root=document.querySelector('#view'),status=document.querySelector('#save-status'),notice=document.querySelector('#notice'),nav=document.querySelector('nav');
const dialog=document.querySelector('#dialog'),dialogBody=document.querySelector('#dialog-content'),dialogTitle=document.querySelector('#dialog-title');
let state,repo,tab='month',revision=0,queue=Promise.resolve(),blocked=false,showErrors=false,noticeTimer;
const views={month:monthView,history:historyView,analytics:analyticsView,settings:settingsView};
function toast(message,error=false){notice.textContent=message;notice.classList.toggle('error',error);notice.hidden=false;clearTimeout(noticeTimer);noticeTimer=setTimeout(()=>notice.hidden=true,4500);}
function persist(){
  if(blocked)return Promise.resolve(false);
  const snapshot=structuredClone(state);status.textContent='Сохранение…';
  queue=queue.then(async()=>{
    if(blocked)return false;
    try{revision=await repo.save(snapshot,revision);state.revision=revision;status.textContent='Сохранено на устройстве';return true;}
    catch(e){blocked=true;status.textContent='Ошибка сохранения';toast(e.message+' Скачайте резервную копию перед выходом.',true);return false;}
  });return queue;
}
function render(){
  root.replaceChildren(views[tab](state));
  for(const button of nav.querySelectorAll('button'))button.setAttribute('aria-current',button.dataset.tab===tab?'page':'false');
  if(tab==='month')updateCalculation(root,getDraft(state),showErrors);
}
function openTab(next){if(!views[next])return;tab=next;showErrors=false;render();window.scrollTo(0,0);}
function openMonth(period){if(blocked)throw new Error('Сохранение заблокировано');selectMonth(state,period);persist();openTab('month');}
function modal(title,...body){dialogTitle.textContent=title;dialogBody.replaceChildren(...body);if(!dialog.open)dialog.showModal();}
function closeModal(){if(dialog.open)dialog.close();}
function actionButton(label,action,primary=false){return el('button',{type:'button',class:'button '+(primary?'primary':'secondary'),data:{action}},label);}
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
  await queue;if(blocked)throw new Error('Сохранение заблокировано. Перезапустите приложение.');
  next.revision=revision;state=next;selectMonth(state,state.selected);const ok=await persist();render();if(ok)toast('Данные восстановлены');
}
async function onAction(a,button){
  if(blocked&&!['backup','share-record','copy-share','png-share','download-png'].includes(a))throw new Error('Сохранение заблокировано. Скачайте резервную копию.');
  switch(a){
    case 'previous':openMonth(shiftPeriod(state.selected,-1));break;
    case 'next':openMonth(shiftPeriod(state.selected,1));break;
    case 'new-month':openMonth(localPeriod());break;
    case 'open-month':openMonth(button.dataset.period);break;
    case 'save':{
      const r=updateCalculation(root,getDraft(state),true);showErrors=true;
      if(!r?.ok){root.querySelector('[aria-invalid="true"]')?.focus();throw new Error('Проверьте значения');}
      saveMonth(state,{rememberTariffs:document.querySelector('#remember-tariffs')?.checked===true});showErrors=false;const ok=await persist();render();if(ok)toast('Месяц сохранён');break;
    }
    case 'edit':editMonth(state);persist();render();break;
    case 'cancel':cancelEdit(state);persist();render();break;
    case 'apply-tariffs':modal('Применить тарифы?',el('p',{text:'Тарифы в открытом черновике будут заменены тарифами из настроек за этот месяц.'}),actionButton('Применить','confirm-tariffs',true));break;
    case 'confirm-tariffs':applyTariffs(state);persist();closeModal();render();break;
    case 'share-draft':{
      const d=getDraft(state);if(!calculate(d).ok){showErrors=true;updateCalculation(root,d,true);throw new Error('Заполните расчёт');}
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
    case 'confirm-restore':await replaceState(dialog.pendingState);closeModal();break;
    case 'import-xlsx':{
      const period=document.querySelector('#import-period').value;
      filePicker('.xlsx',async file=>{
        const imported=await importWorkbook(file,period);dialog.pendingImport=imported;
        const clashes=Object.keys(imported.records).filter(p=>state.records[p]||state.drafts[p]);
        modal('Предпросмотр импорта',el('p',{text:'Месяцев: '+Object.keys(imported.records).length+'. Пропущено совпадений: '+clashes.length+'.'}),el('p',{text:'Фактическая оплата и неизвестные тарифы не будут придуманы.'}),imported.warnings.length?el('details',{},el('summary',{text:'Расхождения: '+imported.warnings.length}),el('ul',{},...imported.warnings.map(w=>el('li',{text:w})))):null,actionButton('Импортировать отсутствующие','confirm-import',true));
      });break;
    }
    case 'confirm-import':{
      const imported=dialog.pendingImport;
      const next=structuredClone(state);
      for(const [p,r] of Object.entries(imported.records))if(!next.records[p]&&!next.drafts[p])next.records[p]=r;
      validateState(next);state=next;closeModal();const ok=await persist();openTab('history');if(ok)toast('История импортирована');break;
    }
  }
}
document.addEventListener('click',e=>{
  const button=e.target.closest('button');
  if(!button||!state)return;
  if(button.dataset.tab){openTab(button.dataset.tab);return;}
  if(button.dataset.action)onAction(button.dataset.action,button).catch(err=>{if(err.name!=='AbortError')toast(err.message,true);});
});
root.addEventListener('input',e=>{
  if(!state||blocked||!e.target.dataset.field)return;
  const d=getDraft(state);if(!d)return;
  const key=e.target.dataset.field,value=e.target.value;
  if(key.includes('.')){const [id,field]=key.split('.');d.meters[id][field]=value;}else d[key]=value;
  persist();updateCalculation(root,d,showErrors);
});
root.addEventListener('change',e=>{if(e.target.dataset.control==='period'&&e.target.value)try{openMonth(e.target.value);}catch(err){toast(err.message,true);}});
root.addEventListener('submit',e=>{
  if(!e.target.dataset.tariff)return;e.preventDefault();
  if(blocked){toast('Сохранение заблокировано',true);return;}
  const data=new FormData(e.target);
  try{changeTariff(state,e.target.dataset.tariff,data.get('period'),data.get('value'));persist();render();toast('Тариф добавлен');}
  catch(err){toast(err.message,true);}
});
document.querySelector('#dialog-close').addEventListener('click',closeModal);
dialog.addEventListener('click',e=>{if(e.target===dialog)closeModal();});
globalThis.onNativeBack=()=>{if(dialog.open){closeModal();return true;}if(state&&tab!=='month'){openTab('month');return true;}return false;};
async function initialize(){
  try{repo=await Repository.open();state=await repo.load();revision=state.revision;selectMonth(state,state.selected);render();await persist();}
  catch(e){root.replaceChildren(el('div',{class:'card stack'},el('h2',{text:'Не удалось открыть хранилище'}),el('p',{text:e.message})));status.textContent='Хранилище недоступно';}
}
initialize();
if('serviceWorker' in navigator&&location.protocol!=='file:'&&!window.Capacitor?.isNativePlatform?.())navigator.serviceWorker.register('./service-worker.js').catch(()=>{});
