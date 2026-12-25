#!/bin/zsh
# Builds build/Fukutsu.app with Apple's Command Line Tools; Xcode isn't needed.
# The widget is off for now. To include it: WIDGET=1 ./build.sh
set -euo pipefail
WIDGET=${WIDGET:-0}
cd "${0:A:h}"
APP=build/Fukutsu.app
EXT=$APP/Contents/PlugIns/ToDoWidget.appex
OBJ=build/obj
FLAGS=(-swift-version 5 -O -target "$(uname -m)-apple-macosx14.0" -parse-as-library)
mkdir -p $OBJ

# The app, the widget and the tests don't depend on each other.
swiftc $FLAGS Sources/Shared/*.swift Sources/App/*.swift -o $OBJ/Fukutsu & a=$!
w=
if (( WIDGET )); then
  swiftc $FLAGS -application-extension Sources/Shared/*.swift Sources/Widget/*.swift \
    -Xlinker -e -Xlinker _NSExtensionMain -o $OBJ/ToDoWidget & w=$!
fi
t=
if [[ -f Tests/main.swift ]]; then
  (swiftc -swift-version 5 Sources/Shared/*.swift Tests/main.swift -o $OBJ/tests && $OBJ/tests > $OBJ/tests.log) & t=$!
fi
if [[ ! -f $OBJ/AppIcon.icns || Support/icon.swift -nt $OBJ/AppIcon.icns ]]; then
  swift Support/icon.swift $OBJ/AppIcon.iconset
  iconutil -c icns $OBJ/AppIcon.iconset -o $OBJ/AppIcon.icns
fi
ok=1
wait $a || ok=0
[[ -z $w ]] || wait $w || ok=0
[[ -z $t ]] || wait $t || { cat $OBJ/tests.log 2>/dev/null || true; ok=0; }
(( ok )) || { echo "Build failed"; exit 1; }
[[ -z $t ]] || tail -1 $OBJ/tests.log

rm -rf $APP
mkdir -p $APP/Contents/{MacOS,Resources}
cp $OBJ/Fukutsu $APP/Contents/MacOS/
cp $OBJ/AppIcon.icns $APP/Contents/Resources/
cp Support/App-Info.plist $APP/Contents/Info.plist
cp LICENSE.md NOTICE.md $APP/Contents/Resources/
cp -R Support/Cat $APP/Contents/Resources/
if (( WIDGET )); then
  mkdir -p $EXT/Contents/MacOS
  cp $OBJ/ToDoWidget $EXT/Contents/MacOS/
  cp Support/Widget-Info.plist $EXT/Contents/Info.plist
  codesign --force --sign - --entitlements Support/Widget.entitlements $EXT
fi
codesign --force --sign - $APP
codesign --verify --deep --strict $APP
echo "Built $APP"
