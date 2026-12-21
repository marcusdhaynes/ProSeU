#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
# Stage the interface FIRST: project.yml references sur/ios/www as a folder
# reference and xcodegen fails if it is absent (deliberately not optional).
# Run #9 shipped a 9,709-byte IPA with no interface in it at all.
rm -rf sur/ios/www
bash sur/tools/stage-interface.sh . sur/ios/www
test -s sur/ios/www/index.html
test ! -e sur/ios/www/news/stories.json
test ! -e sur/ios/www/sw.js
find sur/ios/www -type f | sort
command -v xcodegen >/dev/null || brew install xcodegen
cd sur/ios && xcodegen generate
xcodebuild -project ProSeU.xcodeproj -scheme ProSeU -sdk iphoneos -destination 'generic/platform=iOS' -configuration Release -derivedDataPath Derived CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
APP=$(find Derived/Build/Products -maxdepth 2 -name '*.app' | head -1); echo "app=$APP"; test -n "$APP"
test -s "$APP/www/index.html" || { echo "www/ did not make it into $APP (XcodeGen folder reference)"; find "$APP" | sort; exit 1; }
rm -rf build/Payload build/ProSeU-ios-unsigned.ipa
mkdir -p build/Payload && cp -R "$APP" build/Payload/
(cd build && zip -qr ProSeU-ios-unsigned.ipa Payload && rm -rf Payload)
cd ../..
ls -l sur/ios/build/
python3 sur/tools/verify-artifact.py zip sur/ios/build/ProSeU-ios-unsigned.ipa \
  --require '^Payload/[^/]+\.app/ProSeU$' \
  --require '^Payload/[^/]+\.app/Info\.plist$' \
  --require '^Payload/[^/]+\.app/www/index\.html$' \
  --forbid 'stories\.json$' \
  --forbid '/www/sw\.js$' \
