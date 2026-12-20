# Security advisories in fcx-web dependencies

## Problem

`mix deps.get` (run by `zig build`) reports known vulnerabilities:

- `cowboy 2.13.0`: EEF-CVE-2026-8466 (HIGH, unbounded multipart header
  buffer), GHSA-w4f7-4cxr-rv3c (MEDIUM, request/response splitting),
  EEF-CVE-2026-65624 (MEDIUM, max_headers bypass).
- `cowlib 2.15.0`: EEF-CVE-2026-7790 (HIGH, chunk-size DoS),
  EEF-CVE-2026-43970 (HIGH, SPDY decompression bomb), EEF-CVE-2026-43968
  (MEDIUM, SSE CR injection), EEF-CVE-2026-43969 (LOW, cookie header injection).

The output was cut off, so other packages may be listed too. Run
`cd fcx-web && mix deps.get` and read the full report.

The Phoenix server listens on the LAN so a phone can reach it, so these
matter.

## Fix

- `mix hex.outdated`, then update `cowboy`/`cowlib` (through `plug_cowboy` or
  `bandit`, whichever fcx-web uses) to fixed versions.
- Also clean up the mix warnings: `xref: [exclude: ...]` in `mix.exs` is
  deprecated (use `elixirc_options: [no_warn_undefined: ...]`).
