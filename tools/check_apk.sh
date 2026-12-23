#!/usr/bin/env bash
# Checks a built APK, or the store bundle (AAB), before it is published: signed with the app's one key (so it
# installs over the old app), the expected package, name and (when given) versionCode. An APK: native code for ARM
# phones only (arm64-v8a and armeabi-v7a: every phone; x86_64 is for emulators), stored compressed (about half the
# download). A bundle: native code for arm64-v8a, armeabi-v7a and x86_64 (the store gives each phone its own part).
# Prints a summary.
# Usage: tools/check_apk.sh <apk|aab> <package> <app name> [versionCode]
set -euo pipefail
apk=$1 package=$2 label=$3 code=${4:-}
cert=2e7297e530da392b4c462f2d9e8731c4
sdk=${ANDROID_HOME:-${ANDROID_SDK_ROOT:?set ANDROID_HOME}}
tools=$(ls -d "$sdk"/build-tools/* | sort -V | tail -1)
fail=0
bad() { echo "FAIL: $*"; fail=1; }

if [[ $apk == *.aab ]]; then
  kind=bundle want='arm64-v8a armeabi-v7a x86_64 '
  # A bundle is signed as a jar: keytool prints each signer's key as "SHA256: 2E:72:97:...".
  signers=$(keytool -printcert -jarfile "$apk" | sed -n 's/^[[:space:]]*SHA256: //p' | tr -d ':' | tr 'A-F' 'a-f' |
    sort -u)
  # Its base module's manifest and resources, at the top of a zip, are an APK in protobuf form that aapt2 reads.
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  unzip -q -j -d "$tmp" "$apk" base/manifest/AndroidManifest.xml base/resources.pb
  (cd "$tmp" && zip -q base.apk AndroidManifest.xml resources.pb)
  badging=$("$tools/aapt2" dump badging "$tmp/base.apk")
  abis=$(unzip -Z1 "$apk" 'base/lib/*' | cut -d/ -f3 | sort -u | tr '\n' ' ')
else
  kind=APK want='arm64-v8a armeabi-v7a '
  # apksigner says "Signer #1 certificate ..." (build-tools 36 and older) or "V2 Signer: certificate ..." (37 and
  # newer). A source stamp is not a signer.
  signers=$("$tools/apksigner" verify --print-certs "$apk" |
    sed -n '/Stamp/!s/^.*Signer.* certificate SHA-256 digest: //p' | sort -u)
  badging=$("$tools/aapt2" dump badging "$apk")
  abis=$(unzip -Z1 "$apk" 'lib/*' | cut -d/ -f2 | sort -u | tr '\n' ' ')
  stored=$(unzip -v "$apk" 'lib/*' | awk '$2 == "Stored" {print $NF}')
  [[ -z $stored ]] || bad "native libraries stored uncompressed: $(echo $stored)"
fi

[[ -n $signers && $signers != *$'\n'* && $signers == "$cert"* ]] ||
  bad "signed by $(echo ${signers:-nothing}), not only the app's key ($cert…)"
got_package=$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<<"$badging")
got_label=$(sed -n "s/^application-label:'\(.*\)'$/\1/p" <<<"$badging")
version=$(sed -n "s/^package: .* versionCode='\([0-9]*\)' versionName='\([^']*\)'.*/\1 \2/p" <<<"$badging")
[[ $got_package == "$package" ]] || bad "package is $got_package, not $package"
[[ $got_label == "$label" ]] || bad "app name is $got_label, not $label"
[[ -z $code || ${version%% *} == "$code" ]] || bad "versionCode is ${version%% *}, not $code"
[[ $abis == "$want" ]] || bad "native code for: $abis(want ${want% })"

echo "$apk: $(du -m "$apk" | cut -f1) MB $kind, $got_package \"$got_label\"" \
  "versionCode ${version%% *} (${version#* }), ${abis% }, cert $(echo ${signers:-none} | cut -c1-32)…"
exit $fail
