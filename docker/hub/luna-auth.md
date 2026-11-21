# luna-auth

Registration and login of the end users of applications registered in luna-dashboard: passwords, sessions and refresh tokens (JWT), password reset by mail, user data per application. An application calls it with its API key.

## Run it

The image is a static Go binary on distroless (non-root, no shell), listening on `:8080`.
It needs PostgreSQL and the other Luna services; the whole stack is in Luna's
`docker-compose.yml` (github.com/shibisty/luna-kubs) and in its Kubernetes manifests (`k8s/`).

```sh
docker run --rm alexandershibisty/luna-auth:latest migrate   # the database migrations, then
docker run -p 8080:8080 --env-file luna-auth.env alexandershibisty/luna-auth:latest
```

Commands: no argument — the server; `migrate` — pending migrations (an init
container in Kubernetes); `healthcheck` — the image's health check (`GET /healthz`).

## Environment

| Variable | |
| --- | --- |
| `DATABASE_DSN` | `postgres://auth_service:…@postgres:5432/auth_db?sslmode=require` |
| `AUTH_JWT_SECRET` | the tokens' signing key (`luna-cli key:generate`) |
| `LUNA_DASHBOARD_URL`, `LUNA_DASHBOARD_TOKEN` | luna-dashboard's internal API (API keys) |
| `MAIL_HOST`, `MAIL_PORT`, `MAIL_USERNAME`, `MAIL_PASSWORD`, `MAIL_FROM` | SMTP for the password reset mail |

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

Source: https://github.com/shibisty/luna-kubs (the stack) · https://github.com/shibisty/luna-auth
