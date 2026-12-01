# risemode-linux-display

Daemon Linux para mostrar a temperatura da CPU no display 7-segmentos do water cooler **Rise Mode Aura Ice / Husky** via USB HID.

> **Origem:** este projeto nasceu da **engenharia reversa** do software oficial Windows ("Rise Mode Temp CPU Driver R2.2") usando **REA (Reverse Engineering Analyzer)**. O protocolo veio do driver original da Rise Mode; arquitetura e código foram desenvolvidos com IA e **validados em hardware real** por um humano.

![Display funcionando](docs/demo.gif)
*Placeholder para GIF do display funcionando — 42°C no cooler*

![Boot animation](docs/boot.gif)
*Placeholder para GIF da animação de boot (00→99→00)*

---

## ✨ Features

- **Temperatura real da CPU**: Intel usa a média dos `Core N` (`coretemp`); AMD usa `Tdie`/`Tccd`, com `Tctl` como fallback (`k10temp`/`zenpower`).
- **Protocolo HID**: envia o report do descritor HID (11 bytes nesta unidade, byte 1 = temperatura) e tem `--report 24`/`both` para testar variantes; dispositivo `0xAA88:0x8666` (0-99 °C).
- **Zero dependências em runtime**: binário C11 estático (musl), sem GTK, sem tray, sem AppImage.
- **Dois modos de instalação**:
  - **User mode** (padrão): `~/.local/bin`, systemd user service, autostart .desktop
  - **System mode** (`--system`): `/usr/bin`, systemd **system service** (multi-user.target)
- **Alertas visuais**: `--threshold 80` pisca quando a CPU passa do limite; `--heartbeat` pisca 1 Hz como watchdog.
- **Animação de boot**: velocímetro 00→99→00 ao iniciar.
- **Erros visuais**: display pisca `88` em padrões E1/E2/E3 (sensor ausente, USB ausente, temperatura inválida).
- **Instalação em 1 comando**, com instalação automática do compilador e fallback que compila o código-fonte se a release ainda não existir.

---

## 🚀 Instalação

### Modo User (padrão) — `~/.local/bin` + systemd user

```bash
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | bash
```

### Modo System (recomendado para servidores/bare metal) — `/usr/bin` + systemd system

```bash
# Requer sudo
curl -sSL https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/install.sh | sudo bash -s -- --system
```

> **Nota:** o `raw.githubusercontent.com` pode ter cache de alguns minutos. Se a versão não for a mais recente, use o método com `git clone`:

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

> **VM x bare metal:** o passthrough USB permite testar o display na VM com `--temp`, mas a VM normalmente não expõe `coretemp`/`k10temp` (o `--probe` mostra só `AC`). Para ler a temperatura real da CPU, use **bare metal**.

---

## 📦 Release v1.0.2

| Asset | Descrição |
|-------|-----------|
| `rise-mode-lcd-x86_64` | **Produção** — estático, headless, ~68 KB |
| `rise-mode-lcd-x86_64-debug` | Debug — símbolos, ~1.6 MB |
| `install.sh` | Instalador universal (Debian/Ubuntu/Fedora/Arch/openSUSE) |

---

## 🎮 Uso

```bash
# Teste rápido (valor fixo 42°C)
# Pare o daemon antes (ele sobrescreve a cada 1s)
# Modo user:
systemctl --user stop rise-mode-lcd
~/.local/bin/rise-mode-lcd-x86_64 --temp 42 --once
systemctl --user start rise-mode-lcd

# Modo system:
sudo systemctl stop rise-mode-lcd
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once
sudo systemctl start rise-mode-lcd

# Diagnóstico de sensores e hidraw
/usr/bin/rise-mode-lcd-x86_64 --probe

# Se o display não mudar, teste o tamanho do report com o daemon parado
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once --report 11
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once --report 24
/usr/bin/rise-mode-lcd-x86_64 --temp 42 --once --report both

# Daemon com alerta térmico + watchdog
/usr/bin/rise-mode-lcd-x86_64 --threshold 80 --heartbeat

# Intervalo customizado (500 ms)
/usr/bin/rise-mode-lcd-x86_64 --interval 500

# Forçar um hidraw específico (sem /dev/)
/usr/bin/rise-mode-lcd-x86_64 --device hidraw3
```

### Flags disponíveis

| Flag | Descrição |
|------|-----------|
| `--once` | Envia um relatório e sai |
| `--probe` | Lista sensores hwmon e interfaces hidraw |
| `--temp N` | Temperatura fixa 0-99 (teste/VM) |
| `--threshold N` | Pisca quando a CPU estiver em N°C ou mais |
| `--heartbeat` | Pisca 1 Hz (watchdog visual) |
| `--interval MS` | Intervalo de atualização (padrão 1000 ms) |
| `--device NAME` | Força um hidraw (ex.: `hidraw1`, sem `/dev/`) |
| `--report MODE` | `auto` (padrão), `11` (descritor), `24` ou `both` — diagnóstico do protocolo |
| `--install` | Instala apenas udev + autostart (sem systemd) |
| `--uninstall` | Remove udev + autostart |
| `-h, --help` | Ajuda |

> O display mostra **0-99 °C**; valores fora da faixa são limitados. O "C" do painel é fixo e não é controlado pelo software.

---

## ⚙️ Gerenciamento via `install.sh`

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

Adicione `--system` a qualquer comando para operar no modo system:
```bash
./install.sh status --system
./install.sh doctor --system
./install.sh update --system
./install.sh uninstall --system
```

Sem argumentos e em um terminal, abre o menu interativo.

---

## 🩺 Diagnóstico (`doctor`)

```bash
./install.sh doctor
# ou modo system:
./install.sh doctor --system
```

Verifica:
- binário instalado e executável;
- dispositivo USB `AA88:8666`;
- interface `/dev/hidraw*` correspondente e permissão de acesso;
- driver e sensores da CPU (`coretemp` / `k10temp` / `zenpower`);
- regra udev, serviço systemd e autostart;
- envio de teste a 42°C.

---

## 📋 Requisitos

- Linux com suporte a `hidraw` (kernel 4.x+);
- `coretemp` (Intel) ou `k10temp` (AMD) carregado;
- systemd (user ou system);
- regra udev instalada para acessar o dispositivo sem root;
- `usbutils` opcional (comando `lsusb`) para diagnóstico.

---

## 🐛 Problemas conhecidos

| Problema | Solução |
|----------|---------|
| `device not found` | Feche o app da Rise Mode no Windows antes do passthrough da VM. Confira `lsusb` e `ls /dev/hidraw*` |
| `Permission denied` | Rode o instalador e faça logout/login para aplicar a regra udev; para testar na hora, use `sudo ... --once` |
| `no CPU temperature sensor found` | `sudo modprobe coretemp` (Intel) ou `sudo modprobe k10temp` (AMD). Em VM use `--temp` só para testar o display |
| Display fica em 0 | O daemon reescreve a cada 1s. O `--once` pausa o daemon por 5s; se ainda ficar, pare o serviço (`systemctl --user stop rise-mode-lcd` ou `sudo systemctl stop rise-mode-lcd`). Em VM sem sensor, o daemon pisca `88` de propósito (E1) |
| `--probe` mostra `out=11` | É o tamanho do descritor HID desta unidade e o modo padrão de envio (`envio=auto` usa 11 e cai para 24 se o kernel recusar). Teste `--report 24` e `--report both` com o daemon parado |
| Display não muda | Rode `--probe`; se houver dois nós hidraw, force com `--device`. Pare o daemon e teste `--report 11`, `--report 24` e `--report both` |
| Fedora não mostra sensor | `sudo modprobe coretemp` (Intel) ou `k10temp` (AMD); confira `cat /sys/class/hwmon/hwmon*/name` |
| OpenRGB conflita | Feche o OpenRGB ou configure-o para ignorar o dispositivo |
| `linha 1: Not: comando não encontrado` | Instalador antigo baixou a página 404 da release. Use o `install.sh` atual, que valida o ELF e compila se preciso |
| Serviço antigo com `--tray` | Rode `./install.sh install` novamente; o instalador reescreve a unit |

---

## 🔧 Compilação local

```bash
./build.sh
```

Gera:
- `dist/rise-mode-lcd-x86_64` (release)
- `dist/rise-mode-lcd-x86_64-debug` (debug)

O script tenta link estático e cai para dinâmico se o sistema não tiver `libc.a`. Compilação manual:

```bash
cc -std=c11 -O2 -static -o rise-mode-lcd src/main.c
```

Não há dependência de GTK, AppIndicator ou FUSE.

---

## 📸 Placeholders para evidências

> **Adicionar após os testes:**

```
![Display 42°C](docs/42c.jpg)
![Boot animation](docs/boot.gif)
![Threshold alert](docs/threshold.gif)
![Doctor output](docs/doctor.png)
```

---

## 📄 License

MIT — veja [LICENSE](LICENSE).

---

## 🙏 Créditos

- **Engenharia reversa**: REA (Reverse Engineering Analyzer) no driver Windows "Rise Mode Temp CPU Driver R2.2".
- **Protocolo HID**: recuperado via análise estática/dinâmica do `SendTemp.exe` + `MainForm.Timer_Tick`.
- **Temperatura da CPU**: lógica Intel (média dos cores) / AMD (Tdie/Tccd > Tctl) sobre `hwmon`.
- **Desenvolvimento**: IA assistida (arquitetura, código, scripts) + **validação humana em hardware real**.
- **Hardware testado**: Rise Mode Aura Ice / Husky 7-seg (VID `0xAA88`, PID `0x8666`).