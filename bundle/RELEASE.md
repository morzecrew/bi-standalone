# bi

The whole BI system as one morzer release: bi-backend (the API and its
worker), bi-frontend, Postgres, and one Caddy edge serving them on one origin.

## Changed

- First bundle. `apply` migrates with flyway from the migrations image, then
  runs the backend's `bootstrap`, which keeps the administrator and workspace
  that exist.
- The workspaces' lakes now live in the `lake-data` volume, which the worker
  writes and the API reads; backups copy it cold beside the database. Lakes an
  earlier bundle built stayed inside the worker's container, so the API
  could not read them: reset a dev machine after updating.
- Backups dump the database with `pg_dump`, with the workspaces' reader roles,
  instead of copying its volume: a backup no longer carries the WAL Postgres
  keeps for reuse, and Postgres keeps running while it is taken. A restore
  drops the database and the reader roles and loads the backup's, so nothing
  made since the backup is left. A backup an earlier bundle took restores as
  it did, volume and all.
- On a dev machine, `morzer task run reset` starts over: the database dropped,
  the lakes' volume emptied, migrated and bootstrapped again, the secrets and
  settings kept.

## Before you install

- Set the one operator secret, `admin_password`, the first administrator's
  password. The database password and the key material are generated at
  `init`; so are placeholders for `llm_api_key` and `telegram_bot_token`, which
  the operator replaces to use the chat and the Telegram summaries.
- Give `--domain` for HTTPS. Sign-in needs it: the auth cookies are `Secure`.
- Docker Engine 28.0.0 and Compose v2.35.0 or later, on amd64.

## Rolling back

A dev build declares `rollback_safe: true`; a release declares what its
components do. Where it is true, between two releases on one schema `morzer
rollback` returns to the previous release, and an update that fails after its
migrations returns to it by itself.

Across a schema change it is a restore, not a rollback: a release reads only
the schema it produces, so the manager refuses the rollback and names the
pre-update backup. An update that fails in its migrations, or after moving the
schema, stops for a person instead of returning on its own.

Restore a backup this bundle took on this bundle or a later one. An earlier
bundle has no restore hook: it would put back the lakes and the certificates
and leave the database as it is.
