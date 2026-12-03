## Rise Mode Linux Display 1.2.0

⚠️ **BREAKING: modo user removido** — system é o único modo de instalação (requer root). Test pre-release do ciclo 1.x.
⚠️ **BREAKING: user install mode removed** — system is the only install mode (requires root). Test pre-release of the 1.x cycle.

### Novidades / What's new (1.2.0)

- **`install.sh` com caminho único**: instala em `/usr/bin` + serviço systemd system; **requer root/sudo** (`curl ... | sudo bash -s --`); sem autostart `.desktop`, sem systemd user, sem duality user/system; a flag `--system` é aceita como no-op por compatibilidade / **`install.sh` with a single code path**: installs to `/usr/bin` + systemd system service; **requires root/sudo**; no `.desktop` autostart, no systemd user, no user/system duality; `--system` accepted as a no-op
- Por quê: elimina a duplicata de execução (dois daemons possíveis) e a classe de bugs user/system (lock dividido, XDG vs /tmp) / why: eliminates run duplication (two possible daemons) and the user/system bug class (split lock, XDG vs /tmp)
- **Lock do `--once`**: processos root usam `/run/rise-mode-lcd-0.test` (root-owned — nenhum usuário forja o lock); usuários usam `XDG_RUNTIME_DIR` / root processes use `/run/...` (root-owned lock); users use `XDG_RUNTIME_DIR`
- **Reverter para user mode?** `git checkout 1.1.1 -- install.sh` restaura o instalador antigo / to restore the old installer, check out `1.1.1`
- Documentação (READMEs EN/PT e wiki) atualizada: instalação system como único caminho, comandos com `sudo`, `systemctl` do sistema / docs updated: system as the only path, `sudo` commands

---

## Rise Mode Linux Display 1.1.1

**Test pre-release**: primeira release com **build attestations** — cada asset recebe um documento assinado pela identidade do CI (keyless, sem chaves). Nenhuma mudança de código; valide com:
**Test pre-release**: first release with **build attestations** — every asset gets a document signed by the CI identity (keyless, no keys). No code changes; validate with:

```bash
gh attestation verify rise-mode-lcd-x86_64 -R SrPivete/risemode-linux-display
```

Também nesta release: `SECURITY.md` (política de segurança) e dependabot para as GitHub Actions.

---

## Rise Mode Linux Display 1.1.0

**Primeira pre-release de teste do ciclo 1.x** — tudo antes da 2.0.0 sai como pre-release (otimizações, dispositivos, debug, pedidos). A 1.0.0 continua sendo a stable/latest.
**First test pre-release of the 1.x cycle** — everything before 2.0.0 ships as pre-release (optimizations, devices, debug, requests). 1.0.0 remains the stable/latest.

### Novidades / What's new (1.1.0)

- **Build aarch64 (ARM64) alpha**: binário estático novo no release; compilação validada no CI e start/`--probe` testados em ARM64 (Orange Pi 3B / RK3566). Ligar o display via ARM não é o foco — relatos de ARM são bem-vindos no template de compatibilidade / **aarch64 (ARM64) alpha build**: new static binary in the release; compilation validated in CI and start/`--probe` tested on ARM64 (Orange Pi 3B / RK3566). Driving the display from ARM is not the focus
- `install.sh` agora **detecta a arquitetura** (x86_64/aarch64) e baixa o binário certo; arquiteturas não suportadas falham com mensagem clara / the installer now **detects the architecture** and downloads the right binary; unsupported architectures fail with a clear message
- Assets do release **sem versão no nome** (`rise-mode-lcd_amd64.deb`, `rise-mode-lcd.x86_64.rpm`) — nomes estáveis por release / version-less asset names for stable per-release links
- **Assinatura minisign** do `SHA256SUMS` implementada no CI (dormante até `MINISIGN_SECKEY`/`MINISIGN_PUB`/`MINISIGN_PASSWORD` serem configurados como secrets) / minisign signing implemented in CI (dormant until the secrets are set)
- Issue template **"Compatibility report"** para coletar relatos de coolers, CPUs e arquiteturas / issue template to collect cooler, CPU and architecture reports

---

## Rise Mode Linux Display 1.0.0

**Primeira release estável.** Estado validado em hardware real e bare metal (Fedora 44 e Debian).
**First stable release.** State validated on real hardware and bare metal (Fedora 44 and Debian).

### Novidades / What's new (1.0.0)

- Marca como estável o estado da 0.3.4: **temperatura correta** (média dos `Core N` em Intel; `Tdie`/`Tccd`/`Tctl` em AMD), parser HID travado com o **descritor real de 27 bytes** do dispositivo (`out_len=11`, `out_id=0`), instalador endurecido (escritas atómicas, root gating, checksum fail-closed) / marks the 0.3.4 state as stable: correct temperature (average of `Core N` on Intel; `Tdie`/`Tccd`/`Tctl` on AMD), HID parser locked with the device's real 27-byte descriptor, hardened installer
- **Matriz de suporte** no README: Intel validado em bare metal (Xeon E5-2697A v4, stress de 90 s vs `sensors`/`btop` — daemon = média dos cores em todas as amostras); AMD suportado aguardando relatos; fallback para thermal zones; binário **x86_64** (ARM/aarch64 ainda não distribuído) / support matrix in the README: Intel validated on bare metal; AMD supported awaiting reports; thermal-zone fallback; **x86_64** binary (no ARM/aarch64 builds yet)
- CI: gcc `-Werror` + zig musl estático + `make test` + gate de versão nos 5 arquivos + smoke; releases com 6 assets e checksums verificados / CI with gcc `-Werror` + static musl zig + tests + 5-file version gate + smoke; releases with 6 verified assets
- Compatibilidade de coolers: **Husky Glacier 240 mm (HWT600PT) validado**; família Rise Mode Aura Ice esperada (mesmo hardware de display `0xAA88:0x8666`) — reporte seu modelo nas issues / cooler compatibility: Husky Glacier 240 validated; Rise Mode Aura Ice family expected — report your model
- Roadmap 1.0.x: assinatura de release (minisign), relatos AMD/ARM, mídias reais / 1.0.x roadmap: release signing, AMD/ARM reports, real media

---

## Rise Mode Linux Display 0.3.4

**Correção de temperatura reportada em teste real (bare metal Fedora/Debian).**
**Temperature fix reported by real-hardware testing (Fedora/Debian bare metal).**

### Novidades / What's new (0.3.4)

- **Correção importante**: o filtro de arquivos hwmon aceitava `temp*_crit`, `temp*_max` e `temp*_crit_alarm` como se fossem leituras de temperatura (armadilha do `sscanf`: o `%d` casa e o sufixo literal nunca é verificado). Nos Intel, a média dos núcleos somava os limites TjMax (93 °C) e high (83 °C), inflando o display em ~20 °C (ex.: 36 °C reais → 52–55 no painel) / **Major fix**: the hwmon file filter accepted `temp*_crit`, `temp*_max` and `temp*_crit_alarm` as if they were temperature readings (sscanf pitfall: `%d` matches, the literal suffix is never verified). On Intel the core average summed the TjMax (93 °C) and high (83 °C) limits, inflating the display by ~20 °C (e.g. 36 °C real → 52–55 on the panel)
- Novo helper `temp_input_index()` com testes que cobrem exatamente esse caso / new `temp_input_index()` helper with tests covering exactly that case
- `--probe` não imprime mais arquivos de limite como temperaturas (as linhas duplicadas por núcleo sumiram) / `--probe` no longer prints limit files as temperatures (per-core duplicate lines are gone)
- `parse_hid_desc()` exposto no `hid.h` e travado com o **descritor real de 27 bytes** do dispositivo, capturado em bare metal com `usbhid-dump` (`out_len=11`, `out_id=0`), + vetor sintético com Report ID / `parse_hid_desc()` exposed in `hid.h` and locked with the **real 27-byte descriptor** captured on bare metal via `usbhid-dump` (`out_len=11`, `out_id=0`), plus a synthetic Report-ID vector

---

## Rise Mode Linux Display 0.3.3

Robustez do instalador, testes com gcc e documentação de compatibilidade. Ainda pré-1.0.
Installer robustness, gcc builds and compatibility documentation. Still pre-1.0.

### Novidades / What's new (0.3.3)

- **Compatibilidade documentada**: testado no Husky Glacier 240 mm ARGB (HWT600PT); funciona com water coolers e air coolers da Rise Mode e da Husky que tenham o display numérico de temperatura da CPU / documented compatibility: tested on the Husky Glacier 240 mm ARGB (HWT600PT); works with Rise Mode and Husky coolers that have the numeric CPU temperature display
- CI: compila com **gcc `-Werror`** além do zig (musl estático) / CI now builds with gcc `-Werror` in addition to zig (static musl)
- `--probe` reescrito e endurecido: sem uso de memória não inicializada, sem `closedir(NULL)`, buffers dimensionados / probe rewritten and hardened
- `install.sh`: fallback de compilação baixa o código **da tag da versão**, não do `main` / source fallback downloads the code from the version tag, not `main`
- `install.sh`: modo `--system` exige root com erro claro; `systemctl` e `rm` com escopo/privileínio corretos / `--system` requires root with a clear error; systemctl and rm get the right scope
- `install.sh`: escritas de serviço, autostart e regra udev são atômicas (tmp + mv/install) / atomic writes for service, autostart and udev rule
- `install.sh`: verificação SHA256 é *fail-closed* quando o SUMS está disponível (sha256sum/openssl/shasum) / checksum is fail-closed when SHA256SUMS is available
- `install.sh`: `curl` com `--max-time` e `wget` com `--tries` (sem pendurar em download lento) / bounded downloads
- Lock de teste `--once` gravado **antes** do write e em `$XDG_RUNTIME_DIR` (0700) em vez de `/tmp` / test lock written before the report and moved to `$XDG_RUNTIME_DIR`
- `.deb`: `changelog.gz` gerado do `release_notes.md` da própria versão (não mais o antigo 0.1.1) / `.deb` ships a fresh changelog generated from release notes
- Testes: `make test` cobre os modos de report `11`/`auto`/`both` (contagem de bytes) / tests cover the `11`/`auto`/`both` report modes
- `actions/checkout` fixado por SHA no CI / actions pinned by SHA

---

## Rise Mode Linux Display 0.3.2

Correções do instalador, testes e endurecimento pós-0.3.1. Ainda pré-1.0.
Installer fixes, tests and hardening after 0.3.1. Still pre-1.0.

### Novidades / What's new (0.3.2)

- `install.sh`: o fallback de compilação volta a baixar e compilar todos os módulos de `src/` (a 0.3.0 dividiu o `main.c`) / source fallback downloads and compiles every `src/` module again
- `install.sh`: downloads usam a tag da versão (`releases/download/$VERSION`), porque 0.x é pre-release e não tem “latest” / downloads use the version tag because 0.x has no “latest”
- `install.sh`: `--once` renova o lock de 5 s; testes repetidos não são mais sobrescritos pelo daemon / `--once` refreshes the 5 s lock
- `src/`: `--probe` inicializa os dados do hidraw, a reconexão atualiza o report size e writes de 0 bytes não travam / probe init, reconnect report size, zero-write guard
- `--interval` abaixo de 1000 ms agora avisa que pode brigar com o latch de ~1 Hz do painel / sub-second intervals warn about the panel latch
- `--report both` documentado como 24 e, se falhar, descriptor / `both` documented as 24 then descriptor
- CI: gate de versão cobre `main.c`, `install.sh` e pacotes; `bash -n` e smoke `--help/--version/--probe` / CI version gate covers all version files
- Testes: `make test` cobre `display_next`, `parse_num`, `parse_report`, `is_cpu_hwmon`, `read_file/read_long` e `send_temp` / `make test` covers the pure helpers and report layout
- Empacotamento: o binário do `.deb` deixou de ser commitado e é gerado no build / the `.deb` binary is no longer committed

---

## Rise Mode Linux Display 0.3.1

Documentação do driver oficial e um diagnóstico de versão. Sem mudança de comportamento.
Official driver documentation and a version diagnostic. No behavior change.

### Novidades / What's new (0.3.1)

- `--version` / `-V` imprime a versão do binário (diagnóstico para issues e suporte) / `--version` / `-V` prints the binary version (diagnostics for issues and support)
- `docs/OFFICIAL-BEHAVIOR.md`: engenharia reversa do driver Windows oficial — timer de 1000 ms, pipe `tifPipe`, `SendTemp.exe`, relatório HID de 11 bytes e pacote R2.2 / reverse engineering of the official Windows driver — 1000 ms timer, `tifPipe`, `SendTemp.exe`, 11-byte HID report and R2.2 package
- README (EN/PT) e `docs/ARCHITECTURE.md` agora apontam para o comportamento oficial / README (EN/PT) and `docs/ARCHITECTURE.md` now link to the official behavior notes
- `INTERVAL_MS` documentado como 1000 ms, igual ao driver oficial / `INTERVAL_MS` documented as 1000 ms, matching the official driver

---

## Rise Mode Linux Display 0.3.0

Refactor estrutural e documentação — nenhuma mudança de comportamento.
Structural refactor and documentation — no behavior change.

### Novidades / What's new (0.3.0)

- C dividido em módulos com headers: `src/{main,util,hid,sensors,display}.c` — `main.c` só inicializa e orquestra / C split into headered modules — `main.c` only initializes and orchestrates
- `Makefile` novo e gate de compilação no CI a cada push / new `Makefile` and a CI compile gate on every push
- `README.md` agora em inglês (padrão internacional); português em `README.pt-BR.md` / README now in English; Portuguese in `README.pt-BR.md`
- Cabeçalhos sem emoji e `docs/ARCHITECTURE.md` com mapa de módulos, comportamento do painel e decisões / emoji-free headers and an architecture doc with module map, panel behavior and decisions
- Valide o comportamento idêntico na VM: `--probe`, `--temp N --once`, `--threshold`, `--heartbeat` / validate identical behavior on your VM

---

## Rise Mode Linux Display 0.2.14

Correção do "pisca brigando" — descoberta de hardware: o painel faz latch a ~1 Hz.
Fixes the "fighting blink" — hardware discovery: the panel latches at ~1 Hz.

### 🛠 Correções / Fixes (0.2.14)

- **Descoberta em hardware real**: o display faz latch interno a ~1 Hz — frames sub-segundo (0,125–0,5s) "brigam" com o refresh do próprio painel e viram um mix ilegível (88/11/0) / **Real-hardware discovery**: the display latches at ~1 Hz — sub-second frames fight the panel refresh and become an illegible mix
- Blinks voltam a alternar **1x por ciclo (1s)**, alinhados ao latch: E1 troca a cada 1s, E2 a cada 2s, E3 a cada 3s / blinks toggle once per loop cycle (1s), aligned with the latch: E1 every 1s, E2 every 2s, E3 every 3s
- `--threshold` e `--heartbeat` alternam temp↔0 a cada 1s / threshold and heartbeat alternate temp↔0 every 1s
- Mantido o contraste máximo `88↔11` (enviar 0 não apaga o fundo espelhado) / kept the max-contrast 88↔11

---

## Rise Mode Linux Display 0.2.13

Remoção da animação de boot / Boot animation removed.

### 🛠 Correções / Fixes (0.2.13)

- Animação de boot removida: o painel atualiza a ~1 Hz (cadência do daemon) e a animação atrasava o início e atrapalhava os testes — agora entra direto na temperatura / Boot animation removed: the panel refreshes at ~1 Hz (daemon cadence) and the animation delayed startup and got in the way of tests — it now shows the temperature right away

---

## Rise Mode Linux Display 0.2.12

Display mais legível: animação sem flicker e códigos de erro legíveis no fundo LED espelhado.
More readable display: flicker-free animation and error codes visible on the mirrored LED background.

### 🛠 Correções / Fixes (0.2.12)

- Animação de boot mais lenta (30 ms/passo) — o painel não acompanha atualizações a 12 ms e piscava / slower boot animation (30 ms/step) — the panel can't latch 12 ms updates
- **Erros E1/E2/E3 refeitos**: enviar `0` não apaga o display (fundo espelhado mostra `00` aceso) — agora alterna `88↔11` (contraste máximo de segmentos) codificado pelo **ritmo**: E1 lento, E3 médio, E2 rápido / **E1/E2/E3 reworked**: sending `0` doesn't blank the mirrored display (`00` stays lit) — now alternates `88↔11` (max segment contrast), rate-coded: E1 slow, E3 medium, E2 fast
- `--threshold` pisca de fato a 2 Hz e `--heartbeat` a 1 Hz (antes era 1 Hz) / threshold really blinks at 2 Hz, heartbeat at 1 Hz (was 1 Hz)
- Validado em hardware real (Debian VM + passthrough USB): pacote instala limpo, checksum `SHA256SUMS` OK, display responde 42/40/55 / validated on real hardware: clean install, checksum OK, display responds

---

## Rise Mode Linux Display 0.2.11

Higiene do CI / CI hygiene.

### 🛠 Correções / Fixes (0.2.11)

- `.deb` compilado com `--root-owner-group`: arquivos com dono `root:root` como manda o padrão Debian / `.deb` built with `--root-owner-group`: files owned by `root:root` as Debian requires
- `actions/checkout` v4 → v7: elimina o warning de deprecação do Node.js 20 no CI / removes the Node.js 20 deprecation warning on CI

---

## Rise Mode Linux Display 0.2.10

Correção do build do .rpm no CI / .rpm CI build fix.

### 🛠 Correções / Fixes (0.2.10)

- Spec RPM: caminhos literais (`/usr/lib/systemd/system`, `/usr/lib/udev/rules.d`) em vez de macros que o rpmbuild do Ubuntu não define / literal paths instead of macros Ubuntu's rpmbuild doesn't define
- CI: imprime o log do rpmbuild para diagnóstico em caso de falha / CI prints the rpmbuild log for failure diagnosis

---

## Rise Mode Linux Display 0.2.9

Documentação, empacotamento Fedora e integridade / Documentation, Fedora packaging and integrity.

### 🛠 Novidades / What's new (0.2.9)

- **Novo: pacote .rpm para Fedora/RHEL** gerado automaticamente no CI / **New: .rpm package for Fedora/RHEL** built automatically on CI
- Workflow publica `SHA256SUMS` com os checksums de todos os assets — o `install.sh` verifica a integridade do binário baixado / Workflow publishes `SHA256SUMS` with all asset checksums — `install.sh` verifies the downloaded binary
- README dividido: [Português](README.md) (principal) + [English](README.en.md) / README split: Portuguese (main) + English
- LICENSE com copyright real (antes era template com placeholders) / LICENSE with real copyright (was a template with placeholders)
- Documentação reorganizada, sem duplicação bilíngue intercalada / Documentation reorganized, no interleaved bilingual duplication

---

## Rise Mode Linux Display 0.2.8

Release de correções da auditoria de código (segurança e robustez).
Release with fixes from the code audit (security and robustness).

### 🛠 Correções / Fixes (0.2.8)

- `src/main.c`: parser do descritor HID usa aritmética sem sinal com clamp — descritores malformados não causam overflow / HID descriptor parser uses unsigned arithmetic with clamp — malformed descriptors can't overflow
- `src/main.c`: `--temp`, `--threshold` e `--interval` validam números estritamente; argumento inválido sai com erro em vez de virar 0 silenciosamente / strict numeric validation; invalid args error out instead of silently becoming 0
- `install.sh`: checksum verificado contra o asset `SHA256SUMS` da release (não mais fixo no script) — atualizações voltam a funcionar / checksum verified against the release `SHA256SUMS` asset (no longer hardcoded) — updates work again
- `install.sh`: download do binário usa `mktemp` (evita race/TOCTOU) e o código-fonte é validado antes de compilar / binary download uses `mktemp` (avoids TOCTOU) and source is validated before compiling
- `install.sh`: `raw.githubusercontent.com` primeiro; API do GitHub só como fallback (evita rate limit) / raw.githubusercontent first; GitHub API only as fallback (avoids rate limit)
- `packaging`: macro `%{SOURCE0}` corrigida no spec RPM; versões 0.2.8 em .deb/.rpm / `%{SOURCE0}` macro fixed in RPM spec; 0.2.8 versions

---

## Rise Mode Linux Display v0.1.1

Daemon Linux para mostrar temperatura da CPU no display 7-segmentos do water cooler **Rise Mode Aura Ice / Husky** via USB HID (VID:AA88 PID:8666).

Linux daemon to show CPU temperature on **Rise Mode Aura Ice / Husky** water cooler 7-segment display via USB HID (VID:AA88 PID:8666).

---

## 🌍 Idioma / Language

**Português:** Release notes abaixo em português.

**English:** Release notes below in English.

---

## ✨ Features / Recursos

- Lê temperatura CPU (Intel `coretemp`, AMD `k10temp`/`zenpower`) — **média dos cores** no Intel / Reads CPU temperature (Intel `coretemp`, AMD `k10temp`/`zenpower`) — **core average** on Intel
- Envia o report do descritor HID (11 bytes nesta unidade; `--report 24`/`both` para diagnosticar variantes), byte[1] = °C (0-99) / Sends descriptor HID report (11 bytes on this unit; `--report 24`/`both` to diagnose variants), byte[1] = °C (0-99)
- Binário estático **zero dependências** (musl libc, ~61 KB) / Static binary **zero dependencies** (musl libc, ~61 KB)
- **Dois modos de instalação**: user (`~/.local/bin` + systemd user) e system (`/usr/bin` + systemd system) / **Two installation modes**: user (`~/.local/bin` + systemd user) and system (`/usr/bin` + systemd system)
- Alertas visuais: `--threshold 80` (pisca 2Hz) + `--heartbeat` (pisca 1Hz watchdog) / Visual alerts: `--threshold 80` (blinks 2Hz) + `--heartbeat` (blinks 1Hz watchdog)
- Boot animation: velocímetro 00→99→00 / Boot animation: speedometer 00→99→00
- Erros no display: pisca `88` em padrões E1 (sensor), E2 (USB) e E3 (temp inválida) / Display errors: blinks `88` in patterns E1 (sensor), E2 (USB), E3 (invalid temp)

---

## 📦 Downloads

| Arquivo / File | Uso / Usage |
|----------------|-------------|
| `rise-mode-lcd-x86_64` | **Produção** (static, headless, 61 KB) / **Production** (static, headless, 61 KB) |
| `rise-mode-lcd-x86_64-debug` | Debug com símbolos (1.5 MB) / Debug with symbols (1.5 MB) |
| `install.sh` | Instalação 1-linha (binário + udev + systemd user/system) / 1-line installation (binary + udev + systemd user/system) |
| `rise-mode-lcd_0.1.1-1_amd64.deb` | Pacote Debian/Ubuntu — instala dependências, udev + systemd, inicia serviço / Debian/Ubuntu package — installs deps, udev + systemd, starts service |
| `rise-mode-lcd-0.1.1-1.x86_64.rpm` | Pacote Fedora/RHEL — instala dependências, udev + systemd, inicia serviço / Fedora/RHEL package — installs deps, udev + systemd, starts service |

---

## 🚀 Instalação Rápida / Quick Installation

```bash
# Modo user (padrão)
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash

# Modo system (recomendado bare metal)
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | sudo bash -s -- --system
```

```bash
# User mode (default)
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash

# System mode (recommended bare metal)
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | sudo bash -s -- --system
```

O instalador usa o binário da release; se o asset não existir, compila `src/main.c` automaticamente.
Para o menu interativo: baixe o `install.sh` e rode `bash install.sh`.

The installer uses release binary; if asset doesn't exist, compiles `src/main.c` automatically.
For interactive menu: download `install.sh` and run `bash install.sh`.

> **Teste manual:** o `--once` pausa o daemon por 5s; para garantir, pare antes (`systemctl --user stop rise-mode-lcd` ou `sudo systemctl stop rise-mode-lcd`). Se o display não mudar, teste `--report 11`, `--report 24` e `--report both`. Em VM sem `coretemp`/`k10temp`, o daemon pisca `88` (E1); use bare metal para a temperatura real.
> **Manual test:** `--once` pauses daemon for 5s; to be sure, stop before (`systemctl --user stop rise-mode-lcd` or `sudo systemctl stop rise-mode-lcd`). If display doesn't change, test `--report 11`, `--report 24` and `--report both`. On VM without `coretemp`/`k10temp`, daemon blinks `88` (E1); use bare metal for real temperature.

---

## 📦 Pacotes .deb e .rpm / .deb and .rpm Packages

### Debian/Ubuntu (.deb)

```bash
# Baixe o pacote .deb da release
curl -L https://github.com/SrPivete/risemode-linux-display/releases/download/0.1.1/rise-mode-lcd_0.1.1-1_amd64.deb -o rise-mode-lcd.deb

# Instale (instala dependências, configura udev + systemd, inicia o serviço)
sudo dpkg -i rise-mode-lcd.deb

# Se faltar dependência:
sudo apt-get install -f
```

### Fedora/RHEL (.rpm)

```bash
# Baixe o pacote .rpm da release
curl -L https://github.com/SrPivete/risemode-linux-display/releases/download/0.1.1/rise-mode-lcd-0.1.1-1.x86_64.rpm -o rise-mode-lcd.rpm

# Instale (instala dependências, configura udev + systemd, inicia o serviço)
sudo dnf install -y rise-mode-lcd.rpm
```

O que os pacotes fazem automaticamente:
- Instalam o binário em `/usr/bin/rise-mode-lcd-x86_64`
- Instalam a regra udev em `/etc/udev/rules.d/99-rise-mode-lcd.rules`
- Instalam o serviço systemd em `/etc/systemd/system/rise-mode-lcd.service`
- Habilitam e iniciam o serviço no boot
- Configuram acesso ao dispositivo USB sem root (via udev `TAG+="uaccess"`)

Após instalar, basta fazer logout/login (ou `sudo udevadm trigger`) para o display funcionar sem sudo.

---

## 🛠 Correções (v0.1.1)

- Pacotes .deb e .rpm para instalação via `dpkg -i` / `dnf -i`
- Dependências automáticas: systemd, udev
- Pós-instalação configura udev + systemd + inicia serviço
- Regra udev `TAG+="uaccess"` para acesso ao display sem root
- Binário reduzido para ~61 KB (remoção de funções de install do C)
- build-pkg.sh para gerar .deb e .rpm automaticamente
- Estrutura packaging/ com deb/ e rpm/ prontos para build

## 🛠 Correções (v0.1.0)

- Adiciona flag `--system` para instalação system-wide (`/usr/bin` + systemd system service)
- `have_systemd_system()` verifica systemd do sistema (não user session)
- `status` e `doctor` auto-detectam modo de instalação
- `install.sh` valida ELF antes de instalar, fallback compila se release indisponível
- **Hardening**: temp file race fix (O_EXCL, per-user), signal handling (SIGTERM/SIGINT), EINTR retry, SHA256 verify, build hardening flags (-fstack-protector-strong, _FORTIFY_SOURCE=2)
- Report ID handling: only sends report ID byte if device declares one
- Removido suporte AppImage (foco agora em .deb e .rpm)
- Documentação bilíngue (pt-BR e English)
- Créditos: OpenCode com modelos Free, morluto/rea para engenharia reversa do driver Windows

## 🛠 Correções (v0.0.2)

- Corrige a leitura de temperatura que podia descartar núcleos após um label ausente (`errno` não zerado no `strtol`).
- Prioriza o report de 11 bytes anunciado pelo descritor; `--report 24` e `--report both` testam a variante da engenharia reversa.
- `--device hidrawN` (sem `/dev/`) agora é aceito.
- Instalador mais enxuto: detecção por gerenciador de pacotes, `doctor` reutiliza o `--probe`, `enable` reutiliza o serviço systemd.
- Workflow publica os três assets automaticamente a cada tag.

## 🛠 Correções (v0.0.1)

- Lançamento inicial: daemon Linux para display Rise Mode Aura Ice/Husky
- Protocolo HID reversado (VID:AA88 PID:8666, byte[1]=temp 0-99°C)
- Leitura de temp CPU: Intel (média cores) / AMD (Tdie/Tccd > Tctl)
- Instalação via systemd user service + udev rule
- Binário estático C11 (musl), zero dependências runtime

---

## 🛠 Dependências para Compilar / Compile Dependencies

Apenas um compilador C. O instalador baixa `build-essential`/`gcc` se precisar compilar.
Just a C compiler. Installer downloads `build-essential`/`gcc` if needed.

**Ubuntu/Debian:** `sudo apt install build-essential`
**Fedora:** `sudo dnf install gcc glibc-devel`
**Arch:** `sudo pacman -S gcc`
**openSUSE:** `sudo zypper install gcc glibc-devel`

---

## 📋 Requisitos Runtime / Runtime Requirements

- Linux kernel 4.0+ com `hidraw` / Linux kernel 4.0+ with `hidraw`
- Módulos `coretemp` (Intel) ou `k10temp` (AMD) / Modules `coretemp` (Intel) or `k10temp` (AMD)
- Udev rule para acesso sem root (instalada pelo `install.sh` ou `--install`) / Udev rule for rootless access (installed by `install.sh` or `--install`)
- systemd (user ou system) / systemd (user or system)

---

## 📄 License

MIT
MIT

---

## 🙏 Créditos / Credits

- **Engenharia reversa**: REA (Reverse Engineering Analyzer) no repositório **morluto/rea** do GitHub, aplicado ao driver Windows "Rise Mode Temp CPU Driver R2.2".
- **Protocolo HID**: recuperado via análise estática/dinâmica do `SendTemp.exe` + `MainForm.Timer_Tick`.
- **Temperatura da CPU**: lógica Intel (média dos cores) / AMD (Tdie/Tccd > Tctl) sobre `hwmon`.
- **Desenvolvimento**: IA assistida (arquitetura, código, scripts) via **OpenCode** com **modelos Free** + **validação humana em hardware real**.
- **Hardware testado**: Rise Mode Aura Ice / Husky 7-seg (VID `0xAA88`, PID `0x8666`).

- **Reverse engineering**: REA (Reverse Engineering Analyzer) from GitHub repository **morluto/rea**, applied to Windows driver "Rise Mode Temp CPU Driver R2.2".
- **HID Protocol**: recovered via static/dynamic analysis of `SendTemp.exe` + `MainForm.Timer_Tick`.
- **CPU Temperature**: Intel logic (core average) / AMD (Tdie/Tccd > Tctl) on `hwmon`.
- **Development**: AI assisted (architecture, code, scripts) via **OpenCode** with **Free models** + **human validation on real hardware**.
- **Tested hardware**: Rise Mode Aura Ice / Husky 7-seg (VID `0xAA88`, PID `0x8666`).