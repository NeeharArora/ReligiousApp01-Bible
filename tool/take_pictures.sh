#!/bin/bash
# Takes the App Store pictures in an iPhone simulator. Usage: take_pictures.sh DEVICE_ID FOLDER
set -euo pipefail
device=$1 folder=$2
mkdir -p "$folder"
xcrun simctl status_bar "$device" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
flutter test integration_test/pictures_test.dart -d "$device" --dart-define=SIMULATED_SHOP=true 2>&1 |
  while IFS= read -r line; do
    echo "$line"
    if [[ $line =~ PICTURE:([0-9a-z-]+) ]]; then
      xcrun simctl io "$device" screenshot "$folder/${BASH_REMATCH[1]}.png" </dev/null
    fi
  done
test "$(ls "$folder"/*.png | wc -l)" -eq 6
