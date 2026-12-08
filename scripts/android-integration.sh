#!/bin/bash
# Runs the integration tests on the running emulator. The test installs the app itself, so access to
# photos is granted as soon as it appears, instead of a dialog nobody can answer.
set -u

(
	while true; do
		for permission in READ_MEDIA_IMAGES READ_MEDIA_VIDEO ACCESS_MEDIA_LOCATION POST_NOTIFICATIONS; do
			adb shell pm grant app.mediarr.mediarr "android.permission.$permission" >/dev/null 2>&1
		done
		sleep 2
	done
) &
grants=$!
trap 'kill "$grants" 2>/dev/null' EXIT

adb logcat -c
adb logcat '*:W' >/tmp/emulator.log &
flutter test integration_test -d emulator-5554 --suppress-analytics --reporter expanded --timeout 8m
status=$?
echo '--- last warnings from the emulator ---'
grep -iE 'mediarr|backup|AndroidRuntime|WM-' /tmp/emulator.log | tail -60

# The tests run a debug build; people install the release one. It must at least start.
echo '--- the release build starts ---'
adb uninstall app.mediarr.mediarr >/dev/null 2>&1
# The debug build's Gradle daemon still holds memory beside the emulator; a stuck build fails
# within a quarter of an hour and shows where it stopped, instead of using up the whole job.
(cd android && ./gradlew --stop >/dev/null 2>&1)
timeout 15m flutter build apk --release --suppress-analytics >/tmp/release-build.log 2>&1 || {
	echo "the release build failed or took over 15 minutes (status $?)"
	free -m
	tail -40 /tmp/release-build.log
	exit 1
}
# The release build's Gradle daemon goes too: with it, the runner can run out of memory when the
# app starts, and the system then stops the emulator itself.
(cd android && ./gradlew --stop >/dev/null 2>&1)
# The Kotlin compiler's daemon outlives Gradle's and holds gigabytes of its own.
pkill -f KotlinCompileDaemon 2>/dev/null
pkill -f GradleDaemon 2>/dev/null
sleep 3
free -m
ps -eo rss,comm --sort=-rss | head -6
# Built unsigned, as the server signs it; a key made here for the run is enough to install it.
keytool -genkeypair -keystore /tmp/ci.jks -storepass android -keypass android -alias ci -dname CN=ci \
	-keyalg RSA -keysize 2048 -validity 1 >/dev/null 2>&1 || exit 1
signer="$(ls -d "$ANDROID_HOME"/build-tools/*/ | sort -V | tail -1)apksigner"
"$signer" sign --ks /tmp/ci.jks --ks-pass pass:android --key-pass pass:android \
	--ks-key-alias ci --out /tmp/release-signed.apk build/app/outputs/flutter-apk/app-release.apk || exit 1
adb install -r /tmp/release-signed.apk || exit 1
adb logcat -c
# Everything from here on is kept, so a crash that takes the emulator down still shows why.
adb logcat >/tmp/release-live.log 2>&1 &
timeout 30 adb shell monkey -p app.mediarr.mediarr -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 15
if timeout 30 adb shell pidof app.mediarr.mediarr >/dev/null; then
	echo 'the release build is running'
else
	echo 'THE RELEASE BUILD STOPPED ON START:'
	timeout 60 adb logcat -d >/tmp/release-start.log 2>&1 || cp /tmp/release-live.log /tmp/release-start.log
	echo "--- the emulator: $(timeout 10 adb get-state 2>&1) ---"
	free -m
	{ dmesg 2>/dev/null || sudo -n dmesg 2>/dev/null; } | grep -iE 'out of memory|killed process' | tail -5
	echo '--- errors ---'
	grep -E ' [EF] ' /tmp/release-start.log | grep -vE 'audit|BtGatt|Dck |ActivityManager: sync' | tail -120
	echo '--- the app and the crash ---'
	grep -iE 'mediarr|flutter|DEBUG|FATAL|crash_dump|tombstone|SIGABRT|SIGSEGV' /tmp/release-start.log | tail -150
	status=1
fi
exit "$status"
