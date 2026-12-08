import {Capacitor} from '@capacitor/core';
import {App} from '@capacitor/app';
import {Filesystem,Directory} from '@capacitor/filesystem';
import {Share} from '@capacitor/share';
if(Capacitor.isNativePlatform()){
  const dataUrl=blob=>new Promise((resolve,reject)=>{
    const reader=new FileReader();reader.onload=()=>resolve(String(reader.result).split(',')[1]);reader.onerror=()=>reject(reader.error);reader.readAsDataURL(blob);
  });
  globalThis.kvartplataNative={async share(blob,name){
    const safe=name.replace(/[^\w.-]/g,'_');
    const data=await dataUrl(blob);
    const result=await Filesystem.writeFile({path:safe,data,directory:Directory.Cache});
    await Share.share({title:'Квартплата',files:[result.uri],dialogTitle:'Сохранить или отправить'});
  }};
  let handlingBack=false;
  App.addListener('backButton',async()=>{
    if(handlingBack)return;
    handlingBack=true;
    try{if(!(await globalThis.onNativeBack?.()))await App.exitApp();}
    finally{handlingBack=false;}
  });
}
