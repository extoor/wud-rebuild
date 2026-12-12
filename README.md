**English** | [Українська](README.uk.md) | [Русский](README.ru.md)

# wud-rebuild

<p>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/image.yml?query=branch%3Amain"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/image.yml/badge.svg?branch=main" alt="Image"></a>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/scan.yml"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/scan.yml/badge.svg" alt="Image scan (trivy)"></a>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/upstream.yml"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/upstream.yml/badge.svg" alt="Upstream release"></a>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/checks.yml?query=branch%3Amain"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/checks.yml/badge.svg?branch=main" alt="Checks"></a>
  <a href="https://github.com/extoor/wud-rebuild/pkgs/container/wud-rebuild"><img src="https://img.shields.io/badge/ghcr.io-extoor%2Fwud--rebuild-2496ed?logo=docker&logoColor=white" alt="ghcr.io/extoor/wud-rebuild"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT"></a>
</p>

[WUD (What's up Docker)](https://github.com/getwud/wud) built from its upstream release, unchanged in function,
without the known HIGH / CRITICAL vulnerabilities of the upstream image, and running as a non-root user.
Not a fork: the sources are fetched at build time from the release tag in [upstream.env](upstream.env), pinned to its
commit.

Image: `ghcr.io/extoor/wud-rebuild:<wud-version>-sec` (linux/amd64, linux/arm64); a second build of the same WUD
version is `-sec-r2`, and so on. Also `latest`, `sha-…` and `weekly-<date>` (Monday rebuild with current Alpine
packages).

## What differs from the upstream image

| | upstream `getwud/wud` | this image |
|---|---|---|
| base | node:24-alpine of the release day | current node:24 Alpine, pinned by digest, `apk upgrade` |
| npm dependencies | upstream lock file | plus the overrides of [overrides.txt](overrides.txt) (fixed versions) |
| npm, npx, corepack, yarn | in the image | removed (only `node` runs) |
| user | root | `node` (1000:1000), `/store` owned by it |
| HIGH / CRITICAL (trivy) | 9.10.1: 38 | 0, checked on every build and daily |

The Dockerfile has the same stages as upstream's; [upstream/Dockerfile](upstream/Dockerfile) is the copy it was made
from, and the build stops when upstream's Dockerfile changes, so a change there is never missed.

## Docker Compose

Run it read-only, without capabilities, and give it the Docker API through a filtering proxy instead of the socket:

```yaml
services:
  wud:
    image: ghcr.io/extoor/wud-rebuild:9.10.1-sec   # pin the digest as well: 9.10.1-sec@sha256:…
    environment:
      WUD_WATCHER_LOCAL_HOST: socket-proxy-wud
      WUD_WATCHER_LOCAL_PORT: "2375"
    read_only: true
    tmpfs:
      - /store:size=64m,uid=1000,gid=1000,mode=0700   # or a volume, to keep the database
      - /tmp:size=16m,uid=1000,gid=1000,mode=0700
    cap_drop: [ALL]
    security_opt: [no-new-privileges:true]
    mem_limit: 512m
    pids_limit: 256

  socket-proxy-wud:
    image: wollomatic/socket-proxy:1.14.0   # pin the digest
    user: "65534:<gid of /var/run/docker.sock>"
    read_only: true
    cap_drop: [ALL]
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
    environment:
      SP_LISTENIP: 0.0.0.0
      SP_ALLOWFROM: wud
      SP_ALLOW_GET: '(/v1\.[0-9]+)?/(_ping|version|info|events|containers/json|containers/[A-Za-z0-9_.-]+/json|images/[A-Za-z0-9_.:@/-]+/json)'
```

Settings: the [WUD documentation](https://getwud.github.io/wud/); nothing changes here.

## Updates

- **Base image and actions**: Dependabot; a non-major update is merged by the workflow once the test is green.
- **Alpine packages**: the Monday rebuild (`latest`, `weekly-<date>`).
- **A new WUD release**: the daily [upstream](.github/workflows/upstream.yml) check turns red. Then:

  ```bash
  v=9.10.2
  git ls-remote --tags https://github.com/getwud/wud.git "$v^{}"   # commit of the tag
  # upstream.env: WUD_VERSION=$v, WUD_COMMIT=<commit>, REVISION=1; CHANGELOG.md: "## $v-sec"
  ./fetch-upstream.sh          # stops if upstream's Dockerfile changed: port the change, cp src/Dockerfile upstream/
  git commit -am "feat: wud $v" && git push
  ```

  The image workflow tests (trivy gate, read-only run) and publishes `$v-sec`. Lines of overrides.txt that upstream
  no longer needs can go.
- **Same WUD version, Dockerfile or overrides changed**: raise `REVISION` (tag `-sec-r<n>`) and add a CHANGELOG entry.

## Checks

Every build: trivy (HIGH / CRITICAL fails), no package manager in the image, user 1000, and a run read-only without
capabilities until `/health` answers and the health check is healthy. Daily: trivy of `latest` (Security tab).
Every push: gitleaks over the whole history, shellcheck, actionlint, CHANGELOG matches upstream.env.

Images are built only by GitHub Actions. Provenance:
`gh attestation verify oci://ghcr.io/extoor/wud-rebuild:<tag> -R extoor/wud-rebuild`.

## License

MIT ([LICENSE](LICENSE)); WUD itself: MIT, © its authors ([upstream/LICENSE](upstream/LICENSE)).
