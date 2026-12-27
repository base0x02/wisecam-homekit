#!/bin/sh
# WiseCam: everything the Home page shows and changes, in one request.
#   GET                                          -> wisecam-settings status
#   POST {"set":"flip","value":"on"}             -> change one, then the new state
#   POST {"set":"name","value64":"…"}            -> text values are base64
#   POST {"set":"wifi","ssid64":"…","value64":"…"} -> save, then restart the camera
# shellcheck disable=SC1091

. /var/www/x/auth.sh
require_auth

send_json() {
	printf 'Status: %s\n' "${2:-200 OK}"
	printf 'Content-Type: application/json\nCache-Control: no-store\nConnection: close\n\n'
	printf '%s\n' "$1"
	exit 0
}
error() { send_json "{\"error\":{\"message\":\"$(printf '%s' "$1" | tr -d '\000-\037' | sed 's/\\/\\\\/g; s/"/\\"/g')\"}}" "$2"; }

S=/usr/sbin/wisecam-settings
field() { printf '%s' "$body" | sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\\([A-Za-z0-9+\\/=]*\\)\".*/\\1/p"; }
text() { field "$1" | base64 -d 2>/dev/null; }

case "$REQUEST_METHOD" in
	GET) ;;
	POST)
		len=${CONTENT_LENGTH:-0}
		case "$len" in '' | *[!0-9]*) len=0 ;; esac
		[ "$len" -gt 0 ] && [ "$len" -lt 1024 ] || error "Missing request." "400 Bad Request"
		body=$(head -c "$len")
		name=$(field set)
		case "$name" in
			flip | night | logo | mic | speaker) out=$($S set "$name" "$(field value)" 2>&1) ;;
			name) out=$($S set name "$(text value64)" 2>&1) ;;
			password) out=$(text value64 | $S set password 2>&1) ;;
			wifi) out=$(text value64 | $S set wifi "$(text ssid64)" 2>&1) ;;
			*) error "Unknown setting." "400 Bad Request" ;;
		esac || error "${out:-That did not work.}" "422 Unprocessable Entity"
		case "$name" in
			password)
				# Other browsers have to log in again with the new password.
				for f in /tmp/sessions/*; do
					[ -f "$f" ] || continue
					[ "${f##*/}" = "$SESSION_ID" ] || rm -f "$f"
				done
				[ -z "$SESSION_ID" ] || sed -i 's/^is_default_password=.*/is_default_password=false/' "/tmp/sessions/$SESSION_ID"
				;;
			wifi)
				# As in reboot.cgi: answer first, then restart on its own.
				setsid sh -c 'sleep 3; sync; reboot -f' </dev/null >/dev/null 2>&1 &
				send_json '{"restarting":true}'
				;;
		esac
		;;
	*) error "Method not allowed." "405 Method Not Allowed" ;;
esac
send_json "$($S status)"
