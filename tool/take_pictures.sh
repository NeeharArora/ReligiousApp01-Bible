#!/bin/bash
# Takes the App Store pictures in an iPhone simulator. Usage: take_pictures.sh DEVICE_ID FOLDER
set -euo pipefail
device=$1 folder=$2
mkdir -p "$folder"
xcrun simctl status_bar "$device" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
flutter test integration_test/pictures_test.dart -d "$device" --dart-define=SIMULATED_SHOP=true --dart-define='SHOWN_PRICE=$4.99' &
test_run=$!
while kill -0 "$test_run" 2>/dev/null; do
  name=$(curl -s --max-time 2 http://127.0.0.1:8127/ || true)
  if [[ $name =~ ^[0-9a-z-]+$ ]]; then
    sleep 1
    xcrun simctl io "$device" screenshot "$folder/$name.png"
    curl -s --max-time 5 http://127.0.0.1:8127/next > /dev/null
  fi
  sleep 1
done
wait "$test_run"
test "$(ls "$folder"/*.png | wc -l)" -eq 10
