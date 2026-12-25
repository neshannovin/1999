const $=id=>document.getElementById(id)
const host=(cmd,value='')=>{
 const msg=cmd+'|'+value
 if(window.Android) Android.send(msg)
 else window.chrome?.webview?.postMessage(msg)
}
let language=localStorage.getItem('language')==='en'?'en':'fa'
const drafts={fa:['',''],en:['','']}
const statusText=t=>{
 $('status').textContent=t
 if(language==='en')$('intentStatus').textContent=run?.intent?t:''
}
let dual=true, busy=false, ready=false, controller, run, selected=[], present=new Set(), revision=0
function showGrammar(panel,text){
 panel.replaceChildren()
 panel.hidden=!text.trim()
 if(panel.hidden)return
 const {corrected,changes}=checkEnglish(text)
 const make=(parent,tag,value,style)=>{
  const node=document.createElement(tag)
  if(style)node.className=style
  node.textContent=value
  parent.append(node)
  return node
 }
 if(!changes.length){
  make(panel,'p','در قواعد بررسی‌شده خطایی پیدا نشد. ممکن است جمله هنوز نیاز به بازبینی داشته باشد.')
  return
 }
 make(panel,'button','کپی پیشنهاد','grammarCopy').onclick=()=>host('copy',corrected)
 make(panel,'h3','پیشنهاد گرامری')
 make(panel,'p',corrected,'fixedText').dir='ltr'
 for(const {before,after,reason} of changes){
  const item=make(panel,'article','','grammarItem')
  const example=make(item,'bdi','')
  example.dir='ltr'
  make(example,'del',before)
  make(example,'span',' → ')
  make(example,'ins',after)
  make(item,'p',reason)
 }
}
let reviewTimer
function reviewEnglish(delay=0){
 clearTimeout(reviewTimer)
 const show=()=>showGrammar($('review'),language==='en'?$('fa').value:'')
 if(delay)reviewTimer=setTimeout(show,delay)
 else show()
}
const available=ids=>ids.every(i=>present.has(i))
const primary=()=>[...speechFiles[language],...(dual?translationFiles[language]:[])]
const intentModels=[...speechFiles.fa,...translationFiles.fa]
function controls(){
 const locked=busy||!!run
 $('manual').disabled=locked||!$('fa').value.trim()
 $('record').disabled=busy||!!run?.intent||(!run&&!ready)
 $('language').disabled=$('both').disabled=$('dict').disabled=locked
 $('check').disabled=locked||!available(selected)
 $('save').disabled=!!run
 $('get').disabled=(busy&&!controller)||!!run
 $('intent').readOnly=locked
 $('fa').readOnly=locked||!!window.voiceOnly
 $('record').classList.toggle('live',!!run&&!run.intent)
 $('record').textContent=run&&!run.intent?'■  پایان ضبط':'●  شروع ضبط'
 $('intentRecord').disabled=busy||!!run&&!run.intent
 $('intentRecord').classList.toggle('live',!!run?.intent)
 $('intentRecord').textContent=run?.intent?'■ پایان ضبط':'● ضبط فارسی'
 $('suggest').disabled=locked||!$('intent').value.trim()
 $('copySuggestion').disabled=!$('suggestion').value.trim()
}
async function refresh(requested=primary(),title='مدل‌های این حالت'){
 const token=++revision
 const sizes=await Promise.all(files.map(async f=>(await db(f.key))?.size||0))
 if(token!==revision)return
 present=new Set(files.map((f,i)=>sizes[i]===f.size?i:-1))
 ready=available(primary())
 selected=requested
 const total=selected.reduce((n,i)=>n+files[i].size,0)
 const n=selected.reduce((n,i)=>n+sizes[i],0)
 $('info').textContent=title+' · '+(n/1e6).toFixed(1)+' از '+(total/1e6).toFixed(1)+' مگابایت'
 $('settings').open=!available(selected)
 $('get').hidden=available(selected)
 controls()
}
async function requireModels(ids,title){
 if(available(ids))return true
 await refresh(ids,title)
 if(available(ids))return true
 statusText('ابتدا '+title+' را دریافت کنید و دوباره تلاش کنید')
 $('settings').scrollIntoView({block:'nearest'})
 return false
}
function labels(){
 const en=language==='en'
 $('language').value=language
 $('fa').dir=en?'ltr':'rtl'
 $('en').dir=en?'rtl':'ltr'
 $('fa').placeholder=en?'Speak or type in English…':'فارسی صحبت کنید یا بنویسید…'
 $('en').placeholder=en?'ترجمهٔ فارسی':'English'
 $('sourceLabel').textContent=en?'متن انگلیسی':'متن فارسی'
 $('targetLabel').textContent=en?'ترجمهٔ فارسی':'ترجمهٔ انگلیسی'
 $('manual').textContent=en?'ترجمه به فارسی':'ترجمه به انگلیسی'
 reviewEnglish()
 $('intentPanel').hidden=!en
}
$('language').onchange=async()=>{
 drafts[language]=[$('fa').value,$('en').value]
 language=$('language').value
 if($('usePair').hidden)localStorage.setItem('language',language)
 $('fa').value=drafts[language][0]
 $('en').value=drafts[language][1]
 labels()
 await mode(true)
}
labels()
async function mode(on){
 dual=on
 ready=false;controls()
 document.querySelector('main').classList.toggle('dual',on)
 if(window.voiceOnly)$('dict').hidden=true
 $('dict').classList.toggle('active',!on)
 $('both').classList.toggle('active',on)
 $('english').hidden=!on
 statusText('')
 await refresh()
 if(!ready) statusText('برای راه‌اندازی اولیه، مدل‌ها را دریافت کنید')
}
$('dict').onclick=()=>mode(false)
$('both').onclick=()=>mode(true)
$('fa').oninput=()=>{lastSpeech='';$('en').value='';controls();reviewEnglish(350)}
$('intent').oninput=()=>{$('suggestion').value='';controls()}
$('copySuggestion').onclick=()=>host('copy',$('suggestion').value)
$('manual').onclick=()=>manualTranslation(false)
$('suggest').onclick=()=>manualTranslation(true)
$('intentRecord').onclick=async()=>{
 if(run?.intent)return stop()
 if(run||busy)return
 if(await requireModels(intentModels,'مدل‌های گفتار و ترجمهٔ فارسی'))return start(false,true)
}
function fields(intent){
 return {input:$(intent?'intent':'fa'),output:$(intent?'suggestion':'en'),lang:intent?'fa':language,intent}
}
async function manualTranslation(intent){
 const r=fields(intent)
 if(run||busy||!r.input.value.trim())return
 busy=true;controls()
 try{
  if(!intent)await mode(true)
  if(!await requireModels(translationFiles[r.lang],'مدل ترجمه'))return
  statusText('در حال ترجمه…')
  if(intent)$('intentStatus').textContent='در حال ترجمه…'
  r.cache=new Map()
  r.mt=engine('worker/translator-worker.js')
  await translation(r.mt,r.lang)
  await renderTranslation(r,true)
  statusText('ترجمه آماده است')
  r.output.scrollIntoView({block:'nearest'})
 }catch(e){
  statusText('خطای ترجمه · '+e.message)
  if(intent)$('intentStatus').textContent=$('status').textContent
  await refresh(translationFiles[r.lang],'مدل ترجمه')
 }finally{r.mt?.close();busy=false;controls()}
}
async function manage(check){
 if(controller){controller.abort();return}
 busy=true
 if(!check){controller=new AbortController();$('get').textContent='توقف'}
 controls()
 try{
  statusText('در حال بررسی…')
  if(check) for(const i of selected)await readModel(i)
  else await download(selected,controller.signal,n=>statusText('دریافت و بررسی مدل‌ها · '+n+'٪'))
  statusText('مدل‌ها آماده‌اند')
 }catch(e){statusText(e.name==='AbortError'?'متوقف شد، امکان ادامه وجود دارد':'خطا در دریافت یا بررسی مدل · '+e.message)}
 finally{
  controller=null;busy=false;$('get').textContent='دانلود یا ادامه'
  await refresh()
 }
}
$('get').onclick=()=>manage(false)
$('check').onclick=()=>manage(true)
$('copy').onclick=()=>host('copy',$('fa').value)
$('copyEn').onclick=()=>host('copy',$('en').value)
$('save').onclick=()=>host('save',$('fa').value)
$('keys').hidden=!window.chrome?.webview
$('shortcut').onchange=()=>host('key',String($('shortcut').selectedIndex))
window.keyIndex=i=>$('shortcut').selectedIndex=i
window.notice=statusText
const join=words=>words.map((w,i)=>(i&&!w.join?' ':'')+w.text).join('')
function update(r,events){
 if(run!==r)return
 for(const e of events){
  if(e.type==='partial')r.open=e.open.concat(e.tail)
  else if(e.type==='commit'||e.type==='replace'){
   if(e.type==='replace')r.words=[]
   r.words.push(...e.words)
   r.open=[]
  }
 }
 const text=join(r.words.concat(r.open)).trim()
 if(r.text===text)return
 r.text=text
 r.input.value=r.prefix+text
 r.input.scrollTop=r.input.scrollHeight
 if(!r.intent&&r.lang==='en'&&!r.ending)reviewEnglish(650)
 if(r.mt&&!r.timer&&!r.ending)scheduleTranslation(r)
}
function scheduleTranslation(r){
 r.timer=setTimeout(async()=>{
  const snapshot=r.text
  try{
   await renderTranslation(r)
   r.timer=null
   if(run===r&&!r.ending&&snapshot!==r.text)scheduleTranslation(r)
  }catch(e){translationFailure(r,e)}
 },550)
}
function translationFailure(r,e){
 if(run!==r)return
 if(!r.global){fail(r,e);return}
 r.mt?.close()
 r.mt=null
 r.output.value=''
 r.warning='ترجمه در دسترس نبود · '+e.message
}
async function renderTranslation(r,manual=false){
 const text=r.input.value.trim()
 const parts=text.match(/[^.!?؟\n]+[.!?؟]*|[.!?؟]+/gu)||[]
 let output=[]
 for(const part of parts){
  if(!part.trim())continue
  const words=part.trim().split(/\s+/)
  for(let i=0;i<words.length;i+=55){
   if(!manual&&run!==r)return
   const chunk=words.slice(i,i+55).join(' ')
   if(!r.cache.has(chunk)) r.cache.set(chunk,await translate(r.mt,chunk))
   output.push(r.cache.get(chunk))
  }
 }
 if(manual||run===r&&(!r.ending||text===r.input.value.trim())){
  r.output.value=output.join(' ')
  r.output.scrollTop=r.output.scrollHeight
 }
}
function release(r){
 if(r.nativeId)host('micStop',r.nativeId)
 clearTimeout(r.timer)
 r.stream?.getTracks().forEach(t=>t.stop())
 r.ctx?.close().catch(()=>{})
 r.asr?.close();r.mt?.close()
 run=null;busy=false;controls()
}
function fail(r,e){
 if(run!==r)return
 release(r)
 statusText('خطای ضبط یا پردازش · '+e.message)
 if(r.intent)$('intentStatus').textContent=$('status').textContent
 if(r.global){completeInsert(false);host('error',e.message)}
 refresh()
}
let sessionId=0,lastSpeech=''
function pushAudio(r,data){
 if(run===r)r.asr.call('push',[data],[data.buffer]).then(ev=>update(r,ev)).catch(e=>fail(r,e))
}
window.audioEvent=(id,type,payload)=>{
 const r=run
 if(!r||r.nativeId!==id)return
 if(type==='start')return r.started()
 if(type==='end'){
  r.rejected(Error('ضبط متوقف شد'))
  return r.drained()
 }
 if(type==='error'){
  const e=Error(payload)
  r.rejected(e)
  r.drained()
  fail(r,e)
  return
 }
 if(type==='pcm'){
  const bytes=Uint8Array.from(atob(payload),c=>c.charCodeAt(0))
  const data=Float32Array.from(new Int16Array(bytes.buffer),v=>v/32768)
  pushAudio(r,data)
 }
}
async function start(global=false,intent=false){
 if(run||busy||(!ready&&!global&&!intent)){
  if(global)host('error','ابتدا مدل گفتار را آماده کنید')
  return
 }
 const r=run={...fields(intent),global,words:[],open:[],cache:new Map(),text:''}
 if(!r.intent)lastSpeech=''
 r.prefix=global||(!r.intent&&window.voiceOnly)?'':r.input.value.trim()
 if(r.prefix)r.prefix+='\n'
 busy=true;controls();statusText('در حال آماده‌سازی…')
 try{
  if(!window.Android){
   r.ctx=new AudioContext()
   await r.ctx.resume()
   await r.ctx.audioWorklet.addModule('mic.js')
  }
  r.asr=engine('asr.js')
  await speech(r.asr,r.lang)
  if(intent||dual&&(!global||available(translationFiles[r.lang]))){
   try{
    r.mt=engine('worker/translator-worker.js')
    await translation(r.mt,r.lang)
   }catch(e){if(!global)throw e;translationFailure(r,e)}
  }
  if(r.stopRequested&&!global){release(r);statusText('ضبط لغو شد');return}
  if(window.Android){
   r.nativeId=++sessionId
   r.flushed=new Promise(resolve=>r.drained=resolve)
   await new Promise((resolve,reject)=>{
    r.started=resolve;r.rejected=reject
    host('micStart',r.nativeId)
   })
   if(run!==r)return
  }else{
  r.stream=await navigator.mediaDevices.getUserMedia({audio:{channelCount:1}})
  r.node=new AudioWorkletNode(r.ctx,'microphone')
  r.flushed=new Promise(resolve=>r.node.port.onmessage=({data})=>{
   if(!data)return resolve()
   pushAudio(r,data)
  })
  r.source=r.ctx.createMediaStreamSource(r.stream)
  r.source.connect(r.node).connect(r.ctx.destination)
  r.stream.getAudioTracks()[0].onended=()=>{if(run===r&&!busy)stop()}
  }
  if(global){
   draft=[$('fa').value,$('en').value]
   $('fa').value=''
   reviewEnglish()
  }
  r.output.value=''
  busy=false;controls();statusText('در حال شنیدن…')
  if(global)host('listening')
  if(r.stopRequested)stop()
 }catch(e){fail(r,e)}
}
async function stop(){
 const r=run
 if(!r)return
 if(busy){r.stopRequested=true;return}
 r.ending=true
 busy=true;controls();statusText('در حال نهایی‌سازی…')
 try{
  if(r.nativeId)host('micStop',r.nativeId)
  else r.node.port.postMessage('flush')
  await Promise.race([r.flushed,new Promise(resolve=>setTimeout(resolve,1500))])
  if(run!==r)return
  r.stream?.getTracks().forEach(t=>t.stop())
  update(r,await r.asr.call('finish'))
  if(!r.intent)reviewEnglish()
  clearTimeout(r.timer)
  if(r.mt){
   try{await renderTranslation(r)}
   catch(e){if(!r.global)throw e;translationFailure(r,e)}
  }
  if(run!==r)return
  if(!r.intent&&!r.global&&r.text&&!r.prefix)lastSpeech=r.input.value.trim()
  release(r)
  statusText(r.warning||(r.text?'ضبط پایان یافت':'گفتاری تشخیص داده نشد'))
  if(r.global)host('insert',r.text)
 }catch(e){fail(r,e)}
}
$('record').onclick=()=>run?stop():start()
let draft
window.completeInsert=ok=>{
 if(!draft)return
 if($('fa').value.trim()){
  $('lastTyping').hidden=false
  $('lastSource').dir=$('fa').dir
  $('lastSource').textContent=$('fa').value
  $('lastTarget').dir=$('en').dir
  $('lastTarget').textContent=$('en').value
  showGrammar($('lastReview'),language==='en'?$('fa').value:'')
 }
 $('fa').value=ok?draft[0]:[draft[0],$('fa').value].filter(Boolean).join('\n')
 $('en').value=draft[1]
 draft=null
 reviewEnglish()
 controls()
}
window.quick=async()=>{
 try{
  if(run||busy){host('error','ابتدا عملیات جاری را تمام کنید');return}
  const available=await Promise.all(speechFiles[language].map(async i=>(await db(files[i].key))?.size===files[i].size))
  if(!available.every(Boolean)){host('error','ابتدا مدل گفتار را دریافت کنید');return}
  start(true)
 }catch(e){host('error',e.message)}
}
window.tile=()=>run?stop():start()
window.halt=stop
mode(true).then(()=>host('ready')).catch(e=>statusText(e.message))
