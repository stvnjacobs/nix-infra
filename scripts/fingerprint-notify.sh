id=0

notify() {
  local reply
  reply=$(gdbus call --session \
    --dest org.freedesktop.Notifications \
    --object-path /org/freedesktop/Notifications \
    --method org.freedesktop.Notifications.Notify \
    fingerprint "$id" "" "$1" "$2" '[]' '{}' 0) || return 0
  # The reply looks like "(uint32 7,)".
  id=$(sed -E 's/.* ([0-9]+),\)$/\1/' <<<"$reply")
}

dismiss() {
  if [ "$id" != 0 ]; then
    gdbus call --session \
      --dest org.freedesktop.Notifications \
      --object-path /org/freedesktop/Notifications \
      --method org.freedesktop.Notifications.CloseNotification \
      "$id" >/dev/null || true
    id=0
  fi
}

finger="finger"
retry=false

gdbus monitor --system --dest net.reactivated.Fprint | while IFS= read -r line; do
  case "$line" in
    *VerifyFingerSelected*)
      finger=$(sed -E "s/.*\('([a-z-]+)',\)$/\1/; s/-/ /g" <<<"$line")
      if [ "$finger" = any ]; then finger="finger"; fi
      ;;
    *"'finger-needed': <true>"*)
      if $retry; then
        notify "Fingerprint not recognized" "Place your $finger on the reader again."
      else
        notify "Fingerprint needed" "Place your $finger on the reader."
      fi
      retry=false
      ;;
    # A failed match ends the check, and the program asking may start another.
    # The notification stays up so that the next one can say why.
    *"VerifyStatus ('verify-no-match'"*)
      retry=true
      ;;
    *"VerifyStatus ('verify-retry-scan'"* | *"VerifyStatus ('verify-swipe-too-short'"* | \
      *"VerifyStatus ('verify-finger-not-centered'"* | *"VerifyStatus ('verify-remove-and-retry'"*)
      notify "Fingerprint not read" "Lift your finger and place it on the reader again."
      ;;
    *"'finger-needed': <false>"*)
      if ! $retry; then dismiss; fi
      ;;
    *"does not have an owner"*)
      retry=false
      dismiss
      ;;
  esac
done
