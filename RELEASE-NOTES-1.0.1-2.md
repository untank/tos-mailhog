# MailHog 1.0.1-2 for TOS 7

TOS 7 Docker application package (four files) for [MailHog](https://github.com/mailhog/MailHog).

Documentation revision: expanded the app-center descriptions with SMTP capture,
web UI, API and forwarding details, rewrote the important notes, and updated
the publisher to `Lesmor`. The upstream image and features are unchanged.

## Assets

| Architecture | File | SHA-256 |
|---|---|---|
| x86_64 | `mailhog_x86_64.tar.gz` | `5d2923a3f2c6f12365a26a0a335a70e7a61c77161ccad65867bd9c6d4c34f854` |
| aarch64 | `mailhog_aarch64.tar.gz` | `8a58fc51c014925256e5d29d2bfd749e11576ad99da99e95449c8bc5e7013d5e` |

## Details

- Upstream image: `mailhog/mailhog:v1.0.1` (`linux/amd64`, `linux/arm64`)
- `application_type`: `docker`; `compose_project`: `mailhog`; `depend`: `["DockerEngine"]`
- Web UI: host `8025` → container `8025`; SMTP: host `1025` → container `1025`
- Container user: `1000:1000` (non-root)
- No persistent data: messages are kept in memory and are cleared on restart.

## Validation

- x86_64: TOS 7.1.0498-beta, App Center 1.1.0012. Direct `docker compose`
  validation with the package above: cold start and restart both healthy, web
  UI HTTP 200, process running as UID 1000, and an SMTP probe was captured by
  the web API.
- aarch64: build and static validation only; no ARM hardware was available.

## License

Upstream MailHog is licensed under **MIT**. Source:
<https://github.com/mailhog/MailHog>. This package distributes only the TOS
integration files and does not modify the upstream application.
