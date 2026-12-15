#!/bin/sh -e
# ==============================================================================
# AuralisOS Overlay Generator: genapkovl-auralis.sh
# Phase 1 to 5: Custom Ultra-Low-Memory Linux Distribution (<95MB Idle RAM)
# Target Architecture: x86_64, OpenRC, musl, eudev, zram-init, Android Binder
# Desktop Environment: "Liquid Glass" Wayland (Wayfire + auralis-shell + auralis-taskmgr)
# Multi-World Subsystem: auralis-router & auralis-reaper (Windows, Android, Linux, macOS)
# Modular Hydration: auralis-store GUI & auralis-hydrate SquashFS Subsystem Extension
# Bare-Metal & Loopback: auralis-hwdetect, iwd/dhcpcd, ntfsloop Windows Co-Existence
# ==============================================================================

HOSTNAME="${1:-auralis}"

CLEANUP=
cleanup() {
    [ -n "$CLEANUP" ] && rm -rf "$CLEANUP"
}
trap cleanup EXIT INT TERM

# Resolve workspace directory
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_ROOT="$SCRIPT_DIR"
if [ ! -d "$WORKSPACE_ROOT/src" ] && [ -d "/workspace/src" ]; then
    WORKSPACE_ROOT="/workspace"
fi

# Create temporary staging root
TMP="$(mktemp -d /tmp/genapkovl-auralis.XXXXXX)"
CLEANUP="$TMP"

mkdir -p "$TMP"/etc
mkdir -p "$TMP"/etc/apk
mkdir -p "$TMP"/etc/runlevels/sysinit
mkdir -p "$TMP"/etc/runlevels/boot
mkdir -p "$TMP"/etc/runlevels/default
mkdir -p "$TMP"/etc/runlevels/shutdown
mkdir -p "$TMP"/etc/conf.d
mkdir -p "$TMP"/etc/sysctl.d
mkdir -p "$TMP"/etc/udev/rules.d
mkdir -p "$TMP"/etc/binfmt.d
mkdir -p "$TMP"/etc/init.d
mkdir -p "$TMP"/etc/mkinitfs/features.d
mkdir -p "$TMP"/etc/network
mkdir -p "$TMP"/etc/local.d
mkdir -p "$TMP"/etc/ssh
mkdir -p "$TMP"/etc/wayfire
mkdir -p "$TMP"/etc/xdg
mkdir -p "$TMP"/etc/auralis
mkdir -p "$TMP"/etc/iwd
mkdir -p "$TMP"/etc/sudoers.d
mkdir -p "$TMP"/usr/bin
mkdir -p "$TMP"/usr/local/bin
mkdir -p "$TMP"/usr/share/applications
mkdir -p "$TMP"/usr/share/mkinitfs/hooks
mkdir -p "$TMP"/usr/share/auralis
mkdir -p "$TMP"/usr/share/auralis-shell
mkdir -p "$TMP"/usr/share/auralis-taskmgr
mkdir -p "$TMP"/usr/share/auralis-store
mkdir -p "$TMP"/usr/share/auralis-installer
mkdir -p "$TMP"/usr/share/auralis-dashboard
mkdir -p "$TMP"/usr/share/auralis-welcome
mkdir -p "$TMP"/usr/share/backgrounds
mkdir -p "$TMP"/usr/share/icons/hicolor/scalable/apps
mkdir -p "$TMP"/usr/share/pixmaps
mkdir -p "$TMP"/var/lib/auralis/subsystems
mkdir -p "$TMP"/var/lib/auralis/mnt
mkdir -p "$TMP"/media/windows_c
mkdir -p "$TMP"/root/.config
mkdir -p "$TMP"/root/Desktop
mkdir -p "$TMP"/home/auralis/.config
mkdir -p "$TMP"/home/auralis/.config/wayfire
mkdir -p "$TMP"/home/auralis/Desktop
mkdir -p "$TMP"/home/auralis/Downloads
mkdir -p "$TMP"/var/log

# ------------------------------------------------------------------------------
# 1. System Identity, Hostname & OS-Release
# ------------------------------------------------------------------------------
echo "$HOSTNAME" > "$TMP"/etc/hostname

cat > "$TMP"/etc/hosts <<EOF
127.0.0.1   localhost $HOSTNAME
::1         localhost ip6-localhost ip6-loopback
fe00::0     ip6-localnet
ff00::0     ip6-mcastprefix
ff02::1     ip6-allnodes
ff02::2     ip6-allrouters
EOF

cat > "$TMP"/etc/os-release <<'EOF'
NAME="AuralisOS"
ID=auralis
PRETTY_NAME="AuralisOS Liquid Glass Edition"
VERSION="1.0"
HOME_URL="https://auralis.org"
BUG_REPORT_URL="https://github.com/Swatikantamishra8/AuralisOS/issues"
EOF

# ------------------------------------------------------------------------------
# 1.1. Live APK World Package Specification
#      Alpine diskless/live boot installs packages listed in /etc/apk/world
#      from /media/cdrom/apks/<arch> into the root tmpfs at boot time.
# ------------------------------------------------------------------------------
cat > "$TMP"/etc/apk/world <<'EOF'
alpine-base
alpine-conf
eudev
kmod
zram-init
util-linux
busybox
busybox-extras
shadow
doas
sudo
wayfire
wayfire-plugins-extra
seatd
libseat
dbus
gtk4.0
gtk4-layer-shell
mesa-dri-gallium
mesa-va-gallium
font-noto
font-dejavu
adwaita-icon-theme
foot
swaybg
libinput
shared-mime-info
file
p7zip
pciutils
usbutils
iwd
dhcpcd
util-linux-misc
parted
e2fsprogs
dosfstools
efibootmgr
nvme-cli
EOF

# ------------------------------------------------------------------------------
# 2. OpenRC Service Runlevel Wiring
#    Requirement: eudev and kmod in 'sysinit' runlevel
#    Requirement: seatd, binfmt, auralis-hwdetect, zram-init in 'boot' runlevel
#    Requirement: auralis-reaper in 'default' runlevel
# ------------------------------------------------------------------------------

# Helper function to enable OpenRC service
rc_add() {
    local service="$1"
    local runlevel="$2"
    mkdir -p "$TMP/etc/runlevels/$runlevel"
    ln -sf "/etc/init.d/$service" "$TMP/etc/runlevels/$runlevel/$service"
}

# Sysinit runlevel: earliest hardware bootstrap & hotplug discovery
rc_add devfs sysinit
rc_add dmesg sysinit
rc_add modloop sysinit
rc_add udev sysinit
rc_add udev-trigger sysinit
rc_add udev-settle sysinit

# Boot runlevel: hardware auto-tuner, seatd, binfmt, zram & memory subsystem
rc_add hwclock boot
rc_add modules boot
rc_add sysctl boot
rc_add hostname boot
rc_add bootmisc boot
rc_add syslog boot
rc_add zram-init boot
rc_add seatd boot
rc_add procfs boot
rc_add binfmt boot
rc_add auralis-hwdetect boot

# Default runlevel: network, userland services & Phase 3 idle memory reaper
rc_add local default
rc_add networking default
rc_add iwd default
rc_add sshd default
rc_add auralis-reaper default

# Shutdown runlevel: clean unmount
rc_add killprocs shutdown
rc_add mount-ro shutdown
rc_add savecache shutdown

# ------------------------------------------------------------------------------
# 3. Dynamic Hardware & PCI/USB Modalias Driver Loading Configuration
#    Supports: virtio, vboxguest, i915, amdgpu, nvme, iwlwifi
# ------------------------------------------------------------------------------

# Silence udev logging to save memory and avoid TTY spam
cat > "$TMP"/etc/udev/udev.conf <<'EOF'
# /etc/udev/udev.conf
udev_log=err
children_max=16
exec_delay=0
event_timeout=30
resolve_names=never
EOF

# Preload foundational virtual bus & block modules
cat > "$TMP"/etc/modules <<'EOF'
# Core virtual block, network and storage modules
loop
squashfs
virtio_pci
virtio_blk
virtio_net
virtio_balloon
virtio_console
virtio_ring
nvme
nvme_core
ntfs3
binfmt_misc
EOF

# Custom udev rules to guarantee modalias triggers and DRM / seat permissions
cat > "$TMP"/etc/udev/rules.d/50-auralis-drivers.rules <<'EOF'
# AuralisOS Dynamic Driver Loading Rules
# Automatically load modules matching MODALIAS for PCI, USB, VirtIO, ACPI
SUBSYSTEM=="*", ENV{MODALIAS}=="?*", RUN{builtin}+="kmod load $env{MODALIAS}"

# GPU acceleration nodes permissions
KERNEL=="card[0-9]*", SUBSYSTEM=="drm", MODE="0666", GROUP="video"
KERNEL=="renderD[0-9]*", SUBSYSTEM=="drm", MODE="0666", GROUP="video"

# VirtualBox Guest Additions device node permissions
KERNEL=="vboxguest", MODE="0666"
KERNEL=="vboxuser", MODE="0666"

# KVM & vhost virtualization acceleration nodes
KERNEL=="kvm", MODE="0666", GROUP="kvm"
KERNEL=="vhost-net", MODE="0660", GROUP="kvm"

# Input nodes for seatd / Wayland compositor
SUBSYSTEM=="input", MODE="0660", GROUP="input"
EOF

# Ensure group memberships for seatd, display, audio, and input
cat > "$TMP"/etc/group <<'EOF'
root:x:0:root
bin:x:1:root,bin,daemon
daemon:x:2:root,bin,daemon
sys:x:3:root,bin,adm
adm:x:4:root,adm,daemon
tty:x:5:auralis
disk:x:6:root,adm,auralis
lp:x:7:lp
mem:x:8:
kmem:x:9:
wheel:x:10:root,auralis
floppy:x:11:
mail:x:12:mail
news:x:13:news
uucp:x:14:uucp
man:x:15:man
cron:x:16:cron
console:x:17:
audio:x:18:root,auralis
cdrom:x:19:
dialout:x:20:root,auralis
tape:x:26:root
video:x:27:root,auralis
netdev:x:28:auralis
kvm:x:34:root,auralis
input:x:99:root,auralis
seat:x:100:root,auralis
users:x:1000:auralis
auralis:x:1000:auralis
EOF

# Ensure user accounts: root (UID 0) and unprivileged desktop user auralis (UID 1000)
# Note: Wayfire compositor and wlroots refuse to start as UID 0 for security
cat > "$TMP"/etc/passwd <<'EOF'
root:x:0:0:root:/root:/bin/sh
bin:x:1:1:bin:/bin:/sbin/nologin
daemon:x:2:2:daemon:/sbin:/sbin/nologin
adm:x:3:4:adm:/var/adm:/sbin/nologin
lp:x:4:7:lp:/var/spool/lpd:/sbin/nologin
sync:x:5:0:sync:/sbin:/bin/sync
shutdown:x:6:0:shutdown:/sbin:/sbin/shutdown
halt:x:7:0:halt:/sbin:/sbin/halt
mail:x:8:12:mail:/var/spool/mail:/sbin/nologin
news:x:9:13:news:/etc/news:/sbin/nologin
uucp:x:10:14:uucp:/var/spool/uucp:/sbin/nologin
operator:x:11:0:operator:/root:/sbin/nologin
man:x:13:15:man:/usr/man:/sbin/nologin
postmaster:x:14:12:postmaster:/var/spool/mail:/sbin/nologin
cron:x:16:16:cron:/var/spool/cron:/sbin/nologin
ftp:x:21:21::/var/lib/ftp:/sbin/nologin
sshd:x:22:22:sshd:/var/empty:/sbin/nologin
nobody:x:65534:65534:nobody:/:/sbin/nologin
auralis:x:1000:1000:AuralisOS User:/home/auralis:/bin/sh
EOF

# Ensure seatd configuration
cat > "$TMP"/etc/conf.d/seatd <<'EOF'
SEATD_OPTS="-g seat"
EOF

# Unprivileged privilege elevation for standard auralis user
cat > "$TMP"/etc/doas.conf <<'EOF'
permit nopass :wheel
permit nopass auralis
EOF
chmod 0400 "$TMP"/etc/doas.conf

cat > "$TMP"/etc/sudoers.d/auralis <<'EOF'
auralis ALL=(ALL) NOPASSWD: ALL
%wheel ALL=(ALL) NOPASSWD: ALL
EOF
chmod 0440 "$TMP"/etc/sudoers.d/auralis

# ------------------------------------------------------------------------------
# 4. ZRAM Memory Swap & Kernel Virtual Memory Optimization
#    Requirement: Allocate 150% of physical RAM using zstd compression
#    Requirement: vm.swappiness = 180
# ------------------------------------------------------------------------------

cat > "$TMP"/etc/conf.d/zram-init <<'EOF'
# /etc/conf.d/zram-init
# AuralisOS Ultra-Low-Memory Configuration

# Number of zram devices to create
num_devices=1

# Device 0: 150% of physical RAM allocated with ultra-fast zstd compression
# zram-init expects the size in MiB, so compute 150% of MemTotal at boot.
type0=swap
size0=$(( $(awk '/^MemTotal:/ {print $2}' /proc/meminfo) * 3 / 2 / 1024 ))
algo0=zstd
max_streams0=0

# Enforce high swappiness inside zram-init
sysctl_vm_swappiness=180
EOF

# Sysctl kernel tuning for aggressive memory saving and rapid page reclamation
cat > "$TMP"/etc/sysctl.d/00-auralis-memory.conf <<'EOF'
# AuralisOS Ultra-Low-Memory Kernel Tuning (<95MB Idle Footprint)
# Aggressively swap anonymous memory to zram while preserving filesystem cache
vm.swappiness = 180

# Keep page cache reclaim active but preserve directory trees
vm.vfs_cache_pressure = 50

# Flusher thread tuning to prevent memory pressure stalls
vm.dirty_ratio = 10
vm.dirty_background_ratio = 5

# Memory compaction threshold
vm.extfrag_threshold = 500

# Do not boost watermarks after fragmentation events (documented in PROJECT_STATUS.md)
vm.watermark_boost_factor = 0

# Enable panic on out of memory if critical
vm.panic_on_oom = 0

# Network stack memory minimization
net.core.rmem_default = 65536
net.core.wmem_default = 65536
net.core.rmem_max = 1048576
net.core.wmem_max = 1048576
EOF

# Also mirror swappiness in /etc/sysctl.conf for unconditional enforcement
cat > "$TMP"/etc/sysctl.conf <<'EOF'
vm.swappiness = 180
EOF

# ------------------------------------------------------------------------------
# 5. Android Binder Container Support
#    Boot param: binder.devices="binder,hwbinder,vndbinder"
# ------------------------------------------------------------------------------

cat > "$TMP"/etc/udev/rules.d/99-android-binder.rules <<'EOF'
# Android Binder IPC Endpoints permissions
KERNEL=="binder",   MODE="0666", OWNER="root", GROUP="root"
KERNEL=="hwbinder", MODE="0666", OWNER="root", GROUP="root"
KERNEL=="vndbinder", MODE="0666", OWNER="root", GROUP="root"
KERNEL=="binderfs", MODE="0755", OWNER="root", GROUP="root"
EOF

cat > "$TMP"/etc/local.d/00-binderfs.start <<'EOF'
#!/bin/sh
# AuralisOS Android BinderFS Initializer
if grep -q binder /proc/filesystems 2>/dev/null; then
    mkdir -p /dev/binderfs
    mount -t binder binder /dev/binderfs 2>/dev/null || true
    [ -e /dev/binderfs/binder ] && ln -sf /dev/binderfs/binder /dev/binder 2>/dev/null || true
    [ -e /dev/binderfs/hwbinder ] && ln -sf /dev/binderfs/hwbinder /dev/hwbinder 2>/dev/null || true
    [ -e /dev/binderfs/vndbinder ] && ln -sf /dev/binderfs/vndbinder /dev/vndbinder 2>/dev/null || true
    chmod 666 /dev/binderfs/* /dev/binder* /dev/hwbinder /dev/vndbinder 2>/dev/null || true
fi
EOF
chmod +x "$TMP"/etc/local.d/00-binderfs.start

# ------------------------------------------------------------------------------
# 6. Phase 2: "Liquid Glass" Wayland Session & Auto-start Wiring
# ------------------------------------------------------------------------------

# Install Wayfire configuration from overlay
if [ -f "$WORKSPACE_ROOT/overlay/etc/wayfire/wayfire.ini" ]; then
    cp "$WORKSPACE_ROOT/overlay/etc/wayfire/wayfire.ini" "$TMP/etc/wayfire/wayfire.ini"
    cp "$WORKSPACE_ROOT/overlay/etc/wayfire/wayfire.ini" "$TMP/root/.config/wayfire.ini"
    cp "$WORKSPACE_ROOT/overlay/etc/wayfire/wayfire.ini" "$TMP/home/auralis/.config/wayfire/wayfire.ini"
    cp "$WORKSPACE_ROOT/overlay/etc/wayfire/wayfire.ini" "$TMP/home/auralis/.config/wayfire.ini"
fi

# Install auralis-session launcher script
if [ -f "$WORKSPACE_ROOT/overlay/usr/local/bin/auralis-session" ]; then
    cp "$WORKSPACE_ROOT/overlay/usr/local/bin/auralis-session" "$TMP/usr/local/bin/auralis-session"
    chmod +x "$TMP/usr/local/bin/auralis-session"
fi

# Autologin handler on tty1 (launches unprivileged desktop session under user 'auralis')
cat > "$TMP"/usr/local/bin/auralis-autologin <<'EOF'
#!/bin/sh
# Automatic desktop session launcher for unprivileged user 'auralis' on tty1
# Wayfire and wlroots strictly refuse to run as root (UID 0)

# Prepare runtime directory for UID 1000
mkdir -p /run/user/1000
chown -R 1000:1000 /run/user/1000 2>/dev/null || true
chmod 0700 /run/user/1000
chmod 1777 /run/user 2>/dev/null || true

# Ensure home directory ownership
chown -R 1000:1000 /home/auralis 2>/dev/null || true

# Ensure seatd is running and socket permissions are correct
if ! pgrep seatd >/dev/null 2>&1; then
    if [ -x /etc/init.d/seatd ]; then
        /etc/init.d/seatd start 2>/dev/null || true
    fi
    if ! pgrep seatd >/dev/null 2>&1 && [ -x /usr/bin/seatd ]; then
        /usr/bin/seatd -g seat -l error -u root &
        sleep 0.5
    fi
fi
if [ -e /run/seatd.sock ]; then
    chgrp seat /run/seatd.sock 2>/dev/null || true
    chmod 0660 /run/seatd.sock 2>/dev/null || true
fi

# Ensure DRI card / render permissions
if [ -d /dev/dri ]; then
    chgrp video /dev/dri/* 2>/dev/null || true
    chmod 0666 /dev/dri/* 2>/dev/null || true
fi

export USER=auralis
export LOGNAME=auralis
export HOME=/home/auralis
export SHELL=/bin/sh
export XDG_RUNTIME_DIR=/run/user/1000
export SEATD_SOCK=/run/seatd.sock
export LIBSEAT_BACKEND=seatd

cd /home/auralis
if command -v su >/dev/null 2>&1; then
    exec su - auralis -s /bin/sh -c "/usr/local/bin/auralis-session"
elif command -v doas >/dev/null 2>&1; then
    exec doas -u auralis /usr/local/bin/auralis-session
else
    exec /usr/local/bin/auralis-session
fi
EOF
chmod +x "$TMP"/usr/local/bin/auralis-autologin

# Configure inittab:
# tty1: Auto-starts Wayfire + auralis-shell via seatd & auralis-autologin
# tty2: Fallback console root shell (accessible via Ctrl+Alt+F2)
# ttyS0: Serial console for headless hypervisors & recovery
cat > "$TMP"/etc/inittab <<'EOF'
# /etc/inittab - AuralisOS Inittab
::sysinit:/sbin/openrc sysinit
::wait:/sbin/openrc boot
::wait:/sbin/openrc default

# Auto-start Liquid Glass Wayland GUI on tty1
tty1::respawn:/sbin/getty -n -l /usr/local/bin/auralis-autologin 38400 tty1 linux

# Console terminal fallback on tty2 (Ctrl+Alt+F2)
tty2::respawn:/sbin/getty -n -l /bin/sh 38400 tty2 linux

# Serial console emergency shell
ttyS0::respawn:/sbin/getty -n -l /bin/sh 115200 ttyS0 vt100

::ctrlaltdel:/sbin/reboot
::shutdown:/sbin/openrc shutdown
EOF

# Passwordless root & auralis access
cat > "$TMP"/etc/shadow <<'EOF'
root::19000:0:99999:7:::
bin:!::0:::::
daemon:!::0:::::
adm:!::0:::::
lp:!::0:::::
sync:!::0:::::
shutdown:!::0:::::
halt:!::0:::::
mail:!::0:::::
news:!::0:::::
uucp:!::0:::::
operator:!::0:::::
man:!::0:::::
postmaster:!::0:::::
cron:!::0:::::
ftp:!::0:::::
sshd:!::0:::::
nobody:!::0:::::
auralis::19000:0:99999:7:::
EOF

# ------------------------------------------------------------------------------
# 7. Phase 3, 4 & 5: Subsystems, Hydrator, Auto-Tuner & Loopback Boot
# ------------------------------------------------------------------------------

echo "[*] Installing Phase 3, 4 & 5 System Extensions..."

# 1. Install binfmt.d registration
if [ -f "$WORKSPACE_ROOT/overlay/etc/binfmt.d/auralis.conf" ]; then
    cp "$WORKSPACE_ROOT/overlay/etc/binfmt.d/auralis.conf" "$TMP/etc/binfmt.d/auralis.conf"
fi

# 2. Install desktop entries and MIME associations
if [ -f "$WORKSPACE_ROOT/overlay/usr/share/applications/auralis-router.desktop" ]; then
    cp "$WORKSPACE_ROOT/overlay/usr/share/applications/auralis-router.desktop" "$TMP/usr/share/applications/auralis-router.desktop"
fi
if [ -f "$WORKSPACE_ROOT/overlay/usr/share/applications/auralis-store.desktop" ]; then
    cp "$WORKSPACE_ROOT/overlay/usr/share/applications/auralis-store.desktop" "$TMP/usr/share/applications/auralis-store.desktop"
fi

if [ -f "$WORKSPACE_ROOT/overlay/etc/xdg/mimeapps.list" ]; then
    cp "$WORKSPACE_ROOT/overlay/etc/xdg/mimeapps.list" "$TMP/etc/xdg/mimeapps.list"
    cp "$WORKSPACE_ROOT/overlay/etc/xdg/mimeapps.list" "$TMP/usr/share/applications/mimeapps.list"
fi

# 3. Install auralis-reaper script and OpenRC service
if [ -f "$WORKSPACE_ROOT/overlay/usr/bin/auralis-reaper" ]; then
    cp "$WORKSPACE_ROOT/overlay/usr/bin/auralis-reaper" "$TMP/usr/bin/auralis-reaper"
    cp "$WORKSPACE_ROOT/overlay/usr/bin/auralis-reaper" "$TMP/usr/local/bin/auralis-reaper"
    chmod +x "$TMP/usr/bin/auralis-reaper" "$TMP/usr/local/bin/auralis-reaper"
fi

if [ -f "$WORKSPACE_ROOT/overlay/etc/init.d/auralis-reaper" ]; then
    cp "$WORKSPACE_ROOT/overlay/etc/init.d/auralis-reaper" "$TMP/etc/init.d/auralis-reaper"
    chmod +x "$TMP/etc/init.d/auralis-reaper"
fi

# 4. Phase 5: Hardware Auto-Tuner service
if [ -f "$WORKSPACE_ROOT/overlay/etc/init.d/auralis-hwdetect" ]; then
    cp "$WORKSPACE_ROOT/overlay/etc/init.d/auralis-hwdetect" "$TMP/etc/init.d/auralis-hwdetect"
    chmod +x "$TMP/etc/init.d/auralis-hwdetect"
fi

# 5. Phase 5: Custom mkinitfs ntfsloop Hook & Features
if [ -f "$WORKSPACE_ROOT/overlay/etc/mkinitfs/features.d/ntfsloop.modules" ]; then
    cp "$WORKSPACE_ROOT/overlay/etc/mkinitfs/features.d/ntfsloop.modules" "$TMP/etc/mkinitfs/features.d/ntfsloop.modules"
fi
if [ -f "$WORKSPACE_ROOT/overlay/etc/mkinitfs/features.d/ntfsloop.files" ]; then
    cp "$WORKSPACE_ROOT/overlay/etc/mkinitfs/features.d/ntfsloop.files" "$TMP/etc/mkinitfs/features.d/ntfsloop.files"
fi
if [ -f "$WORKSPACE_ROOT/overlay/usr/share/mkinitfs/hooks/ntfsloop.sh" ]; then
    cp "$WORKSPACE_ROOT/overlay/usr/share/mkinitfs/hooks/ntfsloop.sh" "$TMP/usr/share/mkinitfs/hooks/ntfsloop.sh"
    chmod +x "$TMP/usr/share/mkinitfs/hooks/ntfsloop.sh"
fi

# 6. Install auralis-hydrate privileged helper script
if [ -f "$WORKSPACE_ROOT/overlay/usr/local/bin/auralis-hydrate" ]; then
    cp "$WORKSPACE_ROOT/overlay/usr/local/bin/auralis-hydrate" "$TMP/usr/local/bin/auralis-hydrate"
    cp "$WORKSPACE_ROOT/overlay/usr/local/bin/auralis-hydrate" "$TMP/usr/bin/auralis-hydrate"
    chmod +x "$TMP/usr/local/bin/auralis-hydrate" "$TMP/usr/bin/auralis-hydrate"
fi

# 7. Install curated catalog JSON
if [ -f "$WORKSPACE_ROOT/overlay/etc/auralis/catalog.json" ]; then
    cp "$WORKSPACE_ROOT/overlay/etc/auralis/catalog.json" "$TMP/etc/auralis/catalog.json"
    cp "$WORKSPACE_ROOT/overlay/etc/auralis/catalog.json" "$TMP/usr/share/auralis/catalog.json"
fi

# 8. Install auralis-router binary
if [ -f "$WORKSPACE_ROOT/src/auralis-router/auralis-router" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-router/auralis-router" "$TMP/usr/bin/auralis-router"
    cp "$WORKSPACE_ROOT/src/auralis-router/auralis-router" "$TMP/usr/local/bin/auralis-router"
    chmod +x "$TMP/usr/bin/auralis-router" "$TMP/usr/local/bin/auralis-router"
elif command -v go >/dev/null 2>&1 && [ -f "$WORKSPACE_ROOT/src/auralis-router/main.go" ]; then
    echo "[*] Compiling static auralis-router binary..."
    (cd "$WORKSPACE_ROOT/src/auralis-router" && CGO_ENABLED=0 go build -ldflags="-s -w" -trimpath -o "$TMP/usr/bin/auralis-router" main.go)
    ln -sf /usr/bin/auralis-router "$TMP/usr/local/bin/auralis-router"
    chmod +x "$TMP/usr/bin/auralis-router" "$TMP/usr/local/bin/auralis-router"
fi

# ------------------------------------------------------------------------------
# 8. Compile & Install Phase 2 & 4 Native Desktop Binaries (auralis-shell, auralis-taskmgr, auralis-store, auralis-dashboard, auralis-welcome)
# ------------------------------------------------------------------------------

echo "[*] Wiring Native Desktop Applications (auralis-shell, auralis-taskmgr, auralis-store, auralis-installer, auralis-dashboard, auralis-welcome)..."

# Copy Wallpapers, Icons, and System Pixmaps
if [ -d "$WORKSPACE_ROOT/overlay/usr/share/backgrounds" ]; then
    cp -r "$WORKSPACE_ROOT/overlay/usr/share/backgrounds/." "$TMP/usr/share/backgrounds/" 2>/dev/null || true
fi
if [ -d "$WORKSPACE_ROOT/overlay/usr/share/icons" ]; then
    cp -r "$WORKSPACE_ROOT/overlay/usr/share/icons/." "$TMP/usr/share/icons/" 2>/dev/null || true
fi
if [ -d "$WORKSPACE_ROOT/overlay/usr/share/pixmaps" ]; then
    cp -r "$WORKSPACE_ROOT/overlay/usr/share/pixmaps/." "$TMP/usr/share/pixmaps/" 2>/dev/null || true
fi
if [ -f "$WORKSPACE_ROOT/overlay/usr/local/bin/auralis-wallpaper" ]; then
    cp "$WORKSPACE_ROOT/overlay/usr/local/bin/auralis-wallpaper" "$TMP/usr/local/bin/auralis-wallpaper"
    chmod +x "$TMP/usr/local/bin/auralis-wallpaper"
fi

if command -v gcc >/dev/null 2>&1 && pkg-config --exists gtk4 2>/dev/null; then
    echo "[*] Building auralis-shell from source..."
    make -C "$WORKSPACE_ROOT/src/auralis-shell" DESTDIR="$TMP" install || true
    echo "[*] Building auralis-taskmgr from source..."
    make -C "$WORKSPACE_ROOT/src/auralis-taskmgr" DESTDIR="$TMP" install || true
    echo "[*] Building auralis-store from source..."
    make -C "$WORKSPACE_ROOT/src/auralis-store" DESTDIR="$TMP" install || true
    echo "[*] Building auralis-installer from source..."
    make -C "$WORKSPACE_ROOT/src/auralis-installer" DESTDIR="$TMP" install || true
    echo "[*] Building auralis-dashboard from source..."
    make -C "$WORKSPACE_ROOT/src/auralis-dashboard" DESTDIR="$TMP" install || true
    echo "[*] Building auralis-welcome from source..."
    make -C "$WORKSPACE_ROOT/src/auralis-welcome" DESTDIR="$TMP" install || true
fi

# Compiled translations (po/*.po -> /usr/share/locale/<lang>/LC_MESSAGES/auralis.mo)
if command -v msgfmt >/dev/null 2>&1 && [ -f "$WORKSPACE_ROOT/po/Makefile" ]; then
    echo "[*] Installing translations..."
    make -C "$WORKSPACE_ROOT/po" DESTDIR="$TMP" install || true
else
    echo "[!] msgfmt not found: translations are not installed"
fi

# Fallback copy if binaries exist in workspace
if [ -f "$WORKSPACE_ROOT/src/auralis-shell/auralis-shell" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-shell/auralis-shell" "$TMP/usr/local/bin/auralis-shell"
    chmod +x "$TMP/usr/local/bin/auralis-shell"
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-taskmgr/auralis-taskmgr" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-taskmgr/auralis-taskmgr" "$TMP/usr/local/bin/auralis-taskmgr"
    chmod +x "$TMP/usr/local/bin/auralis-taskmgr"
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-store/auralis-store" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-store/auralis-store" "$TMP/usr/local/bin/auralis-store"
    chmod +x "$TMP/usr/local/bin/auralis-store"
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-installer/auralis-installer" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-installer/auralis-installer" "$TMP/usr/local/bin/auralis-installer"
    chmod +x "$TMP/usr/local/bin/auralis-installer"
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-dashboard/auralis-dashboard" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-dashboard/auralis-dashboard" "$TMP/usr/local/bin/auralis-dashboard"
    chmod +x "$TMP/usr/local/bin/auralis-dashboard"
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-welcome/auralis-welcome" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-welcome/auralis-welcome" "$TMP/usr/local/bin/auralis-welcome"
    chmod +x "$TMP/usr/local/bin/auralis-welcome"
    ln -sf /usr/local/bin/auralis-welcome "$TMP/usr/local/bin/auralis-tour" 2>/dev/null || true
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-installer/backend.sh" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-installer/backend.sh" "$TMP/usr/local/bin/auralis-installer-backend"
    chmod +x "$TMP/usr/local/bin/auralis-installer-backend"
fi

# Copy CSS assets
if [ -f "$WORKSPACE_ROOT/src/auralis-shell/style.css" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-shell/style.css" "$TMP/usr/share/auralis-shell/style.css"
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-taskmgr/style.css" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-taskmgr/style.css" "$TMP/usr/share/auralis-taskmgr/style.css"
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-store/style.css" ]; then
    cp "$WORKSPACE_ROOT/src/auralis-store/style.css" "$TMP/usr/share/auralis-store/style.css"
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-installer/style.css" ]; then
    mkdir -p "$TMP/usr/share/auralis-installer"
    cp "$WORKSPACE_ROOT/src/auralis-installer/style.css" "$TMP/usr/share/auralis-installer/style.css"
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-dashboard/style.css" ]; then
    mkdir -p "$TMP/usr/share/auralis-dashboard"
    cp "$WORKSPACE_ROOT/src/auralis-dashboard/style.css" "$TMP/usr/share/auralis-dashboard/style.css"
fi
if [ -f "$WORKSPACE_ROOT/src/auralis-welcome/style.css" ]; then
    mkdir -p "$TMP/usr/share/auralis-welcome"
    cp "$WORKSPACE_ROOT/src/auralis-welcome/style.css" "$TMP/usr/share/auralis-welcome/style.css"
fi

# ------------------------------------------------------------------------------
# 9. Standard Desktop Entries (.desktop)
# ------------------------------------------------------------------------------

# Copy all application desktop definitions from overlay
if [ -d "$WORKSPACE_ROOT/overlay/usr/share/applications" ]; then
    cp "$WORKSPACE_ROOT/overlay/usr/share/applications/"*.desktop "$TMP/usr/share/applications/" 2>/dev/null || true
fi

cat > "$TMP"/usr/share/applications/auralis-dashboard.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Auralis Dashboard
Comment=Real-time RAM, CPU, and Subsystem Telemetry
Exec=/usr/local/bin/auralis-dashboard
Icon=auralis-dashboard
Categories=System;Monitor;Settings;
EOF

cat > "$TMP"/usr/share/applications/auralis-welcome.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Auralis Apprenticeship
Comment=Interactive Onboarding Tour & Cheatsheet
Exec=/usr/local/bin/auralis-welcome
Icon=auralis-welcome
Categories=System;Documentation;Help;
EOF

cat > "$TMP"/usr/share/applications/auralis-taskmgr.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Auralis Task Manager
Comment=Real-time RAM and CPU Resource Monitor
Exec=/usr/local/bin/auralis-taskmgr
Icon=auralis-taskmgr
Categories=System;Monitor;
EOF

cat > "$TMP"/usr/share/applications/foot.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Foot Terminal
Comment=Fast, ultra-low-memory Wayland terminal emulator
Exec=foot
Icon=utilities-terminal
Categories=System;TerminalEmulator;
EOF

cat > "$TMP"/usr/share/applications/auralis-status.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Auralis Diagnostics
Comment=Architectural Verification and Diagnostics
Exec=foot -e /usr/local/bin/auralis-status
Icon=auralis-logo
Categories=System;
EOF

cat > "$TMP"/usr/share/applications/auralis-installer.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Install AuralisOS
Comment=Install AuralisOS next to Windows or directly to disk
Exec=/usr/local/bin/auralis-installer
Icon=auralis-installer
Terminal=false
Categories=System;Settings;
StartupNotify=true
EOF

mkdir -p "$TMP"/root/Desktop
mkdir -p "$TMP"/home/auralis/Desktop
cp "$TMP"/usr/share/applications/auralis-installer.desktop "$TMP"/root/Desktop/auralis-installer.desktop 2>/dev/null || true
cp "$TMP"/usr/share/applications/auralis-installer.desktop "$TMP"/home/auralis/Desktop/auralis-installer.desktop 2>/dev/null || true
cp "$TMP"/usr/share/applications/auralis-welcome.desktop "$TMP"/home/auralis/Desktop/auralis-welcome.desktop 2>/dev/null || true
cp "$TMP"/usr/share/applications/auralis-dashboard.desktop "$TMP"/home/auralis/Desktop/auralis-dashboard.desktop 2>/dev/null || true
chmod +x "$TMP"/root/Desktop/*.desktop "$TMP"/home/auralis/Desktop/*.desktop 2>/dev/null || true

# ------------------------------------------------------------------------------
# 10. Network & SSH Configuration
# ------------------------------------------------------------------------------

cat > "$TMP"/etc/network/interfaces <<'EOF'
auto lo
iface lo inet loopback

auto eth0
iface eth0 inet dhcp
EOF

cat > "$TMP"/etc/resolv.conf <<'EOF'
nameserver 1.1.1.1
nameserver 8.8.8.8
EOF

cat > "$TMP"/etc/ssh/sshd_config <<'EOF'
Port 22
PermitRootLogin yes
PermitEmptyPasswords yes
ChallengeResponseAuthentication no
PasswordAuthentication yes
UsePAM no
X11Forwarding no
PrintMotd yes
Subsystem sftp internal-sftp
EOF

cat > "$TMP"/etc/local.d/sshd-keygen.start <<'EOF'
#!/bin/sh
if [ ! -f /etc/ssh/ssh_host_ed25519_key ]; then
    ssh-keygen -A 2>/dev/null || true
fi
EOF
chmod +x "$TMP"/etc/local.d/sshd-keygen.start

# ------------------------------------------------------------------------------
# 11. Diagnostics Utility & Root Shell Profile
# ------------------------------------------------------------------------------

cat > "$TMP"/usr/local/bin/auralis-status <<'EOF'
#!/bin/sh
# AuralisOS Diagnostics & Architecture Verification Utility
BOLD="\033[1m"
GREEN="\033[32m"
CYAN="\033[36m"
YELLOW="\033[33m"
RESET="\033[0m"

echo "${CYAN}================================================================${RESET}"
echo "${BOLD} AuralisOS Architectural Verification Status (Phase 5)${RESET}"
echo "${CYAN}================================================================${RESET}"

echo "\n${GREEN}[*] Idle Memory Consumption:${RESET}"
free -m

echo "\n${GREEN}[*] ZRAM Swap Device Status:${RESET}"
if command -v zramctl >/dev/null 2>&1; then
    zramctl
elif [ -d /sys/block/zram0 ]; then
    DISKSIZE=$(cat /sys/block/zram0/disksize 2>/dev/null || echo "0")
    DISKSIZE_MB=$(( DISKSIZE / 1024 / 1024 ))
    ALGO=$(cat /sys/block/zram0/comp_algorithm 2>/dev/null || echo "unknown")
    echo "  Device: /dev/zram0"
    echo "  Allocated Size: ${DISKSIZE_MB} MB"
    echo "  Compression Algorithm: ${ALGO}"
fi

echo "\n${GREEN}[*] Kernel Swappiness:${RESET}"
echo "  vm.swappiness = $(cat /proc/sys/vm/swappiness 2>/dev/null || echo 'unknown')"

echo "\n${GREEN}[*] Wayland & Desktop Processes:${RESET}"
ps aux | grep -E "wayfire|auralis-shell|auralis-taskmgr|auralis-store|seatd|foot|auralis-reaper" | grep -v grep || echo "  No GUI processes active."

echo "\n${GREEN}[*] GPU Profile (/etc/profile.d/auralis-gpu.sh):${RESET}"
if [ -f /etc/profile.d/auralis-gpu.sh ]; then
    cat /etc/profile.d/auralis-gpu.sh | grep -v '^#'
else
    echo "  GPU profile not yet generated."
fi

echo "\n${GREEN}[*] Active Subsystems Mounts (/var/lib/auralis/mnt):${RESET}"
mount | grep "/var/lib/auralis/mnt" || echo "  No on-demand subsystems currently mounted (ultra-low memory idle)."

echo "\n${GREEN}[*] Windows NTFS Host Mount (/media/windows_c):${RESET}"
if mountpoint -q /media/windows_c 2>/dev/null; then
    echo "  Windows C: partition mounted at /media/windows_c via ntfs3 loopback."
else
    echo "  Running in native ISO / hypervisor mode (not loopback boot)."
fi

echo "\n${GREEN}[*] Binary Formats (binfmt_misc):${RESET}"
if [ -d /proc/sys/fs/binfmt_misc ]; then
    ls /proc/sys/fs/binfmt_misc/ 2>/dev/null || echo "  binfmt_misc mounted but empty"
else
    echo "  binfmt_misc not mounted"
fi

echo "\n${CYAN}================================================================${RESET}"
EOF
chmod +x "$TMP"/usr/local/bin/auralis-status

cat > "$TMP"/etc/motd <<'EOF'
     _                     _ _      ___  ____  
    / \  _   _ _ __ __ _  | (_)___ / _ \/ ___| 
   / _ \| | | | '__/ _` | | | / __| | | \___ \ 
  / ___ \ |_| | | | (_| | | | \__ \ |_| |___) |
 /_/   \_\__,_|_|  \__,_| |_|_|___/\___/|____/ 
 
 Welcome to AuralisOS: Liquid Glass Edition
 Ultra-Low Memory Linux (<95MB Idle RAM, Wayland Native)
 Dual-Boot Loopback: Boots from Windows C:\AuralisOS\rootfs.img
 Dynamic Hardware Profiling: Intel/AMD/NVIDIA GPU + iwd/dhcpcd Wi-Fi
 Run 'auralis-status' for diagnostics or press Ctrl+Shift+Esc for Task Manager.

EOF

cat > "$TMP"/root/.profile <<'EOF'
alias ll='ls -la'
# If logged into tty1 and no Wayland display, launch GUI session
if [ "$(tty 2>/dev/null)" = "/dev/tty1" ] && [ -z "$WAYLAND_DISPLAY" ]; then
    exec /usr/local/bin/auralis-session
elif [ -x /usr/local/bin/auralis-status ]; then
    /usr/local/bin/auralis-status
fi
EOF

cat > "$TMP"/home/auralis/.profile <<'EOF'
alias ll='ls -la'
# If logged into tty1 and no Wayland display, launch GUI session
if [ "$(tty 2>/dev/null)" = "/dev/tty1" ] && [ -z "$WAYLAND_DISPLAY" ]; then
    exec /usr/local/bin/auralis-session
elif [ -x /usr/local/bin/auralis-status ]; then
    /usr/local/bin/auralis-status
fi
EOF

# Ensure user directory permissions prior to archive packing
chown -R 1000:1000 "$TMP"/home/auralis 2>/dev/null || true

# ------------------------------------------------------------------------------
# 12. Archive Generation (.apkovl.tar.gz)
# ------------------------------------------------------------------------------

ARCHIVE_NAME="$HOSTNAME.apkovl.tar.gz"

# Pack overlay tarball preserving file ownership and permissions (including /home)
tar -c -C "$TMP" etc root home usr var media | gzip -9n > "$ARCHIVE_NAME"

# Copy also to /tmp if run by mkimage.sh
cp "$ARCHIVE_NAME" "/tmp/$ARCHIVE_NAME" 2>/dev/null || true

echo "$ARCHIVE_NAME"
exit 0
