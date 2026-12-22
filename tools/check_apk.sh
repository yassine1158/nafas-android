#!/usr/bin/env bash
# Checks a built APK before it is published: signed with the app's one key (so it installs over the old app),
# the expected package and name, native code for ARM phones only (arm64-v8a and armeabi-v7a: every phone;
# x86_64 is for emulators) and stored compressed (about half the download). Prints its size.
# Usage: tools/check_apk.sh <apk> <package> <app name>
set -euo pipefail
apk=$1 package=$2 label=$3
cert=2e7297e530da392b4c462f2d9e8731c4
sdk=${ANDROID_HOME:-${ANDROID_SDK_ROOT:?set ANDROID_HOME}}
tools=$(ls -d "$sdk"/build-tools/* | sort -V | tail -1)
fail=0
bad() { echo "FAIL: $*"; fail=1; }

# The signers' keys: apksigner says "Signer #1 certificate ..." (build-tools 36 and older) or "V2 Signer:
# certificate ..." (37 and newer). A source stamp is not a signer.
signers=$("$tools/apksigner" verify --print-certs "$apk" |
  sed -n '/Stamp/!s/^.*Signer.* certificate SHA-256 digest: //p' | sort -u)
[[ -n $signers && $signers != *$'\n'* && $signers == "$cert"* ]] ||
  bad "signed by $(echo ${signers:-nothing}), not only the app's key ($cert…)"

badging=$("$tools/aapt2" dump badging "$apk")
grep -q "^package: name='$package'" <<<"$badging" || bad "package is not $package"
grep -q "^application-label:'$label'$" <<<"$badging" || bad "app name is not $label"

abis=$(unzip -Z1 "$apk" 'lib/*' | cut -d/ -f2 | sort -u | tr '\n' ' ')
[[ $abis == 'arm64-v8a armeabi-v7a ' ]] || bad "native code for: $abis(want arm64-v8a armeabi-v7a)"

stored=$(unzip -v "$apk" 'lib/*' | awk '$2 == "Stored" {print $NF}')
[[ -z $stored ]] || bad "native libraries stored uncompressed: $(echo $stored)"

echo "$apk: $(du -m "$apk" | cut -f1) MB, $package \"$label\", ${abis% }, cert $(echo ${signers:-none} | cut -c1-32)…"
exit $fail
