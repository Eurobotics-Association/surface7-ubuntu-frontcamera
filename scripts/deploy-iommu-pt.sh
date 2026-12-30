#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail

dropin=/etc/default/grub.d/99-surface7-camera-iommu.cfg
config=/boot/grub/grub.cfg
envfile=/boot/grub/grubenv
backup=/var/lib/surface7-ubuntu-frontcamera/backup/grub-iommu-pt-v1
payload='# Surface Pro 7 camera DMA diagnostic workaround
GRUB_CMDLINE_LINUX_DEFAULT="${GRUB_CMDLINE_LINUX_DEFAULT} iommu=pt"'
action=${1:-plan}
[[ $# -le 1 && $action =~ ^(plan|apply|rollback)$ ]] || {
    echo 'Usage: deploy-iommu-pt.sh [plan|apply|rollback]' >&2
    exit 2
}

if [[ $action == plan ]]; then
    printf 'Apply: add %s and regenerate %s.\n' "$dropin" "$config"
    printf 'Rollback: remove the managed drop-in and regenerate GRUB. Original configuration saved at %s.\n' "$backup"
    echo 'The saved boot entry stays unchanged. No reboot.'
    exit
fi

[[ $EUID -eq 0 && $(cat /sys/class/dmi/id/product_name) == 'Surface Pro 7' ]]
exec 9>/run/lock/surface7-camera-iommu.lock
flock -n 9
environment=$(grub-editenv "$envfile" list)
if grep -q '^next_entry=.' <<< "$environment"; then
    echo 'A one-time GRUB boot is pending.' >&2
    exit 1
fi

regenerate() {
    update-grub && grub-script-check "$config" &&
    [[ $(grub-editenv "$envfile" list) == "$environment" ]]
}

if [[ $action == rollback ]]; then
    [[ -f $backup/.applied && -f $dropin && ! -L $dropin ]]
    cmp -s "$dropin" "$backup/dropin.expected" || {
        echo 'Refusing to remove a changed drop-in.' >&2
        exit 1
    }
    cp -a "$config" "$backup/grub.cfg.pre-rollback"
    rm -- "$dropin"
    if ! regenerate; then
        cp -a "$backup/dropin.expected" "$dropin"
        cp -a "$backup/grub.cfg.pre-rollback" "$config"
        exit 1
    fi
    touch "$backup/.rolled-back"
    echo 'Removed the managed iommu=pt setting. Reboot separately to use the regenerated configuration.'
    exit
fi

[[ ! -e $dropin && ! -L $dropin && ! -e $backup && ! -L $backup ]]
[[ ! -e /boot/grub/custom.cfg && ! -L /boot/grub/custom.cfg ]]
if grep -Eq '^[[:space:]]*(linux|linuxefi)[[:space:]].*[[:space:]]iommu=' "$config"; then
    echo 'An IOMMU parameter already exists in GRUB.' >&2
    exit 1
fi
mkdir -m 0700 -- "$backup"
cp -a "$config" "$backup/grub.cfg.before"
printf '%s\n' "$payload" >"$backup/dropin.expected"
install -m 0644 "$backup/dropin.expected" "$dropin"
if ! regenerate || ! grep -Eq '^[[:space:]]*(linux|linuxefi)[[:space:]].*[[:space:]]iommu=pt([[:space:]]|$)' "$config"; then
    rm -- "$dropin"
    cp -a "$backup/grub.cfg.before" "$config"
    echo 'GRUB verification failed. Restored the original configuration.' >&2
    exit 1
fi
touch "$backup/.applied"
echo 'Verified iommu=pt in generated GRUB entries. Saved boot entry unchanged. No reboot.'
