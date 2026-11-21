# luna-nginx

Luna's edge: nginx terminating TLS in front of the services, a server per host
(dashboard, auth, pages, files, forms, webmail…), `/internal/` hidden on every host, the
client's address from the PROXY protocol of the load balancer.

## Run it

`startup.sh` renders `/etc/nginx/templates/*.conf.template` with the `*_HOST` variables
(`AUTH_HOST`, `DASHBOARD_HOST`, `PAGES_HOST`, `FILES_HOST`, `FORMS_HOST`, …; a template whose
host is not set is skipped), reloads nginx every 6 hours (renewed certificates) and starts it.
The certificate is mounted at `/etc/nginx/tls/tls.crt` and `tls.key` (cert-manager's Secret in
Kubernetes). In docker compose the sites come from `nginx/sites` instead.

```sh
docker run -p 80:80 -p 443:443 -e DASHBOARD_HOST=dashboard.example.com \
  -v ./templates:/etc/nginx/templates:ro -v ./tls:/etc/nginx/tls:ro alexandershibisty/luna-nginx:latest
```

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

Source: https://github.com/shibisty/luna-kubs (the stack) · https://github.com/shibisty/luna-kubs/tree/HEAD/nginx
