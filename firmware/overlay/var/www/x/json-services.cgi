#!/bin/sh
# WiseCam: the service switches on the Home page.
#   GET                                -> state of every service
#   POST {"service":"ssh","on":true}   -> change one, then its new state
# shellcheck disable=SC1091

. /var/www/x/auth.sh
require_auth

send_json() {
	printf 'Status: %s\n' "${2:-200 OK}"
	printf 'Content-Type: application/json\nCache-Control: no-store\nConnection: close\n\n'
	printf '%s\n' "$1"
	exit 0
}
error() { send_json "{\"error\":{\"message\":\"$1\"}}" "$2"; }

S=/usr/sbin/wisecam-services
case "$REQUEST_METHOD" in
	GET) ;;
	POST)
		len=${CONTENT_LENGTH:-0}
		case "$len" in '' | *[!0-9]*) len=0 ;; esac
		[ "$len" -gt 0 ] && [ "$len" -lt 256 ] || error "missing request" "400 Bad Request"
		body=$(head -c "$len")
		name=$(printf '%s' "$body" | sed -n 's/.*"service"[[:space:]]*:[[:space:]]*"\([a-z]*\)".*/\1/p')
		on=$(printf '%s' "$body" | sed -n 's/.*"on"[[:space:]]*:[[:space:]]*\([a-z]*\).*/\1/p')
		case "$name" in preview | rtsp | onvif | ssh | web) ;; *) error "unknown service" "400 Bad Request" ;; esac
		case "$on" in true) v=on ;; false) v=off ;; *) error "on must be true or false" "400 Bad Request" ;; esac
		if [ "$name $v" = "web off" ]; then
			# Answer first: this stops the server that is answering.
			setsid sh -c "sleep 2; $S set web off" </dev/null >/dev/null 2>&1 &
			send_json '{"web":{"on":false,"running":false}}'
		fi
		$S set "$name" "$v" >/dev/null 2>&1 || error "could not change $name" "500 Internal Server Error"
		;;
	*) error "method not allowed" "405 Method Not Allowed" ;;
esac
send_json "$($S status)"
