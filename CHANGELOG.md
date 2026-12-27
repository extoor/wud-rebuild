# Changelog

One entry per image release tag (`<wud-version>-sec[-r<n>]`, see upstream.env); the top one must match upstream.env
(checked by the checks workflow).

## 9.12.0-sec

2026-12-27

- WUD 9.12.0 (getwud/wud, commit 49de2a5) on node 26.15.1 / Alpine 3.25, as upstream (9.12.0 needs Node 26).
- SQLite through Node's own `node:sqlite`: no C++ build tools and no libstdc++ in the image any more.
- npm override `ws` dropped: upstream has the fixed 8.23.1.

## 9.11.0-sec

2026-12-20

- WUD 9.11.0 (getwud/wud, commit 26d2866), same build; upstream files unchanged. Alpine packages upgraded at build
  time (busybox CVE-2026-124747).
- Upstream change to check before deploying: label-defined cross-container `exec` hooks and `type=trigger` hooks of
  mutating triggers are blocked by default (`WUD_TRIGGER_DOCKER_<name>_ALLOWCROSSCONTAINERHOOKS=true` restores them).

## 9.10.1-sec

2026-12-12

- First build: WUD 9.10.1 (getwud/wud, commit 50ed6c0) on node 24.24.0 / Alpine 3.25 pinned by digest with
  `apk upgrade`; npm override `ws` ^8.23.0; npm, npx, corepack and yarn removed; runs as `node` (1000:1000).
  Upstream image 9.10.1: 38 HIGH / CRITICAL by trivy.
