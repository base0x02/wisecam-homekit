#!/bin/sh
# WiserCam: the Upgrade page.
#   GET                                             -> version, sensor and state
#   POST an upload (application/x-wisercam-upgrade)  -> check it, write it, restart
# shellcheck disable=SC1091

. /var/www/x/auth.sh
require_auth
exec /usr/sbin/wisecam-upgrade cgi
