Name:           rise-mode-lcd
Version:        0.2.9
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
mkdir -p %{buildroot}%{_bindir}
mkdir -p %{buildroot}%{_unitdir}
mkdir -p %{buildroot}%{_udevrulesdir}

install -m 0755 %{SOURCE0} %{buildroot}%{_bindir}/rise-mode-lcd-x86_64

install -m 0644 -D %{SOURCE1} %{buildroot}%{_unitdir}/rise-mode-lcd.service

install -m 0644 -D %{SOURCE2} %{buildroot}%{_udevrulesdir}/99-rise-mode-lcd.rules

%post
systemctl daemon-reload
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
%{_bindir}/rise-mode-lcd-x86_64
%{_unitdir}/rise-mode-lcd.service
%{_udevrulesdir}/99-rise-mode-lcd.rules

%changelog
* Tue Dec 01 2026 SrPivete <pivete@users.noreply.github.com> - 0.1.1-1
- Initial RPM package
