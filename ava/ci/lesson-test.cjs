const assert=require('node:assert/strict')
const fs=require('node:fs'),vm=require('node:vm')
const nodes={},out=[]
const document={
 getElementById:id=>nodes[id]??={value:'',hidden:true,parentElement:{},setAttribute(){},classList:{toggle(){}},replaceChildren(){},scrollIntoView(){},append(){}},
 createElement:()=>({append(){}}),querySelector:()=>({classList:{toggle(){}}})
}
const env={document,Android:{send:m=>out.push(m)},localStorage:{getItem(){},setItem(){}},clearTimeout,setTimeout,checkEnglish:()=>({changes:[]}),
 files:Array.from({length:9},()=>({size:1})),db:async()=>({size:1}),speechFiles:{fa:[0],en:[5]},translationFiles:{fa:[2],en:[6]},
 engine:()=>({close(){}}),translation:async()=>{},translate:async(_,s)=>s==='Hello'?'سلام':'Hello'}
env.window=env
vm.createContext(env)
for(const file of ['app','lesson'])vm.runInContext(fs.readFileSync('web/'+file+'.js','utf8'),env)
;(async()=>{
 await new Promise(r=>setImmediate(r))
 assert.equal(out[0],'ready|')
 await env.openLesson({lang:'en',seed:'Hello',locked:true,spoken:true})
 assert.equal(nodes.en.value,'سلام')
 nodes.usePair.onclick()
 assert.equal(out.length,1)
 vm.runInContext("lastSpeech='Hello'",env)
 nodes.usePair.onclick()
 assert.deepEqual(JSON.parse(out.pop().slice(5)),{lang:'en',source:'Hello',target:'سلام'})
 nodes.fa.oninput()
 nodes.usePair.onclick()
 assert.equal(out.length,1)
 nodes.usePair.hidden=true
 await env.openLesson({lang:'fa',seed:'سلام'})
 nodes.usePair.onclick()
 assert.deepEqual(JSON.parse(out.pop().slice(5)),{lang:'fa',source:'سلام',target:'Hello'})
 console.log('PASS lesson bridge, two directions, edited speech rejected')
})().catch(e=>{console.error(e);process.exitCode=1})
