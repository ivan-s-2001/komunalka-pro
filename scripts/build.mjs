import {cp,mkdir,rm,readFile,writeFile} from 'node:fs/promises';
const native=process.argv.includes('--android');
await rm('dist',{recursive:true,force:true});await mkdir('dist',{recursive:true});
for(const p of ['index.html','styles.css','manifest.webmanifest','service-worker.js','icons','src'])await cp(p,'dist/'+p,{recursive:true});
await rm('dist/src/platform',{recursive:true,force:true});
if(native){
 const {build}=await import('esbuild');
 await build({entryPoints:['src/platform/native.js'],outfile:'dist/native.js',bundle:true,format:'iife',target:'es2022',minify:true});
 const html=await readFile('dist/index.html','utf8');
 await writeFile('dist/index.html',html.replace('<script type="module"','<script defer src="./native.js"></script><script type="module"'));
}
console.log(native?'Android assets ready':'Web assets ready');
