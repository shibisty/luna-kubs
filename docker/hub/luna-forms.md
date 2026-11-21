# luna-forms

The forms of applications registered in luna-dashboard and their submissions: the public endpoint the published forms post to (`/submit/…`, CORS), the script they load (`/runtime.js`), files of submissions (kept in luna-files), the forms API behind API keys.

## Run it

The image is a static Go binary on distroless (non-root, no shell), listening on `:8080`.
It needs PostgreSQL and the other Luna services; the whole stack is in Luna's
`docker-compose.yml` (github.com/shibisty/luna-kubs) and in its Kubernetes manifests (`k8s/`).

```sh
docker run --rm alexandershibisty/luna-forms:latest migrate   # the database migrations, then
docker run -p 8080:8080 --env-file luna-forms.env alexandershibisty/luna-forms:latest
```

Commands: no argument — the server; `migrate` — pending migrations (an init
container in Kubernetes); `healthcheck` — the image's health check (`GET /healthz`).

## Environment

| Variable | |
| --- | --- |
| `DATABASE_DSN` | `postgres://forms_service:…@postgres:5432/forms_db?sslmode=require` |
| `LUNA_DASHBOARD_URL`, `LUNA_DASHBOARD_TOKEN` | luna-dashboard's internal API (API keys) |
| `FORMS_PUBLIC_URL` | its own public address (what the forms post to) |
| `LUNA_FILES_URL`, `LUNA_FILES_TOKEN` | luna-files' internal API (the files of submissions) |

Common to the Go services: `APP_ENV` (production), `APP_URL` (its public https address),
`HTTP_ADDR` (`:8080`), `HTTP_TRUSTED_PROXIES` (`private`: client addresses from the
cluster's proxies), `API_DOCS` (`true`: the OpenAPI docs at `/docs`), `DB_DRIVER` (`postgres`).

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

Source: https://github.com/shibisty/luna-kubs (the stack) · https://github.com/shibisty/luna-forms
