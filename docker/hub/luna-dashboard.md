# luna-dashboard

The Luna developer console: developers sign up, register their applications and create API keys with scopes; they manage the applications' users, files, forms and edit their sites in a GrapesJS editor (luna-studio). The other services check API keys against its internal API.

## Run it

The image is a static Go binary on distroless (non-root, no shell), listening on `:8080`.
It needs PostgreSQL and the other Luna services; the whole stack is in Luna's
`docker-compose.yml` (github.com/shibisty/luna-kubs) and in its Kubernetes manifests (`k8s/`).

```sh
docker run --rm alexandershibisty/luna-dashboard:latest migrate   # the database migrations, then
docker run -p 8080:8080 --env-file luna-dashboard.env alexandershibisty/luna-dashboard:latest
```

Commands: no argument — the server; `migrate` — pending migrations (an init
container in Kubernetes); `healthcheck` — the image's health check (`GET /healthz`).

## Environment

| Variable | |
| --- | --- |
| `DATABASE_DSN` | `postgres://dashboard_user:…@postgres:5432/dashboard?sslmode=require` |
| `LUNA_SERVICE_TOKENS` | tokens the other services call its internal API with |
| `LUNA_AUTH_URL`, `LUNA_AUTH_TOKEN` | luna-auth's internal API (the users pages) |
| `LUNA_PAGES_URL`, `LUNA_PAGES_TOKEN` | luna-pages' internal API (the site editor) |
| `LUNA_FILES_URL`, `LUNA_FILES_TOKEN` | luna-files' internal API (the file browser) |
| `LUNA_FORMS_URL`, `LUNA_FORMS_TOKEN` | luna-forms' internal API (forms, submissions) |
| `AUTH_SESSION_TTL` | a developer's session (`30m`; refresh tokens renew it) |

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

Source: https://github.com/shibisty/luna-kubs (the stack) · https://github.com/shibisty/luna-dashboard
