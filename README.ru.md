[English](README.md) | [Українська](README.uk.md) | **Русский**

# wud-rebuild

<p>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/image.yml?query=branch%3Amain"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/image.yml/badge.svg?branch=main" alt="Image"></a>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/scan.yml"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/scan.yml/badge.svg" alt="Image scan (trivy)"></a>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/upstream.yml"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/upstream.yml/badge.svg" alt="Upstream release"></a>
  <a href="https://github.com/extoor/wud-rebuild/actions/workflows/checks.yml?query=branch%3Amain"><img src="https://github.com/extoor/wud-rebuild/actions/workflows/checks.yml/badge.svg?branch=main" alt="Checks"></a>
  <a href="https://github.com/extoor/wud-rebuild/pkgs/container/wud-rebuild"><img src="https://img.shields.io/badge/ghcr.io-extoor%2Fwud--rebuild-2496ed?logo=docker&logoColor=white" alt="ghcr.io/extoor/wud-rebuild"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT"></a>
</p>

[WUD (What's up Docker)](https://github.com/getwud/wud), собранный из релиза апстрима: работает так же, но без
известных HIGH / CRITICAL уязвимостей образа апстрима и не от root. Это не форк: исходники скачиваются при сборке с
тега релиза из [upstream.env](upstream.env), закреплённого на его коммите.

Образ: `ghcr.io/extoor/wud-rebuild:<версия-wud>-sec` (linux/amd64, linux/arm64); повторная сборка той же версии WUD —
`-sec-r2` и так далее. Также `latest`, `sha-…` и `weekly-<дата>` (пересборка по понедельникам с текущими пакетами
Alpine).

## Отличия от образа апстрима

| | апстрим `getwud/wud` | этот образ |
|---|---|---|
| база | node:24-alpine на день релиза | текущий node:24 Alpine, закреплён по digest, `apk upgrade` |
| зависимости npm | lock-файл апстрима | плюс overrides из [overrides.txt](overrides.txt) (исправленные версии) |
| npm, npx, corepack, yarn | в образе | удалены (запускается только `node`) |
| пользователь | root | `node` (1000:1000), `/store` принадлежит ему |
| HIGH / CRITICAL (trivy) | 9.10.1: 38 | 0, проверяется при каждой сборке и ежедневно |

Стадии Dockerfile те же, что у апстрима; [upstream/Dockerfile](upstream/Dockerfile) — копия, с которой он сделан, и
сборка останавливается, если Dockerfile апстрима изменился, так что изменение там не пропустить.

## Docker Compose

Запускать только на чтение, без capabilities, а Docker API давать через фильтрующий прокси, не через сокет:

```yaml
services:
  wud:
    image: ghcr.io/extoor/wud-rebuild:9.10.1-sec   # закрепить и digest: 9.10.1-sec@sha256:…
    environment:
      WUD_WATCHER_LOCAL_HOST: socket-proxy-wud
      WUD_WATCHER_LOCAL_PORT: "2375"
    read_only: true
    tmpfs:
      - /store:size=64m,uid=1000,gid=1000,mode=0700   # или том, чтобы база сохранялась
      - /tmp:size=16m,uid=1000,gid=1000,mode=0700
    cap_drop: [ALL]
    security_opt: [no-new-privileges:true]
    mem_limit: 512m
    pids_limit: 256

  socket-proxy-wud:
    image: wollomatic/socket-proxy:1.14.0   # закрепить digest
    user: "65534:<gid файла /var/run/docker.sock>"
    read_only: true
    cap_drop: [ALL]
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
    environment:
      SP_LISTENIP: 0.0.0.0
      SP_ALLOWFROM: wud
      SP_ALLOW_GET: '(/v1\.[0-9]+)?/(_ping|version|info|events|containers/json|containers/[A-Za-z0-9_.-]+/json|images/[A-Za-z0-9_.:@/-]+/json)'
```

Настройки: [документация WUD](https://getwud.github.io/wud/); здесь ничего не меняется.

## Обновления

- **Базовый образ и actions**: Dependabot; не мажорное обновление workflow мержит сам, когда тест зелёный.
- **Пакеты Alpine**: пересборка по понедельникам (`latest`, `weekly-<дата>`).
- **Новый релиз WUD**: ежедневная проверка [upstream](.github/workflows/upstream.yml) становится красной. Тогда:

  ```bash
  v=9.10.2
  git ls-remote --tags https://github.com/getwud/wud.git "$v^{}"   # коммит тега
  # upstream.env: WUD_VERSION=$v, WUD_COMMIT=<коммит>, REVISION=1; CHANGELOG.md: "## $v-sec"
  ./fetch-upstream.sh          # остановится, если Dockerfile апстрима изменился: перенести, cp src/Dockerfile upstream/
  git commit -am "feat: wud $v" && git push
  ```

  Workflow образа проверяет (trivy, запуск только на чтение) и публикует `$v-sec`. Строки overrides.txt, которые
  апстриму больше не нужны, можно убрать.
- **Та же версия WUD, изменился Dockerfile или overrides**: поднять `REVISION` (тег `-sec-r<n>`) и добавить запись в
  CHANGELOG.

## Проверки

Каждая сборка: trivy (HIGH / CRITICAL — ошибка), в образе нет пакетного менеджера, пользователь 1000, запуск только на
чтение без capabilities, пока `/health` не ответит и health check не станет healthy. Ежедневно: trivy `latest`
(вкладка Security). Каждый push: gitleaks по всей истории, shellcheck, actionlint, CHANGELOG совпадает с upstream.env.

Образы собирает только GitHub Actions. Происхождение:
`gh attestation verify oci://ghcr.io/extoor/wud-rebuild:<тег> -R extoor/wud-rebuild`.

## Лицензия

MIT ([LICENSE](LICENSE)); сам WUD: MIT, © его авторы ([upstream/LICENSE](upstream/LICENSE)).
