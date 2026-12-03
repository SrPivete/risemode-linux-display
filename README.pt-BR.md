# risemode-linux-display

[![Release](https://img.shields.io/github/v/release/SrPivete/risemode-linux-display?label=release)](https://github.com/SrPivete/risemode-linux-display/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/SrPivete/risemode-linux-display/build.yml?branch=main)](https://github.com/SrPivete/risemode-linux-display/actions/workflows/build.yml)
[![License: MIT](https://img.shields.io/badge/Licen%C3%A7a-MIT-green.svg)](LICENSE)
![Plataforma](https://img.shields.io/badge/plataforma-Linux-blue)

Daemon Linux que mostra a **temperatura da CPU** no display 7-segmentos do water cooler **Rise Mode Aura Ice / Husky** via USB HID.

**Idiomas:** Português (este arquivo) | [English](README.md)

**Documentação:** [Wiki](https://github.com/SrPivete/risemode-linux-display/wiki) | [Comportamento oficial](docs/OFFICIAL-BEHAVIOR.md) | [Arquitetura](docs/ARCHITECTURE.md)

> **Estável:** a **1.0.0 é a primeira release estável**, validada em hardware real (Husky Glacier 240 / Xeon E5-2697A v4 em bare metal). As releases 0.x anteriores continuam disponíveis na [página de releases](https://github.com/SrPivete/risemode-linux-display/releases) como pre-releases.

## Sobre

Este projeto nasceu da **engenharia reversa** do software oficial Windows ("Rise Mode Temp CPU Driver R2.2") usando o **REA (Reverse Engineering Analyzer)** do repositório [morluto/rea](https://github.com/morluto/rea). O protocolo veio do driver original; arquitetura e código foram desenvolvidos com IA assistida ([OpenCode](https://opencode.ai) com modelos Free) e **validados em hardware real**.

Detalhes de timing e do pacote recuperados do driver original estão em [`docs/OFFICIAL-BEHAVIOR.md`](docs/OFFICIAL-BEHAVIOR.md).

## Recursos

- **Temperatura real da CPU**: Intel usa a média dos `Core N` (`coretemp`); AMD usa `Tdie`/`Tccd`, com `Tctl` como fallback (`k10temp`/`zenpower`)
- **Protocolo HID**: envia o report do descritor (11 bytes nesta unidade, byte 1 = temperatura); `--report 24`/`both` para diagnosticar variantes — dispositivo `0xAA88:0x8666` (0-99 °C)
- **Zero dependências em runtime**: binário C11 estático (musl), sem GTK, sem tray
- **Dois modos de instalação**: user (`~/.local/bin` + systemd user) e system (`/usr/bin` + systemd system)
- **Alertas visuais**: `--threshold 80` e `--heartbeat` piscam alternando temp e 0 a cada 1s
- **Erros no display**: alterna `88` e `11` (contraste máximo; o painel faz latch a ~1 Hz) com ritmo por erro — E1 troca a cada 1s (sensor ausente), E2 a cada 2s (USB ausente), E3 a cada 3s (temperatura inválida); o código exato sai no `--probe`/journal

## CPUs e sistemas suportados

| Família de CPU | Fonte do sensor | Status |
|---|---|---|
| **Intel** (`coretemp`) | Média dos canais `Core N` (fallback: `Package id 0`) | **Validado em bare metal** — Xeon E5-2697A v4, stress de 90 s em todas as threads comparado com `sensors`/`btop`: daemon = média dos cores em todas as amostras |
| **AMD** (`k10temp`, `zenpower`) | `Tdie` → `Tccd` (chiplet mais quente) → `Tctl` | **Suportado no código, aguardando relatos da comunidade** |
| Outros / VMs | Zonas de `/sys/class/thermal` (`x86_pkg_temp`) | Caminho de fallback (VMs geralmente não têm sensor real de CPU — use `--temp`) |
| ARM64 (`aarch64`) | depende do hardware (não há `coretemp`/`k10temp` em ARM) | **Build alpha disponível** — binário compila e inicia em Linux ARM64 (start/probe testado no Orange Pi 3B / RK3566); ligar o display via ARM não é o foco do projeto |

**Sistema**: Linux x86_64 (estável; `.deb`, `.rpm` ou avulso) e um **binário alpha aarch64 (ARM64)**. Testadores de ARM: abram um [relato de compatibilidade](https://github.com/SrPivete/risemode-linux-display/issues/new/choose).

## Hardware e compatibilidade

Desenvolvido e **testado em hardware real** com o **Husky Glacier 240 mm ARGB (HWT600PT)** — a unidade abaixo, com o display numérico de temperatura da CPU no bloco da bomba:

<p align="center">
  <img src="docs/media/husky-glacier-240.jpg" alt="Husky Glacier 240 mm ARGB com o display de temperatura mostrando 35 °C" width="420">
  <br><sub>Foto: página do produto (Kabum).</sub>
</p>

**A história:** a unidade veio com o software da própria **Husky**, que não funcionava direito; a comunidade indicava o driver da **Rise Mode** como o que funcionava — e foi nele que este projeto se baseou (engenharia reversa). Na prática, **Rise Mode e Husky usam o mesmo hardware de display** (USB HID `0xAA88:0x8666`), então este daemon **funciona em qualquer water cooler ou air cooler das duas marcas que tenha o display numérico de temperatura da CPU** — por exemplo, a família Rise Mode Aura Ice listada na [página oficial de suporte](https://risemode.com/suporte) (RM-WAI-01-ARGB até RM-WAIB-04-ARGB).

> Apenas o Husky Glacier 240 mm (HWT600PT) é validado de ponta a ponta. Se outro modelo funcionar (ou não) para você, abra uma issue para mantermos esta lista honesta.

Referências: [Husky Glacier 240 mm HWT600PT — Kabum](https://www.kabum.com.br/produto/593863/water-cooler-husky-glacier-iluminacao-argb-240mm-amd-e-intel-preto-hwt600pt) · [Rise Mode — suporte e downloads](https://risemode.com/suporte)

## Estrutura do projeto

```
src/
  main.c      — parsing de CLI, probe e loop do daemon (só orquestração)
  hid.c/.h    — descoberta do dispositivo, parser de descritor HID, escrita de reports
  sensors.c/.h— temperatura da CPU (hwmon + fallback thermal zone)
  display.c/.h— política de pisca contra o latch de ~1 Hz do painel
  util.c/.h   — logging e helpers de arquivo sysfs
install.sh    — instalador universal (arquivo único de propósito: curl | bash)
packaging/    — payloads dos pacotes .deb e .rpm
docs/         — notas de arquitetura e análise do driver oficial
```

## Instalação

### Modo User (padrão) — `~/.local/bin` + systemd user

```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash
```

### Modo System (recomendado para servidores/bare metal) — `/usr/bin` + systemd system

```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | sudo bash -s -- --system
```

> O `raw.githubusercontent.com` pode ter cache de alguns minutos. Para a versão mais recente imediata, use `git clone` (abaixo).

### Clonando o repositório

```bash
git clone https://github.com/SrPivete/risemode-linux-display
cd risemode-linux-display
sudo ./install.sh install --system   # modo system
./install.sh install                 # modo user
```

### Menu interativo

```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh -o install.sh
bash install.sh
```

O menu permite instalar, atualizar, desinstalar, diagnosticar, testar a temperatura e ligar/desligar o auto-start.

### Pacotes .deb e .rpm

#### Debian/Ubuntu (.deb)

```bash
curl -L https://github.com/SrPivete/risemode-linux-display/releases/download/1.0.0/rise-mode-lcd_1.0.0-1_amd64.deb -o rise-mode-lcd.deb
sudo dpkg -i rise-mode-lcd.deb
sudo apt-get install -f   # se faltar dependência
```

#### Fedora/RHEL (.rpm)

```bash
curl -L https://github.com/SrPivete/risemode-linux-display/releases/download/1.0.0/rise-mode-lcd-1.0.0-1.x86_64.rpm -o rise-mode-lcd.rpm
sudo dnf install -y rise-mode-lcd.rpm
```

Os pacotes instalam o binário em `/usr/bin/rise-mode-lcd-x86_64`, a regra udev e o serviço systemd, e iniciam tudo automaticamente. Após instalar, faça logout/login (ou `sudo udevadm trigger`) para o display funcionar sem sudo.

> **VM x bare metal:** o passthrough USB permite testar o display na VM com `--temp`, mas a VM normalmente não expõe `coretemp`/`k10temp` (o `--probe` mostra só `AC`). Para a temperatura real, use bare metal.

## Uso

```bash
# Teste rápido (valor fixo 42°C) — pare o daemon antes, ele sobrescreve a cada 1s
systemctl --user stop rise-mode-lcd
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once
systemctl --user start rise-mode-lcd

# Diagnóstico de sensores e hidraw
~/.local/bin/rise-mode-lcd-x86_64 --probe

# Se o display não mudar, teste o tamanho do report com o daemon parado
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once --report 11
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once --report 24
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once --report both

# Daemon com alerta térmico + watchdog
~/.local/bin/rise-mode-lcd-x86_64 --threshold 80 --heartbeat

# Intervalo customizado (2000 ms; abaixo de 1000 pode brigar com o latch) / forçar um hidraw específico
~/.local/bin/rise-mode-lcd-x86_64 --interval 2000
~/.local/bin/rise-mode-lcd-x86_64 --device hidraw3
```

### Flags disponíveis

| Flag | Descrição |
|------|-----------|
| `--once` | Envia um relatório e sai |
| `--probe` | Lista sensores hwmon e interfaces hidraw |
| `--temp N` | Temperatura fixa 0-99 (teste/VM) |
| `--threshold N` | Pisca quando a CPU estiver em N°C ou mais |
| `--heartbeat` | Pisca como watchdog |
| `--interval MS` | Intervalo de atualização (padrão 1000 ms; abaixo de 1000 pode brigar com o latch de ~1 Hz do painel) |
| `--device NAME` | Força um hidraw (ex.: `hidraw1`, sem `/dev/`) |
| `--report MODE` | `auto` (padrão), `11` (descritor), `24` ou `both` (`24` e, se falhar, o descritor) — diagnóstico do protocolo |
| `-V, --version` | Mostra a versão |
| `-h, --help` | Ajuda |

> O display mostra **0-99 °C**; valores fora da faixa são limitados. O "C" do painel é fixo e não é controlado pelo software.

### Verificando os downloads

Todo release traz um `SHA256SUMS` com os checksums de todos os assets:

```bash
sha256sum -c <(grep -E 'deb|rpm|x86_64$' SHA256SUMS)
```

Os assets também são **attestados pelo GitHub Actions** (provenance de build assinada pela identidade do CI — sem chaves para gerenciar, nada a perder). Para confirmar que um artefato foi construído pelo workflow deste repositório:

```bash
gh attestation verify rise-mode-lcd-x86_64 -R SrPivete/risemode-linux-display
```

## Gerenciamento via `install.sh`

```bash
./install.sh install         # instala tudo (modo user)
./install.sh install --system  # instala tudo (modo system, /usr/bin)
./install.sh update          # atualiza o binário e reinicia o serviço
./install.sh uninstall       # remove binário, udev, serviço e autostart
./install.sh doctor          # diagnóstico completo
./install.sh enable          # liga o auto-start
./install.sh disable         # desliga o auto-start
./install.sh status          # mostra o estado atual (auto-detecta modo)
./install.sh test 42         # envia 42°C uma vez
```

Adicione `--system` a qualquer comando para operar no modo system. Sem argumentos e em um terminal, abre o menu interativo.

## Diagnóstico (`doctor`)

Verifica: binário instalado, dispositivo USB `AA88:8666`, interface `/dev/hidraw*` e permissões, sensores da CPU (`coretemp`/`k10temp`/`zenpower`), regra udev, serviço systemd/autostart, e envio de teste a 42°C.

## Requisitos

- Linux com suporte a `hidraw` (kernel 4.x+)
- `coretemp` (Intel) ou `k10temp` (AMD) carregado
- systemd (user ou system)
- Regra udev instalada para acessar o dispositivo sem root
- `usbutils` opcional (comando `lsusb`) para diagnóstico

## Problemas conhecidos

| Problema | Solução |
|----------|---------|
| `device not found` | Feche o app da Rise Mode no Windows antes do passthrough da VM. Confira `lsusb` e `ls /dev/hidraw*` |
| `Permission denied` | Rode o instalador e faça logout/login para aplicar a regra udev; para testar na hora, use `sudo ... --once` |
| `no CPU temperature sensor found` | `sudo modprobe coretemp` (Intel) ou `sudo modprobe k10temp` (AMD). Em VM use `--temp` só para testar o display |
| Display pisca 88/11 devagar | Sem sensor de CPU (VM), o daemon pisca E1 de propósito. O `--once` pausa o daemon por 5s; para testes fixos, pare o serviço |
| `--probe` mostra `desc=11` | É o tamanho do descritor HID desta unidade e o modo padrão de envio (`auto` cai para 24 se o kernel recusar) |
| Display não muda | Rode `--probe`; se houver dois nós hidraw, force com `--device`. Teste `--report 11`, `24` e `both` com o daemon parado |
| OpenRGB conflita | Feche o OpenRGB ou configure-o para ignorar o dispositivo |
| Serviço antigo com `--tray` | Rode `./install.sh install` novamente; o instalador reescreve a unit |

## Compilação local

```bash
make            # requer um compilador C
make test       # testes unitários dos helpers puros
./build.sh      # mesmos fontes, tenta link estático (musl/glibc)
```

Ambos compilam `src/*.c` com `-Wall -Wextra -Werror -fstack-protector-strong -D_FORTIFY_SOURCE=2`; `make test` cobre a política do display, os parsers e o layout do report. Compilação manual:

```bash
cc -std=c11 -O2 -static -o rise-mode-lcd src/*.c
```

## Licença

MIT — veja [LICENSE](LICENSE).

## Créditos

- **Engenharia reversa**: [REA (Reverse Engineering Analyzer)](https://github.com/morluto/rea), aplicado ao driver Windows "Rise Mode Temp CPU Driver R2.2"
- **Protocolo HID**: recuperado via análise estática/dinâmica do `SendTemp.exe` + `MainForm.Timer_Tick`
- **Desenvolvimento**: IA assistida via [OpenCode](https://opencode.ai) com modelos Free + validação humana em hardware real
- **Hardware testado**: Husky Glacier 240 mm ARGB (HWT600PT) — display USB HID `0xAA88:0x8666`, compartilhado pelos coolers Rise Mode / Husky com display numérico

