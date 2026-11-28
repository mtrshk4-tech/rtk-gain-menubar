#!/bin/zsh
# Packages build/RTKGainMenubar.app into RTKGainMenubar.dmg (drag-to-Applications layout).
set -e
cd "$(dirname "$0")"
STAGE=build/dmg
rm -rf $STAGE RTKGainMenubar.dmg && mkdir -p $STAGE
cp -R build/RTKGainMenubar.app $STAGE/
ln -s /Applications $STAGE/Applications
hdiutil create -volname "RTK Gain Menubar" -srcfolder $STAGE -ov -format UDZO RTKGainMenubar.dmg >/dev/null
echo "Created RTKGainMenubar.dmg"
