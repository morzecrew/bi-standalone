#!/usr/bin/env bash
#
# Write the marker `before` into Postgres, back up, write `after`, restore,
# and fail unless it reads `before` again. A workspace's reader role is the
# cluster's, outside the database: the one the backup saw must come back with
# its grant, and one made after the backup must not.
set -euo pipefail
# shellcheck source=/dev/null
. /rig/smoke-lib.sh
# shellcheck source=.github/smoke.d/lib/markers.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/markers.sh"

write_marker before
kept=t00000000000000000000000000000000_reader
later=t00000000000000000000000000000001_reader
psql_bi "create role ${kept} login; grant select on smoke_marker to ${kept}" >/dev/null

# Under --json morzer's error is only in the envelope on stdout.
if ! out=$(sudo morzer backup --reason smoke --json); then
	printf '%s\n' "${out}" >&2
	exit 1
fi
id=$(jq -r '.data.id // .data.backup.id // .data.backup_id // empty' <<<"${out}")
[ -n "${id}" ] || die "morzer backup reported no backup id"
echo "20-backup-restore.sh: backup ${id}"

write_marker after
check_marker after
psql_bi "create role ${later}" >/dev/null

installation=$(sudo morzer status --json | jq -r '.data.installation_id // .data.installation.id // empty')
[ -n "${installation}" ] || die "morzer status reported no installation id"
sudo morzer --verbose restore --backup "${id}" --force --confirm "${installation}"
check_marker before
[ "$(psql_bi "select has_table_privilege('${kept}', 'smoke_marker', 'select')")" = t ] \
	|| die "the restore did not bring back ${kept} with its grant"
[ "$(psql_bi "select count(*) from pg_roles where rolname = '${later}'")" = 0 ] \
	|| die "${later}, made after the backup, survived the restore"
echo "20-backup-restore.sh: the reader roles are the backup's"
