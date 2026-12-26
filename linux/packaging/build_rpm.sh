#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUNDLE_DIR="$REPO_ROOT/build/linux/x64/release/bundle"
RPM_TOP="$REPO_ROOT/build/rpmbuild"
OUT_DIR="$REPO_ROOT/build/linux_packages"
VERSION="3.1.0"

rm -rf "$RPM_TOP" "$OUT_DIR"
mkdir -p "$RPM_TOP"/{BUILD,RPMS,SOURCES,SPECS,SRPMS,BUILDROOT} "$OUT_DIR"

cat > "$RPM_TOP/SPECS/my_arc.spec" <<EOF
%global _enable_debug_package 0
%global debug_package %{nil}
%global __os_install_post %{nil}
%define _binary_payload w2.xzdio

Name:           my-arc
Version:        ${VERSION}
Release:        1%{?dist}
Summary:        My Arc — Tasks, Habits, Notes, Calendar, Focus & Encrypted Journal
License:        Proprietary
URL:            https://github.com/raeesulabadien/my-arc
BuildArch:      x86_64
AutoReqProv:    no

%description
My Arc is a calm, offline-first personal productivity system with end-to-end
AES-256-GCM encrypted Google Drive sync, unified tasks & habits, rich Markdown
notes & web clipper, time-blocked calendar, focus timer, and private journal.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}/opt/my_arc
mkdir -p %{buildroot}/usr/bin
mkdir -p %{buildroot}/usr/share/applications
mkdir -p %{buildroot}/usr/share/icons/hicolor/256x256/apps

cp -a "${BUNDLE_DIR}/." %{buildroot}/opt/my_arc/
chmod 0755 %{buildroot}/opt/my_arc/my_arc

cat > %{buildroot}/usr/bin/my_arc <<'LAUNCHER'
#!/usr/bin/env bash
exec /opt/my_arc/my_arc "\$@"
LAUNCHER
chmod 0755 %{buildroot}/usr/bin/my_arc

cp "${REPO_ROOT}/linux/packaging/my_arc.png" %{buildroot}/usr/share/icons/hicolor/256x256/apps/my_arc.png
cp "${REPO_ROOT}/linux/packaging/my_arc.desktop" %{buildroot}/usr/share/applications/my_arc.desktop

%post
update-desktop-database /usr/share/applications >/dev/null 2>&1 || :
gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || :

%postun
update-desktop-database /usr/share/applications >/dev/null 2>&1 || :
gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || :

%files
/opt/my_arc
/usr/bin/my_arc
/usr/share/applications/my_arc.desktop
/usr/share/icons/hicolor/256x256/apps/my_arc.png
EOF

rpmbuild --define "_topdir $RPM_TOP" -bb "$RPM_TOP/SPECS/my_arc.spec"
cp "$RPM_TOP"/RPMS/x86_64/*.rpm "$OUT_DIR/My-Arc-Fedora-x86_64.rpm"

# Also assemble a portable tarball with 1-step user-level install.sh
PORTABLE_STAGE="$OUT_DIR/My-Arc-Linux-x64"
mkdir -p "$PORTABLE_STAGE/bundle"
cp -a "$BUNDLE_DIR/." "$PORTABLE_STAGE/bundle/"
cp "$REPO_ROOT/linux/packaging/my_arc.png" "$PORTABLE_STAGE/my_arc.png"
cp "$REPO_ROOT/linux/packaging/my_arc.desktop" "$PORTABLE_STAGE/my_arc.desktop"
cp "$REPO_ROOT/linux/install_fedora.sh" "$PORTABLE_STAGE/install.sh"
chmod +x "$PORTABLE_STAGE/install.sh"
tar -C "$OUT_DIR" -czf "$OUT_DIR/My-Arc-Linux-x64.tar.gz" "My-Arc-Linux-x64"

echo "Built Fedora RPM: $OUT_DIR/My-Arc-Fedora-x86_64.rpm"
echo "Built Linux Tarball: $OUT_DIR/My-Arc-Linux-x64.tar.gz"
