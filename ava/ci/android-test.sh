set -eu
adb install android/build/outputs/apk/debug/*.apk
adb shell pm grant dev.ava.voice android.permission.RECORD_AUDIO
adb logcat -c
adb shell am start -n dev.ava.voice/.Main
for n in $(seq 1 120); do
    result=$(adb logcat -d -s AvaTest:I | grep 'AvaTest' | tail -1 || true)
    case "$result" in
        *PASS*) echo "$result"; exit 0 ;;
        *FAIL*) echo "$result"; exit 1 ;;
    esac
    sleep 3
done
adb logcat -d -s chromium AndroidRuntime AvaTest | tail -80
exit 1
