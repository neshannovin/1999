class Microphone extends AudioWorkletProcessor{
 constructor(){
  super()
  this.samples=[]
  this.phase=this.sum=this.n=0
  this.port.onmessage=()=>{this.send();this.port.postMessage(null);this.done=true}
 }
 send(){
  if(!this.samples.length)return
  const a=Float32Array.from(this.samples)
  this.port.postMessage(a,[a.buffer])
  this.samples=[]
 }
 process(inputs){
  if(this.done)return false
  const samples=inputs[0][0]
  if(samples)for(let i=0;i<samples.length;i++){
   this.sum+=samples[i]
   this.n++
   this.phase+=16000
   if(this.phase>=sampleRate){
    this.samples.push(this.sum/this.n)
    this.phase-=sampleRate
    this.sum=this.n=0
   }
  }
  if(this.samples.length>=2048)this.send()
  return true
 }
}
registerProcessor('microphone',Microphone)
