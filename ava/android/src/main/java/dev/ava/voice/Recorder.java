package dev.ava.voice;

import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.os.Process;
import android.util.Base64;

final class Recorder {
    interface Sink { void send(int id,String event,String value); }
    private final Sink sink;
    private volatile int current;
    private final Object lock=new Object();
    Recorder(Sink sink){this.sink=sink;}

    void start(int id){
        current=id;
        new Thread(()->{
            synchronized(lock){capture(id);}
        },"AvaMicrophone").start();
    }
    void stop(int id){if(id==current)current=0;}
    void stopAll(){current=0;}

    private void capture(int id){
        Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO);
        for(int source:new int[]{MediaRecorder.AudioSource.VOICE_RECOGNITION,MediaRecorder.AudioSource.MIC}){
            for(int rate:new int[]{16000,48000,44100}){
                if(current!=id){sink.send(id,"end","");return;}
                AudioRecord mic=null;
                boolean started=false;
                try{
                    int channel=AudioFormat.CHANNEL_IN_MONO, format=AudioFormat.ENCODING_PCM_16BIT;
                    int min=AudioRecord.getMinBufferSize(rate,channel,format);
                    if(min<=0)continue;
                    mic=new AudioRecord(source,rate,channel,format,Math.max(min*2,rate/2));
                    if(mic.getState()!=AudioRecord.STATE_INITIALIZED)continue;
                    mic.startRecording();
                    if(mic.getRecordingState()!=AudioRecord.RECORDSTATE_RECORDING)continue;
                    short[] input=new short[rate/10];
                    byte[] pcm=new byte[3204];
                    int phase=0, sum=0, count=0;
                    while(current==id){
                        int n=mic.read(input,0,input.length,AudioRecord.READ_BLOCKING);
                        if(n<=0)throw new IllegalStateException("read "+n);
                        if(!started){sink.send(id,"start","");started=true;}
                        int pos=0;
                        for(int i=0;i<n;i++){
                            sum+=input[i];count++;phase+=16000;
                            if(phase>=rate){
                                int sample=sum/count;
                                pcm[pos++]=(byte)sample;
                                pcm[pos++]=(byte)(sample>>8);
                                phase-=rate;sum=0;count=0;
                            }
                        }
                        if(pos>0)sink.send(id,"pcm",Base64.encodeToString(pcm,0,pos,Base64.NO_WRAP));
                    }
                    sink.send(id,"end","");
                    return;
                }catch(SecurityException denied){
                    sink.send(id,"error","اجازهٔ میکروفون را در تنظیمات برنامه فعال کنید");
                    return;
                }catch(RuntimeException problem){
                    if(started){
                        sink.send(id,"error","ارتباط با میکروفون قطع شد");
                        return;
                    }
                }finally{
                    if(mic!=null){
                        try{mic.stop();}catch(IllegalStateException ignored){}
                        mic.release();
                    }
                }
            }
        }
        sink.send(id,"error","میکروفون در دسترس نیست. دسترسی میکروفون و برنامه‌های در حال ضبط را بررسی کنید");
    }
}
