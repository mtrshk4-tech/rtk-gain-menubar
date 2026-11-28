#!/bin/zsh
# Builds RTKGainMenubar.app and ad-hoc signs it.
# Env: UNIVERSAL=1 build arm64+x86_64, INSTALL=0 skip installing to ~/Applications, VERSION=x.y.z
set -e
cd "$(dirname "$0")"
APP=build/RTKGainMenubar.app
rm -rf build && mkdir -p $APP/Contents/MacOS
VERSION=${VERSION:-$(git describe --tags --abbrev=0 2>/dev/null | sed "s/^v//")}
VERSION=${VERSION:-0.0.0}
if [[ -n "$UNIVERSAL" ]]; then
  for arch in arm64 x86_64; do
    swiftc -O -target $arch-apple-macos13.0 Sources/*.swift -o build/RTKGainMenubar-$arch
  done
  lipo -create build/RTKGainMenubar-arm64 build/RTKGainMenubar-x86_64 -output $APP/Contents/MacOS/RTKGainMenubar
  rm build/RTKGainMenubar-arm64 build/RTKGainMenubar-x86_64
else
  swiftc -O Sources/*.swift -o $APP/Contents/MacOS/RTKGainMenubar
fi
mkdir -p $APP/Contents/Resources && cp assets/AppIcon.icns $APP/Contents/Resources/
cat > $APP/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>tech.mtrshk4.rtkgain</string>
<key>CFBundleName</key><string>RTK Gain Menubar</string>
<key>CFBundleDisplayName</key><string>RTK Gain Menubar</string>
<key>CFBundleExecutable</key><string>RTKGainMenubar</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - $APP
if [[ "${INSTALL:-1}" != 0 ]]; then
  mkdir -p ~/Applications
  pkill -x RTKGainMenubar 2>/dev/null || true
  rm -rf ~/Applications/RTKGainMenubar.app && cp -R $APP ~/Applications/
  echo "Installed ~/Applications/RTKGainMenubar.app"
fi
