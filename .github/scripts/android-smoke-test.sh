#!/usr/bin/env bash
set -Eeuo pipefail

APK="build-output/flutter-apk/app-release.apk"
PACKAGE="com.noirix.wallpapers"
LOG_FILE="flutter-emulator-logcat.txt"

if [[ ! -f "$APK" ]]; then
  echo "Release APK not found: $APK"
  exit 1
fi

echo "Waiting for Android Package Manager to become available..."
package_manager_ready=false
for attempt in $(seq 1 60); do
  package_list="$(adb shell pm list packages 2>&1 || true)"
  if grep -q '^package:' <<< "$package_list"; then
    package_manager_ready=true
    echo "Android Package Manager is responding."
    break
  fi
  echo "Package Manager not ready yet (attempt $attempt/60)."
  sleep 5
done

if [[ "$package_manager_ready" != true ]]; then
  echo "Android Package Manager did not become available within 5 minutes."
  adb shell getprop sys.boot_completed || true
  adb shell service check package || true
  exit 1
fi

echo "Installing NOIRIX APK using non-streaming mode for emulator stability..."
if ! adb install --no-streaming -r "$APK"; then
  echo "First install attempt failed; reconnecting to the emulator and retrying once..."
  adb reconnect || true
  adb wait-for-device
  sleep 5
  adb shell service check package || true
  if ! adb install --no-streaming -r "$APK"; then
    echo "NOIRIX APK installation failed after one retry."
    adb logcat -d -t 2000 > "$LOG_FILE" || true
    adb shell dumpsys package 2>&1 | tail -80 || true
    exit 1
  fi
fi

adb shell am force-stop "$PACKAGE"
adb shell am start -n "$PACKAGE/.MainActivity"
sleep 10

app_pid="$(adb shell pidof -s "$PACKAGE" | tr -d '\r' || true)"
adb logcat -d -t 4000 > "$LOG_FILE"

if [[ -z "$app_pid" ]]; then
  echo "NOIRIX process did not remain running after launch."
  if grep -Eq 'FATAL EXCEPTION|AndroidRuntime|com\.noirix\.wallpapers' "$LOG_FILE"; then
    grep -E 'FATAL EXCEPTION|AndroidRuntime|com\.noirix\.wallpapers' "$LOG_FILE" | tail -80 || true
  fi
  exit 1
fi

echo "NOIRIX process detected: $app_pid"
echo "NOIRIX Flutter launch check passed."
