# WUD (What's up Docker, github.com/getwud/wud) built from the upstream release in ./src (fetch-upstream.sh), with the
# same stages as upstream/Dockerfile and these changes, so the image has no known HIGH / CRITICAL vulnerability:
#   - every stage on the current node:24 Alpine, pinned by digest (Dependabot proposes updates);
#   - the app's npm dependencies get the overrides of overrides.txt (fixed versions upstream has not taken yet);
#   - the release stage upgrades all Alpine packages and drops npm, npx, corepack and yarn (only `node` runs there);
#   - it runs as the unprivileged user node (1000:1000), /store owned by it, so the root file system can be read-only.
# The build context is the repository root; the upstream sources are in ./src.

# App build stage
FROM docker.io/library/node:26.14.0-alpine3.25@sha256:454d0b047f8c94058fee4e5c4c05c6ff84eb61989321c334cbb6f343f295a9eb AS app-build
WORKDIR /home/node/app
RUN apk add --no-cache python3 make g++
COPY src/app/package*.json ./
COPY overrides.txt /tmp/overrides.txt
# overrides first (package.json + lock file), then the same clean install as upstream
RUN grep -vE '^[[:space:]]*(#|$)' /tmp/overrides.txt | while read -r pkg range; do \
        npm pkg set "overrides.$pkg=$range"; \
    done \
    && npm install --package-lock-only --ignore-scripts --no-audit --no-fund --no-update-notifier \
    && npm ci --include=dev --omit=optional --no-audit --no-fund --no-update-notifier \
    && mkdir /tmp/pkg && cp package.json package-lock.json /tmp/pkg/
COPY src/app/ ./
# the sources bring upstream's package*.json again: keep the ones with the overrides (they match node_modules)
RUN cp /tmp/pkg/package.json /tmp/pkg/package-lock.json ./ \
    && npm run build
RUN npm prune --omit=dev \
    && find node_modules -path 'node_modules/better-sqlite3' -prune -o \
        -type d \( \
            -name '__tests__' -o -name '__mocks__' -o -name 'test' -o -name 'tests' \
            -o -name 'example' -o -name 'examples' -o -name 'docs' \
            -o -name '.github' -o -name '.vscode' -o -name '.idea' \
            -o -name 'coverage' -o -name '@types' \
        \) -prune -exec rm -rf {} + \
    && find node_modules -path 'node_modules/better-sqlite3' -prune -o \
        -type f \( \
            -name '*.map' -o -name '*.d.ts' -o -name '*.d.mts' -o -name '*.d.cts' \
            -o -iname '*.md' -o -iname '*.markdown' -o -iname '*.mkd' \
            -o -name '*.tsbuildinfo' -o -name '.DS_Store' -o -name 'Thumbs.db' \
        \) -exec rm -f {} +

# UI build stage
FROM --platform=$BUILDPLATFORM docker.io/library/node:26.14.0-alpine3.25@sha256:454d0b047f8c94058fee4e5c4c05c6ff84eb61989321c334cbb6f343f295a9eb AS ui-build
WORKDIR /home/node/ui
COPY src/ui/package*.json ./
RUN npm ci --include=dev --omit=optional --no-audit --no-fund --no-update-notifier
COPY src/ui/ ./
RUN npm run build

# Release stage
FROM docker.io/library/node:26.14.0-alpine3.25@sha256:454d0b047f8c94058fee4e5c4c05c6ff84eb61989321c334cbb6f343f295a9eb AS release
WORKDIR /home/node/app

EXPOSE 3000
ARG WUD_VERSION=unknown
ENV WORKDIR=/home/node/app
ENV WUD_LOG_FORMAT=text
ENV WUD_VERSION=$WUD_VERSION

HEALTHCHECK --interval=30s --timeout=5s CMD \
    case "${WUD_SERVER_ENABLED:-true}" in [Tt][Rr][Uu][Ee]) ;; *) exit 0 ;; esac; \
    case "${WUD_SERVER_TLS_ENABLED:-false}" in \
        [Tt][Rr][Uu][Ee]) curl --fail --silent --show-error --insecure "https://localhost:${WUD_SERVER_PORT:-3000}/health" || exit 1 ;; \
        *) curl --fail --silent --show-error "http://localhost:${WUD_SERVER_PORT:-3000}/health" || exit 1 ;; \
    esac

RUN apk upgrade --no-cache \
    && apk add --no-cache tzdata openssl curl bash libstdc++ \
    && rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
        /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack \
        /usr/local/bin/yarn /usr/local/bin/yarnpkg /opt/yarn-* \
    && mkdir -p /store \
    && chown node:node /store

COPY --chmod=755 src/Docker.entrypoint.sh /usr/bin/entrypoint.sh

# Copy app runtime artifacts
COPY --from=app-build /home/node/app/node_modules ./node_modules
COPY --from=app-build /home/node/app/dist ./dist
COPY --from=app-build /home/node/app/package.json ./package.json
COPY --from=app-build /home/node/app/.pino-prettyrc.json ./.pino-prettyrc.json

# Copy UI build output
COPY --from=ui-build /home/node/ui/dist ./ui

USER 1000:1000
ENTRYPOINT ["/usr/bin/entrypoint.sh"]
CMD ["node", "dist/index"]
