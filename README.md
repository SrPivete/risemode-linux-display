# rise-mode-lcd

Manda a temperatura da CPU para o display do water cooler Rise Mode Aura Ice
(LCD HUSKY de 3 dígitos) no Linux, com um ícone na bandeja. Binário C, sem
dashboard e sem Electron.

Inspirado no MhiagosControl, mas só com o essencial: o visor mostra a
temperatura e a bandeja mostra o estado.

## Como funciona

O driver Windows "Rise Mode Temp CPU Driver R2.2" grava um relatório HID de
24 bytes no dispositivo `0xaa88:0x8666`:

| byte | valor |
|------|-------|
| 0 | report number 0 |
| 1 | temperatura da CPU em °C |
| 2..6 | GPU, cargas e placa-mãe (não usados aqui) |
| 7..23 | zero |

O LCD só mostra o byte 1. Este programa lê a maior temperatura da CPU em
`/sys/class/hwmon` (`coretemp` no Intel, `k10temp`/`zenpower` no AMD) e repete
o relatório a cada segundo.

## Teste rápido (sem compilar)

O binário estático `dist/rise-mode-lcd-x86_64` é headless (sem tray), não
precisa de GTK nem de AppImage, e serve para testar o protocolo. Copie para a
VM/máquina Linux e rode:

```sh
chmod +x rise-mode-lcd-x86_64
sudo ./rise-mode-lcd-x86_64 --probe
sudo ./rise-mode-lcd-x86_64 --once
```

Se o display mudar, o protocolo está certo. Em VM o sensor da CPU muitas
vezes não existe; para testar só o display use um valor fixo:

```sh
sudo ./rise-mode-lcd-x86_64 --temp 42 --once
```

## Compilar

Dependências do tray (Debian/Ubuntu):

```sh
sudo apt install build-essential pkg-config libayatana-appindicator3-dev
```

Fedora: `sudo dnf install gcc pkgconf-pkg-config libappindicator-gtk3-devel`
Arch: `sudo pacman -S base-devel libayatana-appindicator`

```sh
./build.sh
```

O script compila com tray se achar o appindicator; senão compila só o modo
headless. Ele roda o `--selftest` e monta o `AppDir/`. Para gerar o AppImage,
instale o `appimagetool` e rode o comando que o script imprime:

```sh
ARCH=x86_64 appimagetool AppDir rise-mode-lcd-x86_64.AppImage
```

O AppImage leva as bibliotecas do appindicator; o GTK3 vem do sistema (está
presente em qualquer desktop Linux). Se ele reclamar de `libfuse.so.2`,
instale `libfuse2` (Ubuntu/Debian) ou rode com
`--appimage-extract-and-run`.

## Instalar

```sh
./rise-mode-lcd --install
# ou, pelo AppImage:
./rise-mode-lcd-x86_64.AppImage --install
```

Copia o binário (ou o AppImage, quando executado de um) para `~/.local/bin`,
instala a regra udev `/etc/udev/rules.d/99-rise-mode-lcd.rules` (via `pkexec`)
e cria o autostart `~/.config/autostart/rise-mode-lcd.desktop`. Na próxima
sessão o tray sobe sozinho. O comando exato para rodar agora aparece no final
do `--install`; normalmente é:

```sh
~/.local/bin/rise-mode-lcd --tray
# ou, se instalou pelo AppImage:
~/.local/bin/rise-mode-lcd.AppImage --tray
```

Remover: `~/.local/bin/rise-mode-lcd --uninstall`.

## Uso

```
rise-mode-lcd                 # tray; se não houver display, roda headless
rise-mode-lcd --tray          # exige display
rise-mode-lcd --headless      # sem tray (daemon)
rise-mode-lcd --interval 500  # 500 ms
rise-mode-lcd --temp 42       # valor fixo, útil em VM
rise-mode-lcd --device /dev/hidraw3
rise-mode-lcd --report-size 24
```

No menu do tray: temperatura atual, dispositivo e **Sair**.

## Problemas

- `device aa88:8666 not found`: o USB não chegou na VM ou o kernel não criou o
  hidraw. Confira `lsusb` e `ls /sys/class/hidraw`. Feche o app da Rise Mode no
  Windows antes do passthrough. QEMU:
  `-device usb-host,vendorid=0xaa88,productid=0x8666`; VirtualBox: filtro USB
  `AA88:8666`.
- `Permission denied`: rode `--install` ou teste com `sudo`.
- `no CPU temperature sensor found`: carregue o módulo
  (`sudo modprobe coretemp` ou `sudo modprobe k10temp`). Em VM use `--temp`.
- O tray não aparece no GNOME: instale a extensão AppIndicator
  (`gnome-shell-extension-appindicator`; no Ubuntu já vem) ou use
  `--headless`.
- Display não muda: rode `--probe` e confira se o nó escolhido tem
  `output=24`. Se houver dois nós, force o outro com `--device`.
- OpenRGB: se ele abrir o mesmo hidraw para controlar o ARGB, pode haver
  disputa. Feche o OpenRGB ou configure-o para ignorar o dispositivo.

## Limites

- Só a temperatura da CPU é enviada; os bytes de GPU/RAM/placa ficam zero.
- Não controla RGB e não tem dashboard.
- O relatório de 24 bytes foi copiado do driver Windows; se o firmware mudar,
  use `--report-size` para testar outro tamanho.
