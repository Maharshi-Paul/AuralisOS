#!/bin/sh
# ==============================================================================
# AuralisOS Graphical Installer Backend Engine: auralis-installer-backend
# Handles disk partitioning, formatting, rootfs deployment, and GRUB2 setup.
# Outputs: PROGRESS: <0-100> and STATUS: <message> on stdout for GUI consumption.
# ==============================================================================

# Ensure execution as root using doas/sudo if launched from unprivileged user session
if [ "$(id -u)" -ne 0 ]; then
    if command -v doas >/dev/null 2>&1; then
        exec doas -n "$0" "$@"
    elif command -v sudo >/dev/null 2>&1; then
        exec sudo -n "$0" "$@"
    else
        echo "ERROR: Installer backend requires root privileges."
        exit 1
    fi
fi

set -e

# shellcheck disable=SC2329
backend_exit_trap() {
    status=$?
    if [ "$status" -ne 0 ]; then
        echo "ERROR: Backend exited with status $status."
    fi
}
trap backend_exit_trap EXIT

MODE="${1:-loopback}"     # "loopback" or "native"

case "$MODE" in
    loopback|native) ;;
    *)
        echo "ERROR: Invalid installation mode."
        exit 1
        ;;
esac
TARGET_DEV="${2:-/dev/sda3}" # Partition (for loopback) or Disk (for native)
HOSTNAME_VAL="${3:-auralis}"
USERNAME_VAL="${4:-auralis}"

# Read the installation password from stdin, never from process arguments.
PASSWORD_VAL=""
if ! IFS= read -r PASSWORD_VAL; then
    echo "ERROR: Could not read installation password."
    exit 1
fi

if [ -z "$PASSWORD_VAL" ]; then
    echo "ERROR: No password given. Refusing to install."
    exit 1
fi

if [ "$USERNAME_VAL" = "root" ]; then
    echo "ERROR: The installation username cannot be root."
    exit 1
fi

case "$USERNAME_VAL" in
    ""|*[!a-z0-9_-]*|[!a-z_]*)
        echo "ERROR: Invalid username."
        exit 1
        ;;
esac

if [ "${#USERNAME_VAL}" -gt 32 ]; then
    echo "ERROR: Username too long."
    exit 1
fi

progress() {
    pct="$1"
    msg="$2"
    echo "PROGRESS: $pct"
    echo "STATUS: $msg"
}

progress 5 "Initializing installer environment..."

# Ensure required tools
for tool in parted mkfs.ext4 blkid mount umount mountpoint lsblk chroot; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: Required tool '$tool' is not installed."
        exit 1
    fi
done

if [ "$MODE" = "native" ]; then
    for tool in mkfs.vfat mountpoint update-initramfs grub-install update-grub; do
        if ! command -v "$tool" >/dev/null 2>&1; then
            echo "ERROR: Native installation requires '$tool'."
            exit 1
        fi
    done
fi

TARGET_MNT="/mnt/auralis_install_target"
mkdir -p "$TARGET_MNT"

# ==============================================================================
# Mode 1: Windows Loopback Co-Existence (Zero Repartitioning)
# ==============================================================================
if [ "$MODE" = "loopback" ]; then
    progress 15 "Mounting Windows partition ($TARGET_DEV)..."
    WIN_MNT="/mnt/win_host"
    mkdir -p "$WIN_MNT"
    umount "$WIN_MNT" 2>/dev/null || true

    # Mount with ntfs3
    if ! mount -t ntfs3 -o rw,noatime,force "$TARGET_DEV" "$WIN_MNT" 2>/dev/null; then
        mount -t ntfs -o rw "$TARGET_DEV" "$WIN_MNT" || {
            echo "ERROR: Failed to mount Windows partition $TARGET_DEV as read-write."
            exit 1
        }
    fi

    progress 25 "Creating 24 GB sparse image at \\AuralisOS\\rootfs.img..."
    mkdir -p "$WIN_MNT/AuralisOS"
    IMG_PATH="$WIN_MNT/AuralisOS/rootfs.img"
    
    # Create 24GB sparse file
    truncate -s 24G "$IMG_PATH"

    progress 35 "Formatting virtual disk as ext4..."
    mkfs.ext4 -F -L "AURALIS_ROOT" "$IMG_PATH"

    progress 45 "Mounting virtual rootfs..."
    mount -o loop "$IMG_PATH" "$TARGET_MNT"

# ==============================================================================
# Mode 2: Native Drive / Dedicated Partition Installation
# ==============================================================================
elif [ "$MODE" = "native" ]; then
    progress 15 "Validating native installation target..."

    if [ ! -b "$TARGET_DEV" ]; then
        echo "ERROR: Native target is not a block device: $TARGET_DEV"
        exit 1
    fi

    TARGET_TYPE="$(lsblk -dn -o TYPE "$TARGET_DEV" 2>/dev/null || true)"
    if [ "$TARGET_TYPE" != "disk" ]; then
        echo "ERROR: Native installation requires a whole disk, not a partition."
        exit 1
    fi

    if lsblk -nrpo MOUNTPOINTS "$TARGET_DEV" |
       grep -q '[^[:space:]]'; then
        echo "ERROR: Target disk has mounted filesystems. Unmount them first."
        exit 1
    fi

    if ! command -v swapon >/dev/null 2>&1; then
        echo "ERROR: Cannot verify active swap devices; swapon is required."
        exit 1
    fi

    while IFS= read -r node; do
        [ -n "$node" ] || continue
        if swapon --show=NAME --noheadings 2>/dev/null |
           grep -Fxq "$node"; then
            echo "ERROR: Target disk contains active swap: $node"
            exit 1
        fi
    done <<EOF
$(lsblk -nrpo NAME "$TARGET_DEV")
EOF

    progress 20 "Creating GPT and EFI/Linux partitions..."
    parted -s "$TARGET_DEV" mklabel gpt
    parted -s "$TARGET_DEV" mkpart ESP fat32 1MiB 513MiB
    parted -s "$TARGET_DEV" set 1 esp on
    parted -s "$TARGET_DEV" mkpart AuralisRoot ext4 513MiB 100%

    # Refresh the kernel partition table and wait for device nodes.
    if command -v partprobe >/dev/null 2>&1; then
        partprobe "$TARGET_DEV" 2>/dev/null || true
    fi
    if command -v udevadm >/dev/null 2>&1; then
        udevadm settle 2>/dev/null || true
    fi

    case "$TARGET_DEV" in
        /dev/nvme*|/dev/mmcblk*)
            EFI_PART="${TARGET_DEV}p1"
            ROOT_PART="${TARGET_DEV}p2"
            ;;
        *)
            EFI_PART="${TARGET_DEV}1"
            ROOT_PART="${TARGET_DEV}2"
            ;;
    esac

    tries=0
    while [ ! -b "$EFI_PART" ] || [ ! -b "$ROOT_PART" ]; do
        if [ "$tries" -ge 10 ]; then
            echo "ERROR: Partition device nodes did not appear."
            exit 1
        fi
        sleep 1
        tries=$((tries + 1))
    done

    progress 25 "Formatting EFI System Partition..."
    mkfs.vfat -F 32 -n EFI "$EFI_PART"

    progress 30 "Formatting Linux root partition..."
    mkfs.ext4 -F -L AURALIS_ROOT "$ROOT_PART"

    progress 35 "Mounting installation filesystems..."
    mount "$ROOT_PART" "$TARGET_MNT"
    mkdir -p "$TARGET_MNT/boot/efi"
    mount "$EFI_PART" "$TARGET_MNT/boot/efi"

fi

# ==============================================================================
# Copy System Files & Base Userspace
# ==============================================================================
progress 55 "Deploying AuralisOS base system files..."

# Copy the live root filesystem, preserving usr-merged symlinks.
# Virtual filesystems and mount points are recreated separately.
for dir in usr bin sbin lib lib64 etc root home var opt srv; do
    if [ -L "/$dir" ]; then
        echo "STATUS: Preserving system symlink /$dir..."
        if ! cp -a "/$dir" "$TARGET_MNT/"; then
            echo "ERROR: Failed to preserve system symlink /$dir."
            exit 1
        fi
    elif [ -d "/$dir" ]; then
        echo "STATUS: Copying /$dir to installation target..."
        if ! mkdir -p "$TARGET_MNT/$dir"; then
            echo "ERROR: Could not create target directory for /$dir."
            exit 1
        fi
        if ! cp -a "/$dir/." "$TARGET_MNT/$dir/"; then
            echo "ERROR: Failed while copying /$dir to installation target."
            exit 1
        fi
    fi
done

# Create necessary mount points
mkdir -p "$TARGET_MNT/proc" "$TARGET_MNT/sys" "$TARGET_MNT/dev" "$TARGET_MNT/run" "$TARGET_MNT/tmp" "$TARGET_MNT/media" "$TARGET_MNT/mnt" "$TARGET_MNT/home"
chmod 1777 "$TARGET_MNT/tmp"

# Configure Hostname and Network
progress 70 "Configuring system identity and user accounts..."
echo "$HOSTNAME_VAL" > "$TARGET_MNT/etc/hostname"
cat > "$TARGET_MNT/etc/hosts" <<EOF
127.0.0.1   localhost $HOSTNAME_VAL
::1         localhost ip6-localhost ip6-loopback
EOF

progress 71 "Checking installation user..."
# Configure the regular installation user.
if ! command -v chroot >/dev/null 2>&1; then
    echo "ERROR: chroot is required to configure user accounts."
    exit 1
fi

progress 72 "Creating or updating installation user..."
if chroot "$TARGET_MNT" id "$USERNAME_VAL" >/dev/null 2>&1; then
    # The default live user may already exist in the copied system.
    chroot "$TARGET_MNT" usermod -s /bin/sh "$USERNAME_VAL" || {
        echo "ERROR: Failed to configure existing user."
        exit 1
    }
else
    if [ -x "$TARGET_MNT/usr/sbin/useradd" ] || [ -x "$TARGET_MNT/sbin/useradd" ]; then
        chroot "$TARGET_MNT" useradd -m -s /bin/sh "$USERNAME_VAL" || {
            echo "ERROR: Failed to create installation user."
            exit 1
        }
    else
        chroot "$TARGET_MNT" adduser -D -s /bin/sh "$USERNAME_VAL" || {
            echo "ERROR: Failed to create installation user."
            exit 1
        }
    fi
fi

progress 74 "Configuring user groups..."
# Add the user to available administrative and desktop groups.
for grp in sudo wheel video audio seat input; do
    if grep -q "^$grp:" "$TARGET_MNT/etc/group" 2>/dev/null; then
        chroot "$TARGET_MNT" usermod -aG "$grp" "$USERNAME_VAL" 2>/dev/null ||
        chroot "$TARGET_MNT" addgroup "$USERNAME_VAL" "$grp" 2>/dev/null || {
            echo "ERROR: Failed to add user to group $grp."
            exit 1
        }
    fi
done

progress 76 "Setting installation user password..."
# Set the selected user's password. Never print it.
printf '%s:%s\n' "$USERNAME_VAL" "$PASSWORD_VAL" |
    chroot "$TARGET_MNT" chpasswd >/dev/null 2>&1 || {
        echo "ERROR: Failed to set the installation user's password."
        exit 1
    }

progress 78 "Configuring sudo permissions..."
# Remove the live image's passwordless sudo rule.
rm -f "$TARGET_MNT/etc/sudoers.d/auralis"

# Grant normal password-authenticated sudo access to the installed user.
if [ -x "$TARGET_MNT/usr/bin/sudo" ] || [ -x "$TARGET_MNT/bin/sudo" ]; then
    mkdir -p "$TARGET_MNT/etc/sudoers.d"
    printf '%s ALL=(ALL:ALL) ALL\n' "$USERNAME_VAL" > "$TARGET_MNT/etc/sudoers.d/90-auralis-installer"
    chmod 0440 "$TARGET_MNT/etc/sudoers.d/90-auralis-installer"

    if [ -x "$TARGET_MNT/usr/sbin/visudo" ]; then
        chroot "$TARGET_MNT" visudo -cf /etc/sudoers >/dev/null || {
            echo "ERROR: Generated sudo configuration is invalid."
            exit 1
        }
    fi
fi

progress 80 "Securing system accounts..."
# Lock the old live account if a different username was selected.
if [ "$USERNAME_VAL" != "auralis" ] &&
   chroot "$TARGET_MNT" id auralis >/dev/null 2>&1; then
    chroot "$TARGET_MNT" passwd -l auralis >/dev/null 2>&1 || {
        echo "ERROR: Failed to lock the leftover live account."
        exit 1
    }
fi

# Root must not receive the installation user's password.
chroot "$TARGET_MNT" passwd -l root >/dev/null 2>&1 || {
    echo "ERROR: Failed to lock the root account."
    exit 1
}

progress 82 "Finalizing user and system identity..."
# Mark target as installed and disable live installer autostart
mkdir -p "$TARGET_MNT/etc/auralis"
touch "$TARGET_MNT/etc/auralis/installed"
sed -i '/installer = /d' "$TARGET_MNT/etc/wayfire/wayfire.ini" 2>/dev/null || true
rm -f "$TARGET_MNT/root/Desktop/auralis-installer.desktop" 2>/dev/null || true
if [ -n "$USERNAME_VAL" ]; then
    rm -f "$TARGET_MNT/home/$USERNAME_VAL/Desktop/auralis-installer.desktop" 2>/dev/null || true
fi

# ==============================================================================
# Bootloader & Kernel Configuration
# ==============================================================================
progress 85 "Installing GRUB2 UEFI Bootloader..."

# Copy the Debian kernel and its matching initrd to the target.
progress 86 "Copying Debian kernel and initrd..."
mkdir -p "$TARGET_MNT/boot"

KERNEL_COUNT=0
INITRD_COUNT=0
KERNEL_VERSION=""

for file in /boot/vmlinuz-*; do
    [ -f "$file" ] || continue
    cp -L "$file" "$TARGET_MNT/boot/"
    if [ -z "$KERNEL_VERSION" ]; then
        KERNEL_VERSION="${file##*/vmlinuz-}"
    fi
    KERNEL_COUNT=$((KERNEL_COUNT + 1))
done

for file in /boot/initrd.img-*; do
    [ -f "$file" ] || continue
    cp -L "$file" "$TARGET_MNT/boot/"
    INITRD_COUNT=$((INITRD_COUNT + 1))
done

if [ "$MODE" = "native" ]; then
    if [ "$KERNEL_COUNT" -eq 0 ] || [ "$INITRD_COUNT" -eq 0 ]; then
        echo "ERROR: Debian kernel or initrd is missing from /boot."
        exit 1
    fi
fi

# Configure native UEFI boot or preserve the loopback boot configuration.
if [ "$MODE" = "native" ]; then
    progress 87 "Preparing installed system boot configuration..."

    if [ -z "${EFI_PART:-}" ] || [ -z "${ROOT_PART:-}" ]; then
        echo "ERROR: Native UEFI installation requires a whole-disk target with an EFI partition."
        exit 1
    fi

    if [ -z "$KERNEL_VERSION" ]; then
        echo "ERROR: Could not determine the installed kernel version."
        exit 1
    fi

    ROOT_UUID="$(blkid -s UUID -o value "$ROOT_PART")"
    EFI_UUID="$(blkid -s UUID -o value "$EFI_PART")"

    if [ -z "$ROOT_UUID" ] || [ -z "$EFI_UUID" ]; then
        echo "ERROR: Could not determine root or EFI filesystem UUID."
        exit 1
    fi

    # Replace the live image's fstab with the installed filesystem layout.
    cat > "$TARGET_MNT/etc/fstab" <<EOF
UUID=$ROOT_UUID / ext4 errors=remount-ro 0 1
UUID=$EFI_UUID /boot/efi vfat umask=0077 0 1
EOF

    progress 88 "Preparing chroot for initramfs and GRUB..."

    mount --rbind /dev "$TARGET_MNT/dev"
    mount --make-rslave "$TARGET_MNT/dev"
    mount -t proc proc "$TARGET_MNT/proc"
    mount --rbind /sys "$TARGET_MNT/sys"
    mount --make-rslave "$TARGET_MNT/sys"
    mount --rbind /run "$TARGET_MNT/run"
    mount --make-rslave "$TARGET_MNT/run"

    progress 90 "Generating installed-system initramfs..."
    chroot "$TARGET_MNT" update-initramfs -u -k "$KERNEL_VERSION" || {
        echo "ERROR: Failed to generate the installed-system initramfs."
        exit 1
    }

    progress 92 "Installing GRUB UEFI bootloader..."
    chroot "$TARGET_MNT" grub-install \
        --target=x86_64-efi \
        --efi-directory=/boot/efi \
        --bootloader-id=AuralisOS \
        --no-nvram \
        --removable \
        --recheck || {
            echo "ERROR: GRUB UEFI installation failed."
            exit 1
        }

    progress 94 "Generating GRUB boot configuration..."
    chroot "$TARGET_MNT" update-grub || {
        echo "ERROR: Failed to generate GRUB configuration."
        exit 1
    }

    if [ ! -s "$TARGET_MNT/boot/efi/EFI/BOOT/BOOTX64.EFI" ]; then
        echo "ERROR: UEFI fallback bootloader was not created."
        exit 1
    fi

    if [ ! -s "$TARGET_MNT/boot/grub/grub.cfg" ]; then
        echo "ERROR: GRUB configuration was not created."
        exit 1
    fi

elif [ "$MODE" = "loopback" ]; then
    EFI_DEST=""

    if [ -d "$TARGET_MNT/boot/efi" ] &&
       mountpoint -q "$TARGET_MNT/boot/efi"; then
        EFI_DEST="$TARGET_MNT/boot/efi"
    else
        EFI_BLK="$(blkid -t TYPE=vfat -o device 2>/dev/null |
            grep -iE '1$|p1$' | head -n1 || true)"

        if [ -n "$EFI_BLK" ]; then
            mkdir -p /mnt/win_esp
            mount "$EFI_BLK" /mnt/win_esp 2>/dev/null &&
                EFI_DEST="/mnt/win_esp" || true
        fi
    fi

    if [ -n "$EFI_DEST" ] && [ -d "$EFI_DEST" ]; then
        echo "STATUS: Preparing loopback EFI configuration..."
        mkdir -p "$EFI_DEST/EFI/AuralisOS" "$EFI_DEST/EFI/boot"

        cp -f /efi/boot/bootx64.efi \
            "$EFI_DEST/EFI/AuralisOS/grubx64.efi" 2>/dev/null || true
        cp -f /efi/boot/bootx64.efi \
            "$EFI_DEST/EFI/boot/bootx64.efi" 2>/dev/null || true

        cat > "$EFI_DEST/EFI/AuralisOS/grub.cfg" <<EOF
set timeout=5
set default=0

menuentry "AuralisOS Liquid Glass Edition" {
    search --no-floppy --file /AuralisOS/rootfs.img --set=root
    linux /boot/vmlinuz-lts modules=loop,squashfs,ntfs3 quiet auralis_loop=/AuralisOS/rootfs.img
    initrd /boot/initramfs-lts
}

menuentry "Windows Boot Manager" {
    search --no-floppy --file /EFI/Microsoft/Boot/bootmgfw.efi --set=root
    chainloader /EFI/Microsoft/Boot/bootmgfw.efi
}
EOF
    fi
fi

progress 95 "Finalizing filesystems and flushing caches..."
sync

if [ "$MODE" = "native" ]; then
    for mount_dir in run sys proc dev boot/efi; do
        mount_path="$TARGET_MNT/$mount_dir"
        if mountpoint -q "$mount_path"; then
            if ! umount -R "$mount_path"; then
                echo "ERROR: Failed to unmount $mount_path."
                exit 1
            fi
        fi
    done
fi

if mountpoint -q "$TARGET_MNT"; then
    if ! umount "$TARGET_MNT"; then
        echo "ERROR: Failed to unmount installation target."
        exit 1
    fi
fi

if [ "$MODE" = "loopback" ]; then
    for mount_path in /mnt/win_esp /mnt/win_host; do
        if mountpoint -q "$mount_path"; then
            if ! umount "$mount_path"; then
                echo "ERROR: Failed to unmount $mount_path."
                exit 1
            fi
        fi
    done
fi

sync
progress 100 "Installation completed successfully!"
echo "SUCCESS"
exit 0
