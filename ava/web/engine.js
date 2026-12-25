function engine(path){
 const worker=new Worker(path), pending=new Map()
 let id=0
 function close(reason=Error('پردازش متوقف شد')){
  worker.terminate()
  for(const p of pending.values()) p.reject(reason)
  pending.clear()
 }
 worker.onerror=e=>close(Error(e.message||'خطای موتور'))
 worker.onmessage=({data:{id,result,error}})=>{
  const p=pending.get(id)
  if(!p)return
  pending.delete(id)
  error?p.reject(Error(error.message||'خطای پردازش')):p.resolve(result)
 }
 return {close,call(name,args=[],transfer=[]){
  return new Promise((resolve,reject)=>{
   pending.set(++id,{resolve,reject})
   worker.postMessage({id,name,args},transfer)
  })
 }}
}
async function speech(w,lang='fa'){
 const data=await Promise.all(speechFiles[lang].map(readModel))
 await w.call('init',[...data,lang],data)
}
async function translation(w,from='fa'){
 const pair=w.pair={from,to:from==='fa'?'en':'fa'}
 await w.call('initialize',[{cacheSize:0,useNativeIntGemm:false}])
 const data=await Promise.all(translationFiles[from].map(readModel))
 await w.call('loadTranslationModel',[pair,{model:data[0],shortlist:data[1],vocabs:[data[2]],config:{'gemm-precision':'int8shiftAlphaAll'}}],data)
}
async function translate(w,text){
 const [r]=await w.call('translate',[{models:[w.pair],texts:[{text,html:false,qualityScores:false}]}])
 const result=r?.target?.text
 if(typeof result!=='string'||!result.trim())throw Error('موتور ترجمه پاسخی برنگرداند')
 return result
}
