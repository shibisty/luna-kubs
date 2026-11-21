# luna-mail

Luna's mail server: postfix (SMTP on 25, submission on 587) and dovecot (IMAPS on 993) under
supervisord, one mailbox domain, certificates from Let's Encrypt. Luna's services send through
it (luna-auth's password reset mail), and webmail (roundcube) reads from it.

## Run it

```sh
docker run -d -p 25:25 -p 587:587 -p 993:993 -h mail.example.com \
  -e MAIL_DOMAIN=example.com -e MAIL_USERNAME=noreply -e MAIL_PASSWORD=… \
  -v maildata:/var/mail/vhosts -v /etc/letsencrypt:/etc/letsencrypt:ro alexandershibisty/luna-mail:latest
```

Outgoing mail needs port 25 open at the host (many clouds block it) and a reverse DNS record.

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

Source: https://github.com/shibisty/luna-kubs (the stack) · https://github.com/shibisty/luna-kubs/tree/HEAD/mail
