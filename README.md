# MailHog for TOS 7 · Docker application

TOS 7 Docker application package for [MailHog](https://github.com/mailhog/MailHog)
1.0.1 (package version `1.0.1-1`). App Center installs it through DockerEngine
and runs the upstream `mailhog/mailhog:v1.0.1` image.

## What it does

MailHog is an SMTP test inbox: it captures mail sent to it and shows the
messages in a web UI. It is intended for development and testing, not for
production mail delivery.

## Package

The submission archive contains exactly four files:

```text
mailhog_<arch>.tar.gz
├── config.ini
├── mailhog.lang
├── mailhog.svg
└── docker-compose.yml
```

- `application_type`: `docker`
- `compose_project`: `mailhog`
- `depend`: `["DockerEngine"]`
- Web UI: `x-app-meta.web` port `8025`, protocol `http`
- SMTP: host `1025` → container `1025`
- Web: host `8025` → container `8025`
- Container user: `1000:1000` (image user `mailhog`)

## Requirements

- TOS 7.1, x86_64 (`amd64`) or aarch64 (`arm64`)
- DockerEngine installed and enabled in App Center
- Host ports `1025` (SMTP) and `8025` (web) free

## Build

```bash
./build.sh x86_64
# -> dist/mailhog_x86_64.tar.gz

./build.sh aarch64
# -> dist/mailhog_aarch64.tar.gz
```

`build.sh` validates the four-file archive, `config.ini`, 26-locale lang, SVG
icon, and compose rules (fixed image tag, non-root user, healthcheck,
`x-app-meta`, no privileged/host network).

## Install

Docker applications are installed by App Center from the online package; the
local `/app/install/manual` path does not support Docker applications. For
local functional validation:

```bash
cd <package-dir>
docker compose up -d
```

Then open `http://<NAS-IP>:8025` for the inbox and send test mail to the NAS
on TCP `1025`.

## Lifecycle

- App Center manages compose pull/create/start and uninstall.
- Docker applications do **not** support in-place upgrade; uninstall and
  reinstall.
- MailHog keeps captured messages in memory; restarting or reinstalling the
  container loses them. There is no persistent data directory.

## Validation

- x86_64: direct Docker Compose deployment on TOS `7.1.0498-beta`
  (Docker `29.4.0`, Compose `5.1.2`); container healthy, web UI reachable,
  SMTP capture verified.
- aarch64: built and statically validated; no ARM hardware install was
  performed.

## Notes

- MailHog upstream's last release is 1.0.1 (2020); it is a stable but
  unmaintained test tool. Use only on a trusted network; no SMTP
  authentication or TLS.
- Upstream license: **MIT**. Keep `LICENSE` and publish any packaging changes.

## License

MIT. Upstream: <https://github.com/mailhog/MailHog>.
