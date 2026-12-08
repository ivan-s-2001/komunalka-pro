import { METERS, isPeriod, shiftPeriod, parseScaled, decimal } from '../domain/billing.js';
const MAX_BYTES=25*1024*1024, MAX_ENTRY=20*1024*1024;
const decoder=new TextDecoder('utf-8',{fatal:true});
function xml(text){
  const doc=new DOMParser().parseFromString(text,'application/xml');
  if(doc.querySelector('parsererror'))throw new Error('Повреждён XML в Excel');
  return doc;
}
async function unzip(buffer){
  if(buffer.byteLength>MAX_BYTES)throw new Error('Максимальный размер файла — 25 МБ');
  const bytes=new Uint8Array(buffer), v=new DataView(buffer);
  let end=-1;
  for(let i=bytes.length-22;i>=Math.max(0,bytes.length-65557);i--)if(v.getUint32(i,true)===0x06054b50&&i+22+v.getUint16(i+20,true)===bytes.length){end=i;break;}
  if(end<0||v.getUint16(end+4,true)!==0||v.getUint16(end+6,true)!==0)throw new Error('Некорректный архив XLSX');
  const count=v.getUint16(end+10,true);let offset=v.getUint32(end+16,true);const entries=new Map();
  if(count>2000)throw new Error('Слишком много файлов в архиве');
  for(let i=0;i<count;i++){
    if(offset+46>bytes.length||v.getUint32(offset,true)!==0x02014b50)throw new Error('Повреждён архив');
    const flags=v.getUint16(offset+8,true),method=v.getUint16(offset+10,true),size=v.getUint32(offset+20,true),uncompressed=v.getUint32(offset+24,true);
    const nameLen=v.getUint16(offset+28,true),extraLen=v.getUint16(offset+30,true),commentLen=v.getUint16(offset+32,true),local=v.getUint32(offset+42,true);
    const next=offset+46+nameLen+extraLen+commentLen;if(next>bytes.length)throw new Error('Повреждён архив');
    const name=decoder.decode(bytes.slice(offset+46,offset+46+nameLen));offset=next;
    if(!/^xl\/(?:workbook\.xml|_rels\/workbook\.xml\.rels|sharedStrings\.xml|worksheets\/[\w.-]+\.xml)$/.test(name))continue;
    if(flags&1||uncompressed>MAX_ENTRY||local+30>bytes.length||v.getUint32(local,true)!==0x04034b50)throw new Error('Неподдерживаемый архив');
    const start=local+30+v.getUint16(local+26,true)+v.getUint16(local+28,true);
    if(start+size>bytes.length)throw new Error('Повреждён файл Excel');
    let data=bytes.slice(start,start+size);
    if(method===8){
      if(!globalThis.DecompressionStream)throw new Error('Обновите Android System WebView для импорта XLSX');
      const reader=new Blob([data]).stream().pipeThrough(new DecompressionStream('deflate-raw')).getReader();
      const chunks=[];let total=0;
      try{while(true){const {done,value}=await reader.read();if(done)break;total+=value.length;if(total>MAX_ENTRY)throw new Error('Слишком большой лист Excel');chunks.push(value);}}finally{await reader.cancel().catch(()=>{});}
      data=new Uint8Array(total);let at=0;for(const chunk of chunks){data.set(chunk,at);at+=chunk.length;}
    }else if(method!==0)throw new Error('Неподдерживаемое сжатие XLSX');
    if(data.length!==uncompressed)throw new Error('Повреждён файл Excel');
    entries.set(name,decoder.decode(data));
  }
  return entries;
}
const all=(node,tag)=>[...node.getElementsByTagNameNS('*',tag)];
const first=(node,tag)=>all(node,tag)[0];
function readSheet(entries){
  let path='xl/worksheets/sheet1.xml';
  if(entries.has('xl/workbook.xml')&&entries.has('xl/_rels/workbook.xml.rels')){
    const sheet=first(xml(entries.get('xl/workbook.xml')),'sheet');
    const id=sheet?.getAttributeNS('http://schemas.openxmlformats.org/officeDocument/2006/relationships','id')||sheet?.getAttribute('r:id');
    const relation=all(xml(entries.get('xl/_rels/workbook.xml.rels')),'Relationship').find(r=>r.getAttribute('Id')===id);
    const target=relation?.getAttribute('Target');
    if(target)path=target.startsWith('/')?target.slice(1):'xl/'+target;
  }
  if(!entries.has(path))throw new Error('Первый лист не найден');
  const shared=entries.has('xl/sharedStrings.xml')?all(xml(entries.get('xl/sharedStrings.xml')),'si').map(si=>all(si,'t').map(t=>t.textContent).join('')):[];
  const cells=new Map();
  for(const c of all(xml(entries.get(path)),'c')){
    const address=c.getAttribute('r'),type=c.getAttribute('t'),value=first(c,'v')?.textContent;
    if(type==='s')cells.set(address,shared[Number(value)]??'');
    else if(type==='inlineStr')cells.set(address,all(c,'t').map(t=>t.textContent).join(''));
    else if(value!==undefined)cells.set(address,value);
  }
  return cells;
}
const monthNames=['январь','февраль','март','апрель','май','июнь','июль','август','сентябрь','октябрь','ноябрь','декабрь'];
function column(n){let out='';while(n){n--;out=String.fromCharCode(65+n%26)+out;n=Math.floor(n/26);}return out;}
function cents(value){return parseScaled(String(value).replace(',','.'),2);}
function reading(value){return decimal(parseScaled(value,3),3);}
export function recordsFromCells(cells,lastPeriod){
  if(!isPeriod(lastPeriod))throw new Error('Укажите месяц и год последнего столбца');
  const get=(col,row)=>cells.get(col+row);
  if(!String(get('A',1)||'').toLowerCase().includes('месяц')||
    !String(get('A',2)||'').toLowerCase().includes('электричество')||
    !String(get('A',3)||'').toLowerCase().includes('горяч')||
    !String(get('A',4)||'').toLowerCase().includes('холод'))throw new Error('Неизвестный формат таблицы. Ожидается исходная таблица квартплаты.');
  const columns=[];
  for(let n=2;n<=240;n++){
    const col=column(n), name=String(get(col,1)||'').trim().toLowerCase().replace(/\s+\d+$/,'');
    if(!name)break;
    const month=monthNames.indexOf(name)+1;
    if(!month)throw new Error('Неизвестный месяц в столбце '+col);
    columns.push({col,month});
  }
  if(!columns.length)throw new Error('Нет месячных столбцов');
  const records={},warnings=[];
  const now=new Date().toISOString();
  for(let i=0;i<columns.length;i++){
    const {col,month}=columns[i],period=shiftPeriod(lastPeriod,i-columns.length+1);
    if(Number(period.slice(5))!==month)throw new Error('Месяц столбца '+col+' не совпадает с выбранным периодом');
    const meters={};
    for(let j=0;j<METERS.length;j++){
      const curr=reading(get(col,j+2)),used=parseScaled(get(col,j+5),3);
      const current=parseScaled(curr,3);
      if(used>current)throw new Error('Расход больше показания: '+col);
      const previous=i?parseScaled(get(columns[i-1].col,j+2),3):current-used;
      if(previous>current)throw new Error('Показание уменьшилось: '+col);
      if(current-previous!==used)warnings.push(period+': '+METERS[j].name+' — расход в таблице отличается от разницы показаний');
      meters[METERS[j].id]={prev:decimal(previous,3),curr,rate:''};
    }
    const electricity=cents(get(col,8)),water=cents(get(col,9)),accrued=cents(get(col,10));
    const credit=get(col,11)?cents(get(col,11)):0,reportedDue=get(col,12)?cents(get(col,12)):accrued;
    if(accrued-credit!==reportedDue)warnings.push(period+': итог к оплате отличается от начислений за вычетом зачёта');
    records[period]={period,source:'spreadsheet',savedAt:now,draft:{period,meters,rent:'',extra:'0',credit:decimal(credit,2),paid:'0',note:'Архив из Excel. Тарифы и фактическая оплата не подтверждены.'},result:{electricity,water,accrued,credit,reportedDue}};
  }
  return {records,warnings};
}
export async function importWorkbook(file,lastPeriod){return recordsFromCells(readSheet(await unzip(await file.arrayBuffer())),lastPeriod);}
