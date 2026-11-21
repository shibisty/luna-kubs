# luna-pages

A small CMS for every application registered in luna-dashboard: the site made in the editor (GrapesJS, grapesjs-site-pages and grapesjs-storage), published and rendered through an API (`/v1/render`): pages, layouts, linked components, data templates and data records, languages, SEO, forms and the theme.

## Run it

The image is a static Go binary on distroless (non-root, no shell), listening on `:8080`.
It needs PostgreSQL and the other Luna services; the whole stack is in Luna's
`docker-compose.yml` (github.com/shibisty/luna-kubs) and in its Kubernetes manifests (`k8s/`).

```sh
docker run --rm alexandershibisty/luna-pages:latest migrate   # the database migrations, then
docker run -p 8080:8080 --env-file luna-pages.env alexandershibisty/luna-pages:latest
```

Commands: no argument — the server; `migrate` — pending migrations (an init
container in Kubernetes); `healthcheck` — the image's health check (`GET /healthz`).

## Environment

| Variable | |
| --- | --- |
| `DATABASE_DSN` | `postgres://pages_service:…@postgres:5432/pages_db?sslmode=require` |
| `LUNA_DASHBOARD_URL`, `LUNA_DASHBOARD_TOKEN` | luna-dashboard's internal API (API keys) |
| `PAGES_FORMS_URL` | luna-forms' public address: published forms post there |
| `PAGES_DARKREADER_SRC` | Dark Reader's script for the sites' theme (optional) |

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

Source: https://github.com/shibisty/luna-kubs (the stack) · https://github.com/shibisty/luna-pages
