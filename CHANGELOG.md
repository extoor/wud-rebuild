# Changelog

One entry per image release tag (`<wud-version>-sec[-r<n>]`, see upstream.env); the top one must match upstream.env
(checked by the checks workflow).

## 9.10.1-sec

2026-12-12

- First build: WUD 9.10.1 (getwud/wud, commit 50ed6c0) on node 24.24.0 / Alpine 3.25 pinned by digest with
  `apk upgrade`; npm override `ws` ^8.23.0; npm, npx, corepack and yarn removed; runs as `node` (1000:1000).
  Upstream image 9.10.1: 38 HIGH / CRITICAL by trivy.
