(async()=>{
 const report=t=>{document.title=t;host('verify',t)}
 try{
  for(let i=0;i<3;i++){
   try{await download(files.map((_,i)=>i),new AbortController().signal,()=>{});break}
   catch(e){if(i===2)throw e;await new Promise(resolve=>setTimeout(resolve,3000))}
  }
  // All inference below uses the local cache.
  if(!dual||$('english').hidden)throw Error('Translation should be on by default')
  for(const lang of ['fa','en']){
   const a=engine('asr.js')
   await speech(a,lang)
   await a.call('push',[new Float32Array(16000)])
   await a.call('finish')
   a.close()
  }
  $('language').value='fa'
  await $('language').onchange()
  $('fa').value='تهران پایتخت ایران است.'
  $('fa').oninput()
  await $('manual').onclick()
  const text=$('en').value
  if(!/iran/i.test(text)||!/teh[er]*an/i.test(text))throw Error('Unexpected translation '+text)
  $('language').value='en'
  await $('language').onchange()
  $('fa').value='He go to school every day.'
  $('fa').oninput()
  await new Promise(resolve=>setTimeout(resolve,500))
  if($('review').querySelector('.fixedText')?.textContent!=='He goes to school every day.'||
     !$('review').querySelector('.grammarItem p')?.textContent.includes('سوم‌شخص')||
     $('fa').value!=='He go to school every day.')throw Error('English grammar review failed')
  $('fa').value='Tehran is the capital of Iran.'
  $('fa').oninput()
  await $('manual').onclick()
  const original=$('en').value
  if(!original.includes('ایران'))throw Error('English to Persian failed '+original)
  $('intent').value='می‌خواهم یک بلیت برای فردا بخرم.'
  $('intent').oninput()
  await $('suggest').onclick()
  if(!/tomorrow/i.test($('suggestion').value)||$('en').value!==original||
     $('fa').value!=='Tehran is the capital of Iran.')throw Error('Intent translation failed')
  if(window.Android){
   for(const [lang,translateMode,intent] of [['fa',false,false],['fa',true,false],['en',false,false],['en',true,false],['en',true,true]]){
    $('language').value=lang
    await $('language').onchange()
    $('fa').value=''
    $('intent').value=''
    await mode(translateMode)
    let captured=0
    const original=window.audioEvent
    window.audioEvent=(id,type,data)=>{
     if(type==='pcm')captured+=atob(data).length
     original(id,type,data)
    }
    await start(false,intent)
    await new Promise(resolve=>setTimeout(resolve,1200))
    if(!run||captured<3200)throw Error('AudioRecord '+$('status').textContent)
    await stop()
    window.audioEvent=original
    if(run||busy)throw Error('Recording did not stop')
   }
  }
  report('PASS '+text)
 }catch(e){report('FAIL '+e.message)}
})()
