#!/bin/sh
# WiseCam: save and restore the settings. The work is in wisecam-backup.
#   GET             -> the SD card and the backups on it
#   GET ?download   -> a backup file
#   POST a backup (application/x-wisecam)       -> what it holds; kept for "upload"
#   POST {"do":"save"}                          -> save to the SD card
#   POST {"do":"restore","file":"upload|path"}  -> restore, then restart
# shellcheck disable=SC1091

. /var/www/x/auth.sh
require_auth
exec /usr/sbin/wisecam-backup cgi full
