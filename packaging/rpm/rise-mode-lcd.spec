Name:           rise-mode-lcd
Version:        1.2.0
Release:        1%{?dist}
Summary:        CPU temperature on Rise Mode Aura Ice 7-segment display
License:        MIT
URL:            https://github.com/SrPivete/risemode-linux-display
Source0:        rise-mode-lcd-x86_64
Source1:        rise-mode-lcd.service
Source2:        99-rise-mode-lcd.rules
BuildArch:      x86_64

Requires:       systemd, udev

%description
Daemon Linux para mostrar a temperatura da CPU no display 7-segmentos
do water cooler Rise Mode Aura Ice / Husky via USB HID (VID:AA88 PID:8666).

Linux daemon to show CPU temperature on the Rise Mode Aura Ice / Husky
water cooler 7-segment display via USB HID.

%prep
echo "Using prebuilt binaries and config files"

%build
echo "Binaries already built"

%install
mkdir -p %{buildroot}/usr/bin
mkdir -p %{buildroot}/usr/lib/systemd/system
mkdir -p %{buildroot}/usr/lib/udev/rules.d

install -m 0755 %{SOURCE0} %{buildroot}/usr/bin/rise-mode-lcd-x86_64
install -m 0644 %{SOURCE1} %{buildroot}/usr/lib/systemd/system/rise-mode-lcd.service
install -m 0644 %{SOURCE2} %{buildroot}/usr/lib/udev/rules.d/99-rise-mode-lcd.rules

%post
systemctl daemon-reload 2>/dev/null || true
systemctl enable rise-mode-lcd.service 2>/dev/null || true
systemctl restart rise-mode-lcd.service 2>/dev/null || true
udevadm control --reload-rules 2>/dev/null || true
udevadm trigger --subsystem-match=hidraw 2>/dev/null || true

%preun
systemctl stop rise-mode-lcd.service 2>/dev/null || true
systemctl disable rise-mode-lcd.service 2>/dev/null || true

%postun
systemctl daemon-reload 2>/dev/null || true
udevadm control --reload-rules 2>/dev/null || true

%files
/usr/bin/rise-mode-lcd-x86_64
/usr/lib/systemd/system/rise-mode-lcd.service
/usr/lib/udev/rules.d/99-rise-mode-lcd.rules

%changelog
* Thu Dec 03 2026 SrPivete <pivete@users.noreply.github.com> - 1.2.0-1
- BREAKING: user install mode removed; system is the only mode (requires root)
- install.sh: single code path, no autostart fallback, --system accepted as no-op
- Test lock for root moved to /run (sudo --once and root daemon share the same path)

* Thu Dec 03 2026 SrPivete <pivete@users.noreply.github.com> - 1.1.1-1
- First release with build attestations (keyless, GitHub-signed)
- Security policy, private vulnerability reporting, dependabot for actions

* Wed Dec 03 2026 SrPivete <pivete@users.noreply.github.com> - 1.1.0-1
- aarch64 (ARM64) alpha build; arch-aware installer
- Version-less release asset names; minisign CI step (dormant)
- Compatibility report issue template

* Wed Dec 02 2026 SrPivete <pivete@users.noreply.github.com> - 1.0.0-1
- First stable release: sensor fix from 0.3.4 validated on bare metal
- Support matrix in the README (Intel validated; AMD awaiting reports)
- Locked HID parser with the real device descriptor; hardened installer

* Wed Dec 02 2026 SrPivete <pivete@users.noreply.github.com> - 0.3.4-1
- Fix hwmon file filter: temp*_crit/_max/_crit_alarm no longer counted as
  temperatures (display showed ~20 C above the real value on Intel)
- Probe no longer prints limit files as temperatures
- parse_hid_desc exposed and locked with the real 27-byte device descriptor

* Wed Dec 02 2026 SrPivete <pivete@users.noreply.github.com> - 0.3.3-1
- gcc build with -Werror added to CI; probe rewritten and hardened
- installer: source fallback pinned to the release tag, atomic config writes
- installer: --system requires root; checksum verification is fail-closed
- --once marks the test lock before writing; lock moved to XDG_RUNTIME_DIR
- .deb ships a fresh changelog generated from release_notes.md

* Wed Dec 02 2026 SrPivete <pivete@users.noreply.github.com> - 0.3.2-1
- Installer fallback downloads all src/ modules again
- Downloads use the version tag (0.x is a pre-release)
- --once refreshes the 5 s lock; --probe initializes hidraw data
- --report both documented as 24 then descriptor
- CI version gate covers main.c, install.sh and packaging
- Add make test for display/util/hid helpers
- Stop committing the .deb binary

* Tue Dec 01 2026 SrPivete <pivete@users.noreply.github.com> - 0.1.1-1
- Initial RPM package
