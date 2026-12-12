[English](README.md) | **Українська** | [Русский](README.ru.md)

# wud-rebuild

<p>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/image.yml?query=branch%3Amain"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/image.yml/badge.svg?branch=main" alt="Image"></a>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/scan.yml"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/scan.yml/badge.svg" alt="Image scan (trivy)"></a>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/upstream.yml"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/upstream.yml/badge.svg" alt="Upstream release"></a>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/checks.yml?query=branch%3Amain"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/checks.yml/badge.svg?branch=main" alt="Checks"></a>
  <a href="https://github.com/extoor/wud-rebuild/pkgs/container/wud-rebuild"><img src="https://img.shields.io/badge/ghcr.io-extoor%2Fwud--rebuild-2496ed?logo=docker&logoColor=white" alt="ghcr.io/extoor/wud-rebuild"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT"></a>
</p>

[WUD (What's up Docker)](https://github.com/getwud/wud), зібраний з релізу апстриму: працює так само, але без відомих
HIGH / CRITICAL вразливостей образу апстриму і не від root. Це не форк: вихідний код завантажується під час збирання з
тегу релізу з [upstream.env](upstream.env), закріпленого на його коміті.

Образ: `ghcr.io/extoor/wud-rebuild:<версія-wud>-sec` (linux/amd64, linux/arm64); повторне збирання тієї ж версії WUD —
`-sec-r2` і так далі. Також `latest`, `sha-…` і `weekly-<дата>` (перезбирання щопонеділка з поточними пакетами
Alpine).

## Відмінності від образу апстриму

| | апстрим `getwud/wud` | цей образ |
|---|---|---|
| база | node:24-alpine на день релізу | поточний node:24 Alpine, закріплений за digest, `apk upgrade` |
| залежності npm | lock-файл апстриму | плюс overrides з [overrides.txt](overrides.txt) (виправлені версії) |
| npm, npx, corepack, yarn | в образі | видалені (запускається лише `node`) |
| користувач | root | `node` (1000:1000), `/store` належить йому |
| HIGH / CRITICAL (trivy) | 9.10.1: 38 | 0, перевіряється під час кожного збирання і щодня |

Стадії Dockerfile ті самі, що в апстриму; [upstream/Dockerfile](upstream/Dockerfile) — копія, з якої його зроблено, і
збирання зупиняється, якщо Dockerfile апстриму змінився, тож зміну там не пропустити.

## Docker Compose

Запускати лише на читання, без capabilities, а Docker API давати через фільтрувальний проксі, не через сокет:

```yaml
services:
  wud:
    image: ghcr.io/extoor/wud-rebuild:9.10.1-sec   # закріпити й digest: 9.10.1-sec@sha256:…
    environment:
      WUD_WATCHER_LOCAL_HOST: socket-proxy-wud
      WUD_WATCHER_LOCAL_PORT: "2375"
    read_only: true
    tmpfs:
      - /store:size=64m,uid=1000,gid=1000,mode=0700   # або том, щоб база зберігалася
      - /tmp:size=16m,uid=1000,gid=1000,mode=0700
    cap_drop: [ALL]
    security_opt: [no-new-privileges:true]
    mem_limit: 512m
    pids_limit: 256

  socket-proxy-wud:
    image: wollomatic/socket-proxy:1.14.0   # закріпити digest
    user: "65534:<gid файлу /var/run/docker.sock>"
    read_only: true
    cap_drop: [ALL]
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
    environment:
      SP_LISTENIP: 0.0.0.0
      SP_ALLOWFROM: wud
      SP_ALLOW_GET: '(/v1\.[0-9]+)?/(_ping|version|info|events|containers/json|containers/[A-Za-z0-9_.-]+/json|images/[A-Za-z0-9_.:@/-]+/json)'
```

Налаштування: [документація WUD](https://getwud.github.io/wud/); тут нічого не змінюється.

## Оновлення

- **Базовий образ і actions**: Dependabot; не мажорне оновлення workflow мерджить сам, коли тест зелений.
- **Пакети Alpine**: перезбирання щопонеділка (`latest`, `weekly-<дата>`).
- **Новий реліз WUD**: щоденна перевірка [upstream](.github/workflows/upstream.yml) стає червоною. Тоді:

  ```bash
  v=9.10.2
  git ls-remote --tags https://github.com/getwud/wud.git "$v^{}"   # коміт тегу
  # upstream.env: WUD_VERSION=$v, WUD_COMMIT=<коміт>, REVISION=1; CHANGELOG.md: "## $v-sec"
  ./fetch-upstream.sh          # зупиниться, якщо Dockerfile апстриму змінився: перенести, cp src/Dockerfile upstream/
  git commit -am "feat: wud $v" && git push
  ```

  Workflow образу перевіряє (trivy, запуск лише на читання) і публікує `$v-sec`. Рядки overrides.txt, які апстриму
  більше не потрібні, можна прибрати.
- **Та сама версія WUD, змінився Dockerfile або overrides**: підняти `REVISION` (тег `-sec-r<n>`) і додати запис у
  CHANGELOG.

## Перевірки

Кожне збирання: trivy (HIGH / CRITICAL — помилка), в образі немає пакетного менеджера, користувач 1000, запуск лише на
читання без capabilities, доки `/health` не відповість і health check не стане healthy. Щодня: trivy `latest`
(вкладка Security). Кожен push: gitleaks по всій історії, shellcheck, actionlint, CHANGELOG збігається з upstream.env.

Образи збирає лише GitHub Actions. Походження:
`gh attestation verify oci://ghcr.io/extoor/wud-rebuild:<тег> -R extoor/wud-rebuild`.

## Ліцензія

MIT ([LICENSE](LICENSE)); сам WUD: MIT, © його автори ([upstream/LICENSE](upstream/LICENSE)).
