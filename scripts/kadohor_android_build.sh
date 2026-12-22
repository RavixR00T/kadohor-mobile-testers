#!/usr/bin/env bash
# android_build helper for the Kadohor app repo (dispatched as
#   -f android_build='bash $GITHUB_WORKSPACE/scripts/kadohor_android_build.sh').
# 1. Recreates the gitignored build inputs (.env, android/app/google-services.json)
#    from the BUILD_ARGS secret; they are base64 so the bytes are exact.
# 2. Generates a throwaway debug keystore (the repo ships no keystore).
# 3. Builds the debug APK: the release variant needs a signing key, which this
#    pipeline does not keep.
set -euo pipefail
printf '%s' "${BUILD_ARGS_SECRET:-}" | tr -d '\r' | bash
if [ -f package.json ]; then npm ci || npm install; fi
chmod +x android/gradlew   # the app repo was committed from Windows: no exec bit
if [ ! -f android/app/debug.keystore ]; then
  keytool -genkeypair -keystore android/app/debug.keystore -storepass android -alias androiddebugkey \
    -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
fi
# build.gradle throws at configuration time when key.properties is missing, even for
# assembleDebug: give it a throwaway keystore (never committed, runner only)
if [ ! -f android/key.properties ]; then
  keytool -genkeypair -keystore android/app/testers.keystore -storepass testersonly -alias testers \
    -keypass testersonly -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Agent Testers,O=Test,C=US"
  printf 'storeFile=testers.keystore\nstorePassword=testersonly\nkeyAlias=testers\nkeyPassword=testersonly\n' > android/key.properties
fi
cd android
exec ./gradlew assembleDebug -PreactNativeArchitectures=x86_64 --build-cache
