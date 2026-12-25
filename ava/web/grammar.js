// Each pass records the wording it actually changed. Only match known forms.
const checkEnglish=(()=>{
 const forms=new Map()
 const verbs=new Map()
 function add(base,past,part=past,third=base+'s'){
  const v={base,past,part,third}
  verbs.set(base,v)
  for(const f of Object.values(v))forms.set(f,v)
 }
 for(const row of [
  'go went gone goes','do did done does','have had had has','see saw seen','eat ate eaten',
  'drink drank drunk','write wrote written','take took taken','give gave given','come came come',
  'run ran run','make made','buy bought','bring brought','think thought','teach taught teaches',
  'catch caught caught catches','find found','say said','tell told','speak spoke spoken','know knew known',
  'understand understood','begin began begun','break broke broken','choose chose chosen',
  'drive drove driven','fall fell fallen','feel felt','fly flew flown flies','forget forgot forgotten',
  'get got gotten','grow grew grown','hear heard','keep kept','leave left','lose lost','meet met',
  'pay paid','ride rode ridden','sell sold','send sent','sing sang sung','sit sat','sleep slept',
  'stand stood','swim swam swum','wear wore worn','win won','build built','spend spent',
  'become became become','wake woke woken','read read','put put','cut cut','let let','cost cost',
  'hold held','learn learned','study studied studied studies','try tried tried tries',
  'carry carried carried carries','watch watched watched watches','finish finished finished finishes',
  'wash washed washed washes','fix fixed fixed fixes','miss missed missed misses','pass passed passed passes',
  'stop stopped','plan planned','travel traveled','prefer preferred'
 ])add(...row.split(' '))
 for(const b of 'work play walk talk listen want need look cook help call ask answer wait visit enjoy start open stay rain snow happen clean seem remember explain return understand repeat turn show join check discuss arrive live like love hate use hope change move close dance decide believe agree watch practice prepare create improve learn study'.split(' ')){
  if(!verbs.has(b))add(b,b+(b.endsWith('e')?'d':'ed'))
 }
 add('show','showed','shown')
 const agreement='در زمان حال ساده، فعل با فاعل سوم‌شخص مفرد هماهنگ می‌شود و معمولاً s یا es می‌گیرد.'
 const plural='در حال ساده با I، you، we و they از شکل پایهٔ فعل استفاده می‌کنیم.'
 const auxiliary='زمان و شخص را فعل کمکی do، does یا did نشان می‌دهد. فعل اصلی بعد از آن به شکل پایه می‌آید.'
 const pastTime='قید زمان به گذشتهٔ پایان‌یافته اشاره دارد. برای این اتفاق از گذشتهٔ ساده استفاده کنید.'
 const perfect='برای ساخت زمان کامل، پس از have، has یا had شکل سوم فعل می‌آید.'
 const modals='بعد از فعل کمکی وجهی مانند can یا should، فعل اصلی به شکل پایه و بدون to می‌آید.'
 function clause(text,changes){
  function rule(regex,reason,fix){
   text=text.replace(regex,(old,...args)=>{
    let next=typeof fix==='function'?fix(...args):fix
    if(!next||next===old)return old
    if(/^[A-Z]/.test(old))next=next[0].toUpperCase()+next.slice(1)
    if(next===old)return old
    changes.push({before:old,after:next,reason})
    return next
   })
  }
  const lower=w=>w.toLowerCase().replace(/’/g,"'")
  const base=w=>forms.get(lower(w))?.base
  const third=s=>/^(he|she|it)$/i.test(s)
  const be=s=>third(s)?'is':/^i$/i.test(s)?'am':'are'
  const timed=/\b(yesterday|last (?:night|week|month|year|summer|sunday|weekend)|(?:days?|years?|hours?|weeks?|months?) ago)\b/i.test(text)&&!/\b(?:since|about|remember|know|think|if|because|that|when|and|but|today|now)\b/i.test(text)
  const subjunctive=/\b(?:if|wish|suppose|imagine|as though|would rather|high time|suggest|insist|demand|recommend|essential|important)\b/i.test(text)
  rule(/\b(i|we|you|they|he|she|it) +(have|has|had) +(\d{1,3} +years? +old)\b/gi,
   'برای گفتن سن در انگلیسی از فعل be استفاده می‌کنیم.',
   (s,v,age)=>s+' '+(/^had$/i.test(v)?(/^(we|you|they)$/i.test(s)?'were':'was'):be(s))+' '+age)
  rule(/\b(i|we|you|they|he|she|it) +((?:very |really |so )?(?:happy|sad|hungry|thirsty|tired|angry|afraid|busy|ready|late|sick|excited|beautiful|interested))\b/gi,
   'برای نسبت دادن این صفت به فاعل، به فعل ربطی be نیاز داریم.',
   (s,adj,offset,full)=>offset===0&&!timed?s+' '+be(s)+' '+adj:null)
  rule(/\b(very) +(like|likes|love|loves|want|wants|enjoy|enjoys)\b/gi,
   'برای تأکید روی فعل از really استفاده کنید. very معمولاً صفت یا قید را توصیف می‌کند.',
   (a,v)=>'really '+v)
  rule(/\b(goed|buyed|eated|teached|taked|writed|speaked|maked|comed|thinked|runned|drawed|swimmed|bringed|drinked|sended|cutted|putted)\b/gi,
   'این فعل بی‌قاعده است. گذشتهٔ سادهٔ آن را با افزودن ed نمی‌سازیم.',
   v=>({goed:'went',buyed:'bought',eated:'ate',teached:'taught',taked:'took',writed:'wrote',speaked:'spoke',maked:'made',comed:'came',thinked:'thought',runned:'ran',drawed:'drew',swimmed:'swam',bringed:'brought',drinked:'drank',sended:'sent',cutted:'cut',putted:'put'})[lower(v)])
  rule(/\b(i|you|we|they|he|she|it) +(am|is|are|was|were|isn['’]t|aren['’]t|wasn['’]t|weren['’]t)\b/gi,
   'شکل فعل be باید با فاعل و زمان جمله هماهنگ باشد. در حال از am، is یا are و در گذشته از was یا were استفاده می‌کنیم.',
   (s,v)=>{
    const neg=/n['’]t$/i.test(v)
    const past=/^w/i.test(v)
    if(subjunctive&&past)return
    const correct=past?(/^(you|we|they)$/i.test(s)?'were':'was'):be(s)
    return s+' '+correct+(neg?(correct==='am'?' not':"n't"):'')
   })
  rule(/\b(there) +(is|was) +((?:many|several|two|three|four|five|six|seven|eight|nine|ten|\d{2,}) +(?:[a-z]+s|people|children|men|women)|people|children|men|women)\b/gi,
   'وقتی از وجود چند چیز یا چند نفر صحبت می‌کنید، بعد از there از are یا were استفاده می‌شود.',
   (a,b,c)=>a+(/^is$/i.test(b)?' are ':' were ')+c)
  rule(/\b(there) +(are|were) +(a|an) +(?!lot\b|number\b|few\b|couple\b|dozen\b)([a-z]+)\b/gi,
   'برای اشاره به وجود یک چیز یا یک نفر، بعد از there از is یا was استفاده می‌شود.',
   (a,b,c,d)=>a+(/^are$/i.test(b)?' is ':' was ')+c+' '+d)
  rule(/\b(i|you|we|they|he|she|it) +(do|does)(n['’]t)?\b/gi,
   'برای he، she و it از does و برای بقیهٔ این ضمیرها از do استفاده می‌شود.',
   (s,v,neg,offset,full)=>{
    if(subjunctive||/\b(?:did|will|can|should|could|would|must|may|might) +$/i.test(full.slice(0,offset)))return
    return s+' '+(third(s)?'does':'do')+(neg?"n't":'')
   })
  rule(/\b(do|does)(n['’]t)? +(he|she|it|you|we|they|I)\b(?= +[a-z])/gi,
   'در پرسش حال ساده، فعل کمکی قبل از فاعل می‌آید و باید با آن هماهنگ باشد.',
   (v,neg,s)=> (third(s)?'does':'do')+(neg?"n't":'')+' '+s)
  rule(/\b((?:do|does|did)(?:n['’]t)? +(?:(?:I|you|he|she|it|we|they) +)?(?:(?:not|really|ever|always) +)?)([a-z]+)\b/gi,
   auxiliary,(prefix,v)=>base(v)&&prefix+base(v))
  rule(/\b((?:can|could|should|would|will|must|might|may|shall|cannot|can['’]t|won['’]t|couldn['’]t|shouldn['’]t|wouldn['’]t|mustn['’]t) +(?:(?:I|you|he|she|it|we|they) +)?(?:not +)?)(?:to +)?([a-z]+)\b/gi,
   modals,(prefix,v)=>base(v)&&prefix+base(v))
  rule(/\b((?:am|is|are|was|were) +(?:not +)?)(agree|understand|know|want|need|love|believe)\b/gi,
   'این فعل در این جمله خودش فعل اصلی است. برای حال ساده به be نیاز ندارد.',
   (prefix,v,offset,full)=>{
    const s=full.slice(0,offset).match(/\b(i|he|she|it|you|we|they) +$/i)?.[1]
    if(!s||/not/i.test(prefix))return
    const form=verbs.get(lower(v))
    return /^w/i.test(prefix)?form.past:third(s)?form.third:form.base
   })
  rule(/\b((?:i|he|she|it|we|they|you) +(?:am|is|are|was|were) +(?:not +)?)(go|eat|speak|study|play|watch|drink|learn|talk|walk|wait|listen|try|do|read|sleep|write|come|swim|run|drive|make|take)\b/gi,
   'برای ساخت زمان استمراری بعد از be، فعل اصلی باید به ing ختم شود.',
   (a,v,offset,full)=>{
    if(/^read$/i.test(v)||/^[-’']/.test(full.slice(offset+a.length+v.length)))return
    const b=lower(v)
    return a+(/^(swim|run)$/.test(b)?b+b.slice(-1):b.replace(/e$/,''))+'ing'
   })
  rule(/\b(i|we|you|they|he|she|it) +(going|doing|working|studying|watching|playing|talking|learning|waiting|trying|coming|looking|living|speaking|reading|eating|walking|driving|sleeping|running|writing|listening|traveling|travelling)\b/gi,
   'برای ساخت حال استمراری، بین فاعل و فعل دارای ing یک شکل مناسب از be لازم است.',
   (s,v,offset,full)=>/\b(?:am|is|are|was|were) +$/i.test(full.slice(0,offset))?null:s+' '+be(s)+' '+v)
  rule(/\b(i|we|you|they|he|she|it) +((?:(?:always|often|sometimes|usually|never|really|also|just|already|still|only) +)*)([a-z]+)\b/gi,
   timed?pastTime:agreement,(s,adv,v,offset,full)=>{
    const form=forms.get(lower(v))
    if(!form||subjunctive||/\b(?:did|do|does|can|could|will|would|should|must|may|might|shall|let|don't|didn't|doesn't|can't|won't) +$/i.test(full.slice(0,offset)))return
    if(![form.base,form.third].includes(lower(v)))return
    if(timed&&form.base!==form.past&&!['do','have'].includes(form.base))
     return s+' '+adv+form.past
    if(!third(s)||form.base===form.past)return
    return s+' '+adv+form.third
   })
  rule(/\b(i|we|you|they) +((?:(?:always|often|sometimes|usually|never|really|also|just|already|still|only) +)*)([a-z]+)\b/gi,
   plural,(s,adv,v)=>{
    const f=forms.get(lower(v))
    if(f&&lower(v)===f.third)return s+' '+adv+f.base
   })
  rule(/\b((?:have|has|had|haven['’]t|hasn['’]t|hadn['’]t|I['’]ve|we['’]ve|they['’]ve|you['’]ve) +(?:(?:never|just|already|ever|not|recently) +)*)([a-z]+)\b/gi,
   perfect,(prefix,v)=>{
    const f=forms.get(lower(v))
    if(lower(v)==='went')return prefix+'gone'
    if(!f||f.part===lower(v)||['got','left','work','help','time','run','plans','drinks','meet','show','hope','a','read','live','change','cost','travel','talk','goes'].includes(lower(v)))return
    if(lower(v)===f.past||/^(eat|see|go|do|write|take|buy|give|speak|know|finish|study|forget|drive|drink|visit|swim|saw|choose|make|send|find|lose|bring|learn|arrive)$/i.test(v))return prefix+f.part
   })
  rule(/\b((?:want|wants|wanted|need|needs|needed|decide|decides|decided|hope|hopes|hoped|plan|plans|planned) +)(go|do|buy|see|speak|visit|learn|eat|be|become|study|play|leave|watch|meet|get|travel|improve|take|come|make|sleep|know|tell|ask|start)\b/gi,
   'وقتی این فعل با یک مصدر ادامه پیدا می‌کند، پیش از فعل دوم به to نیاز داریم.',(a,b)=>a+'to '+b)
  rule(/\b(enjoy|enjoys|enjoyed|avoid|avoids|avoided|finished|finish|mind) +to +([a-z]+)\b/gi,
   'بعد از این فعل برای بیان فعالیت از شکل ing استفاده می‌کنیم.',(a,b)=>{
    const v=lower(b)
    if(!verbs.has(v))return
    const stem=/^(run|swim|stop|plan|sit|get|begin|win|put|cut)$/.test(v)?v+v.slice(-1):v.replace(/([^e])e$/,'$1')
    return a+' '+stem+'ing'
   })
  rule(/\b(more +(better|easier|faster|cheaper|bigger|smaller|higher|worse|stronger|happier|older)|most +(best|worst|fastest|easiest|biggest))\b/gi,
   'این صفت از قبل حالت مقایسه‌ای یا عالی دارد و به more یا most اضافه نیاز ندارد.',(_,a,b)=>a||b)
  rule(/\b(much|many) +(people|friends|books|students|cars|questions|children|money|water|time|information|advice|homework|traffic)\b/gi,
   'برای اسم‌های جمع قابل‌شمارش many و برای مقدار اسم غیرقابل‌شمارش much به کار می‌رود.',
   (q,n)=>
   (/^(money|water|time|information|advice|homework|traffic)$/i.test(n)?'much ':'many ')+n)
  rule(/\b(informations|advices|homeworks|furnitures|equipments|luggages|childrens|mens|womens|childs)\b/gi,
   'این اسم در کاربرد معمول یا غیرقابل‌شمارش است یا شکل جمع بی‌قاعده دارد و با s جمع بسته نمی‌شود.',
   n=>lower(n)==='childs'?'children':n.slice(0,-1))
  rule(/\b(an?) +(hour|honest|honor|honour|heir|university|uniform|unicorn|user|useful|European|one|[a-z]+)\b/gi,
   'انتخاب a یا an به صدای آغاز واژهٔ بعد بستگی دارد. پیش از صدای مصوت an و پیش از صدای صامت a می‌آید.',
   (a,n,offset,full)=>{
    if(n===n.toUpperCase()||n.length<2||/^(herb|historic|hotel|usual|unique|union|unit|use|once|united|ufo|euro|either|eight|ewe|uk)/i.test(n)||/['’]/.test(full[offset+a.length+n.length+1]||''))return
    const vowel=/^(hour|honest|honor|honour|heir)/i.test(n)||(/^[aeiou]/i.test(n)&&!/^(uni(ver|form|corn)|user|useful|European|one)/i.test(n))
    return (vowel?'an ':'a ')+n
   })
  rule(/\b(interested) +(on|at|for|about)\b/gi,'برای بیان علاقه به موضوعی، بعد از interested حرف اضافهٔ in می‌آید.',a=>a+' in')
  rule(/\b(depend|depends|depended) +of\b/gi,'برای بیان وابستگی، حرف اضافهٔ فعل depend معمولاً on است.',a=>a+' on')
  rule(/\b(discuss|discusses|discussed) +about\b/gi,'بعد از discuss موضوع را مستقیم می‌آوریم و به about نیازی نیست.',a=>a)
  rule(/\b(listen|listens|listened|listening) +(music|me|him|her|them|us)\b/gi,'برای اشاره به چیزی که گوش می‌دهیم، پس از listen از to استفاده می‌کنیم.',(a,b)=>a+' to '+b)
  rule(/\b(go|goes|went|going|come|came|coming) +to +home\b/gi,'وقتی home به معنی «به خانه» است، قبل از آن to نمی‌آید.',
   (a,offset,full)=>/^ +(?:depot|base|plate|school|games?|office|town|page|work)\b/i.test(full.slice(offset+a.length+8))?null:a+' home')
  return text
 }
 return input=>{
  const changes=[]
  const corrected=input.replace(/[^.!?;\n]+/g,s=>clause(s,changes))
  return {corrected,changes}
 }
})()
if(typeof module!=='undefined')module.exports=checkEnglish
