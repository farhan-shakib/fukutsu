#!/bin/zsh
# Builds the app and packs it into build/Fukutsu-<version>.dmg.
set -euo pipefail
cd "${0:A:h}"
./build.sh
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Support/App-Info.plist)
DMG=build/Fukutsu-$VERSION.dmg
STAGE=build/dmg
rm -rf $STAGE $DMG
mkdir -p $STAGE
cp -R build/Fukutsu.app $STAGE/
ln -s /Applications $STAGE/Applications
hdiutil create -quiet -volname Fukutsu -srcfolder $STAGE -fs HFS+ -format UDZO $DMG
rm -rf $STAGE
echo "Built $DMG"
