import { emptyState, validateState } from '../domain/state.js';
// One versioned document, one atomic IndexedDB transaction. No personal data in the bundle.
const DB='kvartplata_local_v1', STORE='state', KEY='ledger';
function open(){
  return new Promise((resolve,reject)=>{
    const req=indexedDB.open(DB,1);
    req.onupgradeneeded=()=>req.result.createObjectStore(STORE);
    req.onsuccess=()=>{req.result.onversionchange=()=>req.result.close();resolve(req.result);};
    req.onerror=()=>reject(req.error);req.onblocked=()=>reject(new Error('Закройте другую вкладку приложения'));
  });
}
export class Repository {
  constructor(db){this.db=db;}
  static async open(){return new Repository(await open());}
  async load(){
    return new Promise((resolve,reject)=>{
      const req=this.db.transaction(STORE).objectStore(STORE).get(KEY);
      req.onsuccess=()=>{try{resolve(req.result?validateState(req.result):emptyState());}catch(e){reject(e);}};
      req.onerror=()=>reject(req.error);
    });
  }
  async save(state,expectedRevision){
    if(!Number.isSafeInteger(expectedRevision)||expectedRevision<0||expectedRevision===Number.MAX_SAFE_INTEGER)throw new Error('Некорректная ревизия');
    const snapshot=validateState(state);snapshot.revision=expectedRevision+1;
    return new Promise((resolve,reject)=>{
      const tx=this.db.transaction(STORE,'readwrite'), store=tx.objectStore(STORE);
      let conflict=false;
      const read=store.get(KEY);
      read.onsuccess=()=>{
        if((read.result?.revision??0)!==expectedRevision){conflict=true;tx.abort();return;}
        try{store.put(snapshot,KEY);}catch{tx.abort();}
      };
      tx.oncomplete=()=>resolve(snapshot.revision);
      tx.onabort=()=>reject(conflict?new Error('Данные изменились в другой вкладке. Перезагрузите приложение.'):tx.error||new Error('Сохранение прервано'));
      tx.onerror=()=>{};
    });
  }
}
