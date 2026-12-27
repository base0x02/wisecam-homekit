#!/bin/sh
# WiseCam: the Recordings page.
#   GET                         -> wisecam-recording status
#   GET ?day=2026-12-27         -> the recordings of one day
#   GET ?play=<recording>       -> the video; in parts, so the player can skip ahead
#   GET ?save=<recording>       -> the same, as a download
#   POST {"set":"mode","value":"motion"}   -> change one setting, then the new state
#   POST {"delete":"<recording or day>"}
# shellcheck disable=SC1091

. /var/www/x/auth.sh
require_auth

R=/usr/sbin/wisecam-recording
send_json() {
	printf 'Status: %s\n' "${2:-200 OK}"
	printf 'Content-Type: application/json\nCache-Control: no-store\nConnection: close\n\n'
	printf '%s\n' "$1"
	exit 0
}
error() { send_json "{\"error\":{\"message\":\"$(printf '%s' "$1" | tr -d '\000-\037' | sed 's/\\/\\\\/g; s/"/\\"/g')\"}}" "$2"; }
field() { printf '%s' "$body" | sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\\([A-Za-z0-9_.\\/-]*\\)\".*/\\1/p"; }

video() { # <recording> <inline|attachment>
	f=$($R path "$1" 2>&1) || error "$f" "404 Not Found"
	size=$(stat -c %s "$f")
	from=0 to=$((size - 1)) part=
	r=$(printf '%s' "$HTTP_RANGE" | sed -n 's/^bytes=\([0-9]\{0,12\}-[0-9]\{0,12\}\)$/\1/p')
	case "$r" in
		'' | -) ;;
		-*) part=1; from=$((size - ${r#-})); [ $from -ge 0 ] || from=0 ;;
		*) part=1; from=${r%-*}; [ -z "${r#*-}" ] || [ "${r#*-}" -ge $to ] || to=${r#*-} ;;
	esac
	if [ $from -gt $to ]; then
		printf 'Status: 416 Range Not Satisfiable\nContent-Range: bytes */%s\nContent-Length: 0\n\n' "$size"
		exit 0
	fi
	n=$((to - from + 1))
	[ -n "$part" ] && printf 'Status: 206 Partial Content\nContent-Range: bytes %s-%s/%s\n' $from $to "$size" || printf 'Status: 200 OK\n'
	name=$(printf '%s' "${1#clips/}" | sed 's|/[0-9][0-9]/|/|; s|/|_|')
	printf 'Content-Type: video/mp4\nAccept-Ranges: bytes\nContent-Length: %s\nContent-Disposition: %s; filename="%s_%s"\nCache-Control: private, no-store\n\n' \
		$n "$2" "$(hostname)" "$name"
	[ "$REQUEST_METHOD" != HEAD ] || exit 0
	# dd jumps to the right place; tail and head cut off what the blocks have too much
	dd if="$f" bs=65536 skip=$((from / 65536)) 2>/dev/null | tail -c +$((from % 65536 + 1)) | head -c $n
	exit 0
}

case "$REQUEST_METHOD" in
	GET | HEAD)
		q=$(printf '%s' "$QUERY_STRING" | sed 's/%2[Ff]/\//g')
		case "$q" in
			day=*) out=$($R list "${q#day=}" 2>&1) && send_json "$out" || error "$out" "422 Unprocessable Entity" ;;
			play=*) video "${q#play=}" inline ;;
			save=*) video "${q#save=}" attachment ;;
		esac
		;;
	POST)
		len=${CONTENT_LENGTH:-0}
		case "$len" in '' | *[!0-9]*) len=0 ;; esac
		[ "$len" -gt 0 ] && [ "$len" -lt 512 ] || error "Missing request." "400 Bad Request"
		body=$(head -c "$len")
		if [ -n "$(field delete)" ]; then
			out=$($R delete "$(field delete)" 2>&1)
		else
			out=$($R set "$(field set)" "$(field value)" 2>&1)
		fi || error "${out:-That did not work.}" "422 Unprocessable Entity"
		;;
	*) error "Method not allowed." "405 Method Not Allowed" ;;
esac
send_json "$($R status)"
