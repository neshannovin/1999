const source = 'https://huggingface.co/'
const files = [
 ['fa.tzf.gz',35815690,'88dce8f9af55e337f325834222808017fe5764a35e5a8ac52375b4779808e71f'],
 ['silero_vad.onnx.gz',1936861,'4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13'],
 ['model.faen.intgemm.alphas.bin',17141051,'aa326306c177e11129de5bfeba518abc499c0b6005492766748a9c9ea6f4c712'],
 ['lex.50.50.faen.s2t.bin',3896420,'4828cb060bd4375f8aabb85fed39c18aca52b738838394546f2ddbf707a6f28e'],
 ['vocab.faen.spm',843153,'bf36943053883d6c0fc98c2985f676a0a37042e796bad0e3df0a813d9d5393f4'],
 ['en-ru-uk.tzf.gz',33400935,'5215d4e6c90b9c119f1267862d83833ba5b6ea9c28c5df4ebefe4265e26f2f53'],
 ['model.enfa.intgemm.alphas.bin',17141051,'456ad3952bcc59d208c76baba4dcef340ee4239416bd760d6fec27f9a16228f8'],
 ['lex.50.50.enfa.s2t.bin',3631332,'8542e7fb2bfa3a11b89f8392b8adb0dbbf863cd34569488b7c4535a91c3ae6b4'],
 ['vocab.enfa.spm',843133,'6435d3d9d766159fe192ab90892540b438ad7adb7ab4ea4049f68d0b4cdea3bd']
].map(([name,size,key])=>({name,size,key,url:source+(name.endsWith('.gz')?
 'TelegramMessenger/TinyASR/resolve/main/models/':'assafvayner/translatte-pair-models/resolve/main/'+
 (name.includes('.enfa.')?'en-fa/':'fa-en/'))+name}))
const speechFiles={fa:[0,1],en:[5,1]}
const translationFiles={fa:[2,3,4],en:[6,7,8]}

const database = new Promise((resolve,reject)=>{
 const r=indexedDB.open('ava',1)
 r.onupgradeneeded=()=>r.result.createObjectStore('files')
 r.onsuccess=()=>resolve(r.result)
 r.onerror=()=>reject(r.error)
})
async function db(key,value){
 const d=await database
 return new Promise((resolve,reject)=>{
  const tx=d.transaction('files',value===undefined?'readonly':'readwrite')
  const s=tx.objectStore('files')
  const op=value===undefined?s.get(key):value===null?s.delete(key):s.put(value,key)
  tx.oncomplete=()=>resolve(op.result)
  tx.onabort=()=>reject(tx.error)
 })
}
async function validate(f,blob){
 const buf=await blob.arrayBuffer()
 const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',buf)),v=>v.toString(16).padStart(2,'0')).join('')
 if(hash!==f.key||blob.size!==f.size){
  await db(f.key,null)
  throw Error('فایل خراب است، دانلود را تکرار کنید — '+f.name)
 }
 return buf
}
async function readModel(i){
 const f=files[i], blob=await db(f.key)
 if(!blob||blob.size!==f.size) throw Error('ابتدا مدل‌ها را دانلود کنید')
 return validate(f,blob)
}
async function download(indices,signal,progress){
 const selected=indices.map(i=>files[i])
 const total=selected.reduce((n,f)=>n+f.size,0)
 let done=0
 for(const f of selected){
  let blob=await db(f.key)||new Blob()
  if(blob.size<f.size){
   const response=await fetch(f.url,{signal,credentials:'omit',cache:'no-store',
    headers:blob.size?{Range:'bytes='+blob.size+'-'}:{}})
   if(response.status===200) blob=new Blob()
   else if(response.status!==206) throw Error('خطای دریافت '+response.status)
   const reader=response.body.getReader()
   let parts=[],n=0
   for(;;){
    const r=await reader.read()
    if(!r.done){parts.push(r.value);n+=r.value.length}
    if(blob.size+n>f.size) throw Error('اندازهٔ مدل تغییر کرده است')
    progress(Math.floor(100*(done+blob.size+n)/total))
    if(n>=1048576||r.done){
     blob=new Blob([blob,...parts])
     await db(f.key,blob)
     parts=[];n=0
    }
    if(r.done) break
   }
  }
  if(blob.size<f.size) throw Error('دانلود ناقص است، ادامه دهید')
  await validate(f,blob)
  done+=f.size
  signal.throwIfAborted()
 }
}
