#!/bin/bash
# Finds, adds and taps the widget in an iPhone simulator, as a person would.
# Usage: run.sh DEVICE_ID FOLDER. Needs `flutter build ios --simulator --debug` first.
# Prints the pictures as text too, because not every tool can download artifacts.
set -uo pipefail
device=$1 folder=$2
root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$folder" && folder=$(cd "$folder" && pwd)
app=$folder/Runner.app
rm -rf "$app" && cp -R "$root/build/ios/iphonesimulator/Runner.app" "$app"

# Flutter can't build the App Store form for a simulator, but the widget can be:
# optimized and stripped, because that is where widgets get lost.
# ONLY names one test, and PICTURE_SIZE is the height of the printed pictures. With AS_BUILT the one inside the app is kept.
if [ -z "${AS_BUILT:-}" ]; then
  xcodebuild -quiet -project "$root/ios/Runner.xcodeproj" -target VerseWidgetExtension -configuration Release \
    -sdk iphonesimulator -arch arm64 SYMROOT="$folder/build" DEPLOYMENT_POSTPROCESSING=YES || exit 1
  rm -rf "$app/PlugIns/VerseWidgetExtension.appex"
  cp -R "$folder/build/Release-iphonesimulator/VerseWidgetExtension.appex" "$app/PlugIns/"
  codesign --force --sign - --preserve-metadata=entitlements "$app"
  python3 "$root/tool/check_widget/inspect_app.py" "$app" || exit 1
fi
# With BUILD_ONLY the app gets this widget, and another Mac can try it AS_BUILT.
if [ -n "${BUILD_ONLY:-}" ]; then
  rm -rf "$root/build/ios/iphonesimulator/Runner.app"
  cp -R "$app" "$root/build/ios/iphonesimulator/Runner.app"
  exit
fi

xcrun simctl bootstatus "$device" -b > /dev/null
xcrun simctl uninstall "$device" com.dailybible4u.app 2> /dev/null
xcrun simctl install "$device" "$app" || exit 1
xcrun simctl launch "$device" com.dailybible4u.app || exit 1
sleep 10

mkdir -p "$folder/pictures"
which=-skip-testing
[ -n "${ONLY:-}" ] && which=-only-testing
TEST_RUNNER_PICTURES=$folder/pictures perl -e 'alarm shift; exec @ARGV' 1800 \
  xcodebuild test -project "$root/tool/check_widget/WidgetCheck.xcodeproj" -scheme WidgetCheck \
  -destination "id=$device" -derivedDataPath "$folder/check" \
  "$which:WidgetCheck/WidgetGalleryTest/${ONLY:-test3StorePictures}" > "$folder/check.log" 2>&1
result=$?
grep -E "STEP|SEEN|error:|Test Case|\*\* TEST" "$folder/check.log" | head -500

for f in "$folder"/pictures/*.png; do
  sips -Z ${PICTURE_SIZE:-1300} -s format jpeg -s formatOptions 60 "$f" --out "$folder/p.jpg" > /dev/null
  base64 -i "$folder/p.jpg" | tr -d '\n' | fold -w 60000 | sed "s/^/DATA widget-$(basename "$f" .png) /"
  echo
done
if [ $result != 0 ] || [ -n "${WIDGET_LOG:-}" ]; then
  xcrun simctl spawn "$device" log show --last 25m --info --style compact \
    --predicate '(process == "chronod" AND category IN {"descriptor","extensions-verbose","session","timeline.store"} AND eventMessage CONTAINS "dailybible4u") OR (process == "chronod" AND messageType IN {16,17} AND eventMessage CONTAINS "dailybible4u") OR (process == "VerseWidgetExtension" AND messageType IN {16,17})' \
    | cut -c1-330 | head -100
  for f in $(ls -t ~/Library/Logs/DiagnosticReports/VerseWidget* 2> /dev/null | head -2); do head -c 6000 "$f"; done
fi
[ $result = 0 ] && echo "The widget was found, added and tapped." || echo "::error::The widget check failed."
exit $result
