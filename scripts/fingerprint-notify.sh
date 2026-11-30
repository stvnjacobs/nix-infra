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

led=/sys/class/leds/chromeos:multicolor:power
red="100 0 0 0 0 0"
green="0 100 0 0 0 0"
# The light has no amber element. Asking for amber gives orange.
orange="0 0 0 0 0 100"
led_job=""

# The light may not be writable yet, and that must not stop the notifications.
led_write() {
  { printf '%s\n' "$2" >"$led/$1"; } 2>/dev/null || true
}

led_show() {
  led_write trigger none
  led_write multi_intensity "$1"
  led_write brightness 100
}

led_stop() {
  if [ -n "$led_job" ]; then
    kill "$led_job" 2>/dev/null || true
    wait "$led_job" 2>/dev/null || true
    led_job=""
  fi
}

led_auto() {
  led_stop
  led_write trigger chromeos-auto
}

led_blink() {
  led_stop
  (
    if $1; then
      led_show "$red"
      sleep 1
    fi
    while true; do
      led_show "$orange"
      sleep 0.5
      led_write brightness 0
      sleep 0.5
    done
  ) &
  led_job=$!
}

led_flash_green() {
  led_stop
  (
    led_show "$green"
    # The finger covers the light when it matches, so it has to outlast the touch.
    sleep 2
    led_write trigger chromeos-auto
  ) &
  led_job=$!
}

finger="finger"
retry=false
matched=false

gdbus monitor --system --dest net.reactivated.Fprint | while IFS= read -r line; do
  case "$line" in
    *VerifyFingerSelected*)
      finger=$(sed -E "s/.*\('([a-z-]+)',\)$/\1/; s/-/ /g" <<<"$line")
      if [ "$finger" = any ]; then finger="finger"; fi
      ;;
    *"'finger-needed': <true>"*)
      led_blink "$retry"
      matched=false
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
      led_stop
      led_show "$red"
      ;;
    *"VerifyStatus ('verify-match'"*)
      matched=true
      led_flash_green
      ;;
    *"VerifyStatus ('verify-retry-scan'"* | *"VerifyStatus ('verify-swipe-too-short'"* | \
      *"VerifyStatus ('verify-finger-not-centered'"* | *"VerifyStatus ('verify-remove-and-retry'"*)
      notify "Fingerprint not read" "Lift your finger and place it on the reader again."
      ;;
    # After a match, the green flash hands the light back on its own.
    *"'finger-needed': <false>"*)
      if ! $retry; then
        dismiss
        if ! $matched; then led_auto; fi
      fi
      ;;
    *"does not have an owner"*)
      retry=false
      dismiss
      if ! $matched; then led_auto; fi
      ;;
  esac
done
