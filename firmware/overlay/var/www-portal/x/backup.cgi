#!/bin/sh
# WiseCam: restore a backup during first setup. There is no login here, so this
# can list and restore backups, but never make one or hand one out.
exec /usr/sbin/wisecam-backup cgi portal
