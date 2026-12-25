#!/usr/bin/env bash
set -Eeuo pipefail

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_SOURCE="$SOURCE_DIR/bluetooth-autoconnect"
UNIT_SOURCE="$SOURCE_DIR/bluetooth-autoconnect.service"
SCRIPT_TARGET="/usr/local/bin/bluetooth-autoconnect"
UNIT_TARGET="/etc/systemd/system/bluetooth-autoconnect.service"
LEGACY_SCRIPT="/usr/bin/bluetooth-autoconnect"
BACKUP_DIR="/var/backups/bluetooth-autoconnect/$(date +%Y%m%d-%H%M%S)"
HAD_SCRIPT=0
HAD_UNIT=0
HAD_LEGACY=0

if [[ "$EUID" -ne 0 ]]; then
    echo "Uruchom instalator przez sudo: sudo $0" >&2
    exit 1
fi

for file in "$SCRIPT_SOURCE" "$UNIT_SOURCE"; do
    if [[ ! -f "$file" ]]; then
        echo "Brak wymaganego pliku: $file" >&2
        exit 1
    fi
done

if ! /usr/bin/python3 -c 'import dbus; from gi.repository import GLib' >/dev/null 2>&1; then
    echo "Brak zależności Python D-Bus / GLib." >&2
    echo "Zainstaluj: sudo apt install python3-dbus python3-gi bluez" >&2
    exit 1
fi

if ! systemctl is-active --quiet bluetooth.service; then
    echo "Usługa bluetooth.service nie jest aktywna. Nie zmieniam działającej konfiguracji." >&2
    exit 1
fi

install -d -o root -g root -m 0755 "$BACKUP_DIR"

if [[ -e "$SCRIPT_TARGET" ]]; then
    cp -a "$SCRIPT_TARGET" "$BACKUP_DIR/bluetooth-autoconnect.local"
    HAD_SCRIPT=1
fi
if [[ -e "$UNIT_TARGET" ]]; then
    cp -a "$UNIT_TARGET" "$BACKUP_DIR/bluetooth-autoconnect.service"
    HAD_UNIT=1
fi
if [[ -e "$LEGACY_SCRIPT" ]]; then
    cp -a "$LEGACY_SCRIPT" "$BACKUP_DIR/bluetooth-autoconnect.legacy-usr-bin"
    HAD_LEGACY=1
fi

restore_previous() {
    local reason="${1:-installation failed}"
    echo "ERROR: $reason" >&2
    echo "Restoring previous files from $BACKUP_DIR" >&2

    if [[ "$HAD_SCRIPT" -eq 1 ]]; then
        cp -a "$BACKUP_DIR/bluetooth-autoconnect.local" "$SCRIPT_TARGET"
    else
        rm -f "$SCRIPT_TARGET"
    fi

    if [[ "$HAD_UNIT" -eq 1 ]]; then
        cp -a "$BACKUP_DIR/bluetooth-autoconnect.service" "$UNIT_TARGET"
    else
        rm -f "$UNIT_TARGET"
    fi

    if [[ "$HAD_LEGACY" -eq 1 ]]; then
        cp -a "$BACKUP_DIR/bluetooth-autoconnect.legacy-usr-bin" "$LEGACY_SCRIPT"
    fi

    systemctl daemon-reload || true
    if systemctl is-active --quiet bluetooth.service; then
        systemctl restart bluetooth-autoconnect.service || true
    fi
    exit 1
}

# Install the replacement binary and overwrite the existing unit with the
# same unit name. This replaces the old service; it does not create a second one.
install -o root -g root -m 0755 "$SCRIPT_SOURCE" "$SCRIPT_TARGET"
install -o root -g root -m 0644 "$UNIT_SOURCE" "$UNIT_TARGET"

if ! systemd-analyze verify "$UNIT_TARGET"; then
    restore_previous "systemd unit validation failed"
fi

systemctl daemon-reload
if ! systemctl enable bluetooth-autoconnect.service; then
    restore_previous "could not enable bluetooth-autoconnect.service"
fi

# Restart the existing unit in place. systemd stops the previous process before
# starting the replacement, so two daemons are not intentionally run together.
if ! systemctl restart bluetooth-autoconnect.service; then
    restore_previous "could not restart bluetooth-autoconnect.service"
fi

sleep 2
if ! systemctl is-active --quiet bluetooth-autoconnect.service; then
    restore_previous "the replacement service did not remain active"
fi

MAIN_PID="$(systemctl show bluetooth-autoconnect.service -p MainPID --value)"
if [[ ! "$MAIN_PID" =~ ^[1-9][0-9]*$ ]] || [[ ! -r "/proc/$MAIN_PID/cmdline" ]]; then
    restore_previous "systemd did not report a live daemon process"
fi

if ! tr '\0' ' ' < "/proc/$MAIN_PID/cmdline" | grep -Fq "$SCRIPT_TARGET"; then
    restore_previous "the active service is not running the replacement executable"
fi

# Remove the old unowned /usr/bin copy only after the new service is confirmed
# active. It has already been saved in the timestamped backup directory.
if [[ -e "$LEGACY_SCRIPT" ]]; then
    if dpkg-query -S "$LEGACY_SCRIPT" >/dev/null 2>&1; then
        echo "Keeping $LEGACY_SCRIPT because dpkg reports it as package-owned." >&2
    else
        rm -f "$LEGACY_SCRIPT"
        echo "Removed legacy executable: $LEGACY_SCRIPT"
    fi
fi

echo
echo "Updated the existing bluetooth-autoconnect.service (no second unit created)."
echo "Active process: $MAIN_PID"
echo "Executable: $SCRIPT_TARGET"
echo "Backup: $BACKUP_DIR"
echo "Check: systemctl status bluetooth-autoconnect.service --no-pager -l"
echo "Logs:  journalctl -u bluetooth-autoconnect.service -b --no-pager"
echo "Bluetooth itself was not restarted; the existing Bluetooth connection is left alone."
