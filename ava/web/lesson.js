// Only the X4 host supplies a lesson. The standalone UI stays unchanged.
window.openLesson = async ({lang,seed='',prompt='',locked=false,spoken=false})=>{
 const button=$('usePair')
 if(!button.hidden)return
 window.voiceOnly=spoken
 if(spoken){
  $('fa').setAttribute('aria-description','فقط پاسخ ضبط‌شده پذیرفته می‌شود')
 }
 language=lang==='en'?'en':'fa'
 $('fa').value=seed
 $('en').value=''
 labels()
 if(spoken)$('intentPanel').hidden=true
 $('task').textContent=[prompt,spoken?'فقط پاسخ ضبط‌شده پذیرفته می‌شود. ضبط دوباره پاسخ قبلی را جایگزین می‌کند.':''].filter(Boolean).join('\n')
 $('task').hidden=!$('task').textContent
 button.hidden=false
 $('language').parentElement.hidden=locked
 $('keys').hidden=true
 button.onclick=()=>{
  if(run||busy)return statusText('ابتدا ضبط یا پردازش را تمام کنید')
  const source=$('fa').value.trim(), target=$('en').value.trim()
  if(!source)return statusText('ابتدا صحبت کنید یا متنی بنویسید')
  if(spoken&&source!==lastSpeech)return statusText('برای این تمرین پاسخ را ضبط کنید')
  if(!dual||!target)return statusText('ترجمه را آماده کنید و دوباره بزنید')
  host('pair',JSON.stringify({lang:language,source,target}))
 }
 await mode(true)
 if(seed&&available(translationFiles[language]))await manualTranslation(false)
}
