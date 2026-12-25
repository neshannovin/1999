from pathlib import Path
import shutil
root = Path('android/app/src/main')
src = Path('ava/android/src/main')
activity, = (root/'kotlin').rglob('MainActivity.kt')
assert 'package com.shavix.shavix' in activity.read_text()
shutil.copy('ci/MainActivity.kt',activity)
shutil.copytree(src/'java',root/'java',dirs_exist_ok=True)
shutil.copytree(src/'res',root/'res',dirs_exist_ok=True)
shutil.copytree('ava/web',root/'assets'/'ava',dirs_exist_ok=True)
with open('android/app/proguard-rules.pro','a') as rules:
    rules.write('\n-keepclassmembers class dev.ava.voice.** { @android.webkit.JavascriptInterface <methods>; }\n')
