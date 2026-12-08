import { paymentText, periodLabel } from '../domain/billing.js';
export async function download(blob,name){
  if(globalThis.kvartplataNative)return globalThis.kvartplataNative.share(blob,name);
  const url=URL.createObjectURL(blob),a=document.createElement('a');a.href=url;a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(url),2000);
}
export async function copyText(text){
  if(navigator.clipboard&&window.isSecureContext)return navigator.clipboard.writeText(text);
  const input=document.createElement('textarea');input.value=text;document.body.append(input);input.select();
  const ok=document.execCommand('copy');input.remove();if(!ok)throw new Error('Не удалось скопировать');
}
export async function paymentImage(record){
  const lines=paymentText(record).split('\n'),c=document.createElement('canvas'),ctx=c.getContext('2d');
  c.width=960;c.height=160+lines.length*54;
  ctx.fillStyle='#f8f8fc';ctx.fillRect(0,0,c.width,c.height);ctx.fillStyle='#252535';ctx.font='bold 44px system-ui';ctx.fillText('Квартплата',48,74);
  let y=132;
  for(const [i,line] of lines.entries()){
    ctx.font=(i===0||line.startsWith('К оплате:')?'bold ':'')+'30px system-ui';
    ctx.fillStyle='#252535';ctx.fillText(line,48,y,864);y+=54;
  }
  return new Promise((resolve,reject)=>c.toBlob(blob=>blob?resolve(blob):reject(new Error('Не удалось создать PNG')),'image/png'));
}
export async function shareFile(blob,name){
  if(globalThis.kvartplataNative)return globalThis.kvartplataNative.share(blob,name);
  const file=new File([blob],name,{type:blob.type});
  if(navigator.share&&navigator.canShare?.({files:[file]})){
    try{return await navigator.share({files:[file],title:'Квартплата'});}catch(e){if(e.name==='AbortError')throw e;}
  }
  return download(blob,name);
}
