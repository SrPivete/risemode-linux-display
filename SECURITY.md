# Security Policy

## Reporting a vulnerability

For anything sensitive, use GitHub **Private vulnerability reporting**
(Security tab → "Report a vulnerability") — it keeps the report private
until a fix is released.

Non-sensitive questions and hardware reports can go to regular issues.

## Scope notes

- The daemon runs as an unprivileged user and only writes to the hidraw device.
- No network access, no runtime dependencies (static musl binary, C11).
- `install.sh` downloads assets from GitHub releases and verifies them against `SHA256SUMS`; each release is also attested by GitHub Actions (verify with `gh attestation verify <file> -R SrPivete/risemode-linux-display`).

## Supported versions

Only the latest stable tag receives security fixes (currently **1.0.0**).
The 1.x pre-releases are test builds; verify with the matching release assets.

---

**PT-BR:** para vulnerabilidades sensíveis, use o **Private vulnerability reporting**
(aba Security → "Report a vulnerability"). Perguntas não sensíveis podem ir para issues normais.
