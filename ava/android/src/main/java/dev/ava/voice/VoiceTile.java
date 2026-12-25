package dev.ava.voice;
import android.app.PendingIntent;
import android.content.Intent;
import android.os.Build;
import android.service.quicksettings.TileService;

public class VoiceTile extends TileService {
    @Override public void onClick(){
        super.onClick();
        unlockAndRun(()->{
            Intent i=new Intent(this,Main.class).setAction("dev.ava.RECORD")
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_CLEAR_TOP);
            if(Build.VERSION.SDK_INT>=34)
                startActivityAndCollapse(PendingIntent.getActivity(this,1,i,PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT));
            else startActivityAndCollapse(i);
        });
    }
}
