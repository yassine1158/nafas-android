#!/usr/bin/env bash
# Checks a built APK, or the store bundle (AAB), before it is published: signed with the app's one key (so it
# installs over the old app), the expected package, name and (when given) versionCode. An APK: native code for ARM
# phones only (arm64-v8a and armeabi-v7a: every phone; x86_64 is for emulators), stored compressed (about half the
# download). A bundle: native code for arm64-v8a, armeabi-v7a and x86_64 (the store gives each phone its own part).
# Both: every 64-bit library loads on phones with 16 KB memory pages (Google Play asks it of every app with native
# code): each of its LOAD segments is aligned to at least 16 KB. Reminders: it may post notifications and set them
# again after a restart, and asks for no exact alarm and no full-screen notice (Google Play restricts those). The
# home screen widget: its receiver is there, private, with the widget's description. Prints a summary.
# Usage: tools/check_apk.sh <apk|aab> <package> <app name> [versionCode]
set -euo pipefail
apk=$1 package=$2 label=$3 code=${4:-}
cert=2e7297e530da392b4c462f2d9e8731c4
sdk=${ANDROID_HOME:-${ANDROID_SDK_ROOT:?set ANDROID_HOME}}
tools=$(ls -d "$sdk"/build-tools/* | sort -V | tail -1)
fail=0
bad() { echo "FAIL: $*"; fail=1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [[ $apk == *.aab ]]; then
  kind=bundle want='arm64-v8a armeabi-v7a x86_64 ' lib=base/lib
  # A bundle is signed as a jar: keytool prints each signer's key as "SHA256: 2E:72:97:...".
  signers=$(keytool -printcert -jarfile "$apk" | sed -n 's/^[[:space:]]*SHA256: //p' | tr -d ':' | tr 'A-F' 'a-f' |
    sort -u)
  # Its base module's manifest and resources, at the top of a zip, are an APK in protobuf form that aapt2 reads.
  unzip -q -j -d "$tmp" "$apk" base/manifest/AndroidManifest.xml base/resources.pb
  (cd "$tmp" && zip -q base.apk AndroidManifest.xml resources.pb)
  base=$tmp/base.apk
else
  kind=APK want='arm64-v8a armeabi-v7a ' lib=lib
  # apksigner says "Signer #1 certificate ..." (build-tools 36 and older) or "V2 Signer: certificate ..." (37 and
  # newer). A source stamp is not a signer.
  signers=$("$tools/apksigner" verify --print-certs "$apk" |
    sed -n '/Stamp/!s/^.*Signer.* certificate SHA-256 digest: //p' | sort -u)
  base=$apk
  stored=$({ unzip -v "$apk" 'lib/*' 2>/dev/null || true; } | awk '$2 == "Stored" {print $NF}')
  [[ -z $stored ]] || bad "native libraries stored uncompressed: $(echo $stored)"
fi
badging=$("$tools/aapt2" dump badging "$base")
manifest=$("$tools/aapt2" dump xmltree --file AndroidManifest.xml "$base")

# The native libraries, as <lib>/<abi>/<name>.so.
libs=$({ unzip -Z1 "$apk" "$lib/*" 2>/dev/null || true; } | grep '\.so$' || true)
abis=$(sed "s|^$lib/||; s|/.*||" <<<"$libs" | sort -u | tr '\n' ' ')
abis=${abis# }
[[ -n $libs ]] || bad "no native code"
# 16 KB pages: a 64-bit library loads only if each LOAD segment starts on a page boundary, so it must be aligned to
# 16 KB (0x4000) or more (readelf -l prints each segment's alignment last).
pages=1
for so in $(grep -E "^$lib/(arm64-v8a|x86_64)/" <<<"$libs" || true); do
  unzip -q -o -d "$tmp/so" "$apk" "$so"
  aligns=$(readelf -lW "$tmp/so/$so" 2>/dev/null | awk '$1 == "LOAD" {print $NF}' || true)
  [[ -n $aligns ]] || { bad "$so: not a library (no LOAD segments)"; pages=0; continue; }
  least=$(for a in $aligns; do echo $((a)); done | sort -n | head -1)
  ((least >= 0x4000)) || { bad "$so: segments aligned to $((least / 1024)) KB"; pages=0; }
done

[[ -n $signers && $signers != *$'\n'* && $signers == "$cert"* ]] ||
  bad "signed by $(echo ${signers:-nothing}), not only the app's key ($cert…)"
got_package=$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<<"$badging")
got_label=$(sed -n "s/^application-label:'\(.*\)'$/\1/p" <<<"$badging")
version=$(sed -n "s/^package: .* versionCode='\([0-9]*\)' versionName='\([^']*\)'.*/\1 \2/p" <<<"$badging")
[[ $got_package == "$package" ]] || bad "package is $got_package, not $package"
[[ $got_label == "$label" ]] || bad "app name is $got_label, not $label"
[[ -z $code || ${version%% *} == "$code" ]] || bad "versionCode is ${version%% *}, not $code"
[[ $abis == "$want" ]] || bad "native code for: ${abis:-nothing }(want ${want% })"
perms=$(sed -n "s/^uses-permission: name='\([^']*\)'.*/\1/p" <<<"$badging")
for p in POST_NOTIFICATIONS RECEIVE_BOOT_COMPLETED; do
  grep -qx "android.permission.$p" <<<"$perms" || bad "missing $p"
done
for p in SCHEDULE_EXACT_ALARM USE_EXACT_ALARM USE_FULL_SCREEN_INTENT; do
  ! grep -qx "android.permission.$p" <<<"$perms" || bad "asks for $p"
done
# The widget's receiver: the lines from its element to the next element as deep or less (aapt2 indents children).
widget=$(awk '/ E: / { at = index($0, "E: "); if (open && at <= depth) open = 0 }
  / E: receiver / { open = 1; depth = index($0, "E: "); n++ }
  open { block[n] = block[n] $0 "\n" }
  END { for (i = 1; i <= n; i++) if (block[i] ~ /"com\.nafas\.app\.NafasWidget"/) printf "%s", block[i] }' <<<"$manifest")
if [[ -z $widget ]]; then
  bad "no home screen widget (receiver com.nafas.app.NafasWidget)"
else
  grep -q '"android.appwidget.provider"' <<<"$widget" || bad "the widget has no description (android.appwidget.provider)"
  grep -q '"android.appwidget.action.APPWIDGET_UPDATE"' <<<"$widget" || bad "the widget is never updated"
  grep -q ':exported([^)]*)=false' <<<"$widget" || bad "the widget's receiver is open to other apps"
fi

echo "$apk: $(du -m "$apk" | cut -f1) MB $kind, $got_package \"$got_label\"" \
  "versionCode ${version%% *} (${version#* }), $(echo ${abis:-no native code})$( ((pages)) && [[ -n $libs ]] && echo ', 16 KB pages')," \
  "cert $(echo ${signers:-none} | cut -c1-32)…"
exit $fail
