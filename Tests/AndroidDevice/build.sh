#!/bin/bash
# Makes the release APK that device_test.py drives: build.sh <arm64|x86_64> <folder>
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
ARCH=$1 APP=$2/DeviceTest
swift build --package-path "$ROOT" --product tepui
TEPUI="$(swift build --package-path "$ROOT" --show-bin-path)/tepui"
[ -d "$APP" ] || "$TEPUI" init "Device Test" --dir "$APP" --bundle-id com.example.device-test --url-scheme tepuitest --tepui-path "$ROOT"
cp "$ROOT/Tests/AndroidDevice/ContentView.swift" "$(find "$APP/Sources" -name ContentView.swift)"
cp "$ROOT"/Tests/AndroidDevice/{Screens,ChartsScreen,CanvasLayersScreen,CanvasSymbolsScreen,LimitsScreen,FramesScreen,LinksScreen,LostFocusScreen,OwnLayoutScreen,FontsScreen,ShortcutsScreen,DrawnImagesScreen,ChartLabelsScreen,BoxesScreen,TableOutlineScreen,ListSectionsScreen,ListIndexScreen,ScrollStopsScreen,ContainerShapesScreen,RowDropsScreen,ProjectionScreen,WindowTabsScreen,TabEditingScreen,DraftsScreen,SymbolEffectsScreen,TextChangeScreen,ArrangementsScreen,NarrowScreen,PhoneBarsScreen,SeveralWindowsScreen,BackScreen,OpenSheetScreen,QuickTypingScreen,ReturnKeyScreen}.swift "$(dirname "$(find "$APP/Sources" -name ContentView.swift)")/"
# As docs/GettingStarted.md says, for TipKit, MapKit and Charts.
for NAME in TipKit MapKit Charts; do
    grep -q "Tep$NAME" "$APP/Package.swift" || sed -i.bak -e 's/^\( *\)\.product(name: "TepPhotosUI"\(.*\)$/&\
\1.product(name: "Tep'$NAME'"\2/' -e 's/^\( *\)"-module-alias", "PhotosUI=TepPhotosUI",$/&\
\1"-module-alias", "'$NAME'=Tep'$NAME'",/' "$APP/Package.swift"
    [ "$(grep -c "Tep$NAME" "$APP/Package.swift")" = 2 ]
done
BRIDGE=$(find "$APP/Sources" -name Bridge.swift)
sed -i.bak 's/createAppSession(DeviceTestApp())/createAppSession(DelegateApp())/' "$BRIDGE" && rm "$BRIDGE.bak"
grep -rq "createAppSession(DelegateApp())" "$APP/Sources"
cd "$APP"
export TEPUI_KEYSTORE_PASSWORD=test-only-password
[ -f test.jks ] || keytool -genkeypair -keystore test.jks -storepass "$TEPUI_KEYSTORE_PASSWORD" -alias upload \
    -keyalg RSA -validity 30 -dname CN=Test
rm -rf dist
"$TEPUI" package --target android --arch "$ARCH" --keystore test.jks
ls "$PWD"/dist/*.apk
