# luna-postgres

PostgreSQL 18 (alpine) for Luna: TLS with a generated certificate (`generate-tls.sh`), its
`postgresql.conf` and `pg_hba.conf` (TLS for network clients), and a role and a database per
service, made when the data volume is created (`/docker-entrypoint-initdb.d/10-luna.sh`).

## Run it

```sh
docker run -d -p 5432:5432 -v pgdata:/var/lib/postgresql/data \
  -e POSTGRES_DB=auth_db -e POSTGRES_USER=auth -e POSTGRES_PASSWORD=… \
  -e AUTH_DB_PASSWORD=… -e DASHBOARD_DB_PASSWORD=… -e PAGES_DB_PASSWORD=… \
  -e FILES_DB_PASSWORD=… -e FORMS_DB_PASSWORD=… \
  --entrypoint /bin/sh alexandershibisty/luna-postgres:18 -c \
  "/usr/local/bin/generate-tls.sh && exec docker-entrypoint.sh postgres -c config_file=/etc/postgresql/postgresql.conf -c hba_file=/etc/postgresql/pg_hba.conf"
```

The databases: `auth_db` (auth_service), `dashboard` (dashboard_user), `pages_db`
(pages_service), `files_db` (files_service), `forms_db` (forms_service). On an existing volume
a new service's database is made by running the script again (idempotent):
`docker exec -i <container> bash -s < 10-luna.sh`.

## Tags

`<version>` (e.g. `0.3.1`) and `latest`. Built for linux/amd64.

## Luna

Luna is a platform for applications: accounts and sign-in, API keys, sites made in a
visual editor, files and forms. Its images:

| Image | |
| --- | --- |
| `alexandershibisty/luna-dashboard` | the developer console, API keys, the site editor |
| `alexandershibisty/luna-auth` | sign-up and sign-in of the applications' users |
| `alexandershibisty/luna-pages` | the applications' sites (CMS) |
| `alexandershibisty/luna-files` | files: folders, uploads, public links |
| `alexandershibisty/luna-forms` | the sites' forms and their submissions |
| `alexandershibisty/luna-nginx` | the edge: TLS and the services' hosts |
| `alexandershibisty/luna-postgres` | PostgreSQL 18 with TLS and the services' databases |
| `alexandershibisty/luna-mail` | postfix + dovecot |

Source: https://github.com/shibisty/luna-kubs (the stack) · https://github.com/shibisty/luna-kubs/tree/HEAD/postgres
