let x,session
const mem=()=>new Uint8Array(x.memory.buffer)
function put(bytes){
 const ptr=x.tinyasr_alloc(bytes.length)
 mem().set(bytes,ptr)
 return [ptr,bytes.length]
}
function string(ptr){
 if(!ptr) return ''
 const b=mem()
 return new TextDecoder().decode(b.subarray(ptr,b.indexOf(0,ptr)))
}
async function inflate(buf){
 return new Uint8Array(await new Response(new Blob([buf]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer())
}
async function init([weights,vad,language]){
 const wasm=await (await fetch('tinyasr.wasm')).arrayBuffer()
 x=(await WebAssembly.instantiate(wasm,{env:{now:()=>performance.now()/1000}})).instance.exports
 const a=put(await inflate(weights)),v=put(await inflate(vad)),err=x.tinyasr_alloc(512)
 mem()[err]=0
 const model=x.tinyasr_load(...a,...v,err,512)
 x.tinyasr_dealloc(...a)
 x.tinyasr_dealloc(...v)
 if(!model) throw Error(string(err)||'خطای بارگذاری گفتار')
 const lang=put(new TextEncoder().encode(language+'\0'))
 session=x.tinyasr_session_new(model,lang[0],x.tinyasr_clock(),1,0,err,512)
 if(!session) throw Error(string(err)||'خطای آغاز گفتار')
 x.tinyasr_dealloc(...lang)
 x.tinyasr_dealloc(err,512)
}
self.onmessage=async({data:{id,name,args}})=>{
 try{
  let result=[]
  if(name==='init') await init(args)
  else if(name==='finish'){
   result=JSON.parse(string(x.tinyasr_session_finish(session)))
   x.tinyasr_session_free(session)
  }else{
   const pcm=args[0], p=put(new Uint8Array(pcm.buffer))
   result=JSON.parse(string(x.tinyasr_session_push(session,p[0],pcm.length)))
   x.tinyasr_dealloc(...p)
  }
  postMessage({id,result})
 }catch(e){postMessage({id,error:{message:e.message}})}
}
