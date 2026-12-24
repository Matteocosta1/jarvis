#!/bin/bash
# avvia il database del laboratorio (solo locale, porta 55432)
set -e
PGD=/home/claude/lab/pg; BIN=/usr/lib/postgresql/16/bin
chmod o+x /home/claude /home/claude/lab 2>/dev/null || true
if [ ! -d "$PGD" ]; then mkdir -p "$PGD"; chown postgres "$PGD"; su postgres -c "$BIN/initdb -D $PGD -E UTF8 --locale=C.UTF-8 -U postgres" >/dev/null; echo "listen_addresses='127.0.0.1'
port=55432
unix_socket_directories='/tmp'
shared_buffers=256MB
fsync=off
timezone='UTC'" >> $PGD/postgresql.conf; fi
su postgres -c "$BIN/pg_ctl -D $PGD -l /tmp/pg_lab.log -w start" >/dev/null 2>&1 || true
su postgres -c "$BIN/pg_isready -h 127.0.0.1 -p 55432"
