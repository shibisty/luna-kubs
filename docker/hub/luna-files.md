# luna-files

A small drive for every application registered in luna-dashboard: folders and files, the bytes in S3-compatible storage (DigitalOcean Spaces) or on a disk volume, presigned uploads, public links through a CDN, versions and quotas.

## Run it

The image is a static Go binary on distroless (non-root, no shell), listening on `:8080`.
It needs PostgreSQL and the other Luna services; the whole stack is in Luna's
`docker-compose.yml` (github.com/shibisty/luna-kubs) and in its Kubernetes manifests (`k8s/`).

```sh
docker run --rm alexandershibisty/luna-files:latest migrate   # the database migrations, then
docker run -p 8080:8080 --env-file luna-files.env alexandershibisty/luna-files:latest
```

Commands: no argument — the server; `migrate` — pending migrations (an init
container in Kubernetes); `healthcheck` — the image's health check (`GET /healthz`).

## Environment

| Variable | |
| --- | --- |
| `DATABASE_DSN` | `postgres://files_service:…@postgres:5432/files_db?sslmode=require` |
| `LUNA_DASHBOARD_URL`, `LUNA_DASHBOARD_TOKEN` | luna-dashboard's internal API (API keys) |
| `FILES_STORAGE` | `disk` or `s3` |
| `FILES_DISK_ROOT`, `FILES_DISK_URL`, `FILES_DISK_SECRET` | disk: the folder (a volume), its public address, the links' signing key |
| `FILES_S3_ENDPOINT`, `FILES_S3_REGION`, `FILES_S3_BUCKET`, `FILES_S3_KEY`, `FILES_S3_SECRET` | s3: the bucket and its key |
| `FILES_PUBLIC_URL` | where public files are read (the CDN) |
| `FILES_QUOTA`, `FILES_KEEP_VERSIONS` | per application (`1GiB`, `10`) |
| `FILES_CDN_ENDPOINT_ID`, `FILES_DO_TOKEN` | purge DigitalOcean's CDN (optional) |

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

Source: https://github.com/shibisty/luna-kubs (the stack) · https://github.com/shibisty/luna-files
