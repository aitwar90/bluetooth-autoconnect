# bluetooth-autoconnect (local reconnect edition)

Daemon that automatically connects paired, trusted and unblocked BlueZ devices.
It is designed for input devices such as Bluetooth keyboards and touchpads that
may temporarily switch off, run out of battery, or move out of range.

## Behaviour

- Reads existing BlueZ objects through `org.freedesktop.DBus.ObjectManager`.
- Connects only devices marked `Paired=true`, `Trusted=true` and `Blocked=false`.
- Listens for `org.bluez.Device1` `PropertiesChanged` signals. A transition to
  `Connected=false` schedules a reconnect attempt after 2 seconds.
- Listens for new/removed BlueZ objects and adapter `Powered` changes.
- Detects BlueZ losing/reacquiring its system D-Bus name and rescans.
- Retries transient connection failures with exponential backoff: 5, 10, 20,
  40 seconds, then at most once per 60 seconds.
- Stops retrying for errors that normally require user action (authentication,
  authorization, unsupported profile, invalid arguments).
- Cancels pending retries when a device connects, is removed, becomes blocked,
  or its adapter powers off.
- Does **not** run continuous Bluetooth discovery/inquiry. It uses BlueZ D-Bus
  events and `Device1.Connect()` for known trusted devices.

A device that is switched off or has a flat battery cannot be connected while
it is unavailable. The daemon keeps listening and retries no more than once
per minute after the backoff period; when the device becomes reachable it can
connect without restarting the computer or service.

## Requirements

Ubuntu/Debian packages:

```sh
sudo apt install bluez python3-dbus python3-gi
```

Optional `python3-prctl` is not required by this edition.

## Install

From this directory:

```sh
sudo ./install.sh
```

The installer:

- installs the program to `/usr/local/bin/bluetooth-autoconnect`;
- installs the system unit to `/etc/systemd/system/`;
- saves any pre-existing `/usr/local/bin` program, system unit, and legacy
  `/usr/bin` copy under `/var/backups/bluetooth-autoconnect/`;
- overwrites the existing `bluetooth-autoconnect.service` unit (same unit name);
  it does not create a second service;
- restarts that existing unit, verifies that its main process runs the new
  `/usr/local/bin` executable, and only then removes the unowned legacy
  `/usr/bin` copy (the old copy remains in the backup directory);
- does not restart the Bluetooth daemon or the computer.

It does not restart Bluetooth or reboot the computer.

## Check and logs

```sh
systemctl status bluetooth-autoconnect.service --no-pager -l
journalctl -u bluetooth-autoconnect.service -b --no-pager
bluetoothctl devices Connected
```

Send SIGHUP to request an immediate rescan:

```sh
sudo systemctl kill -s HUP bluetooth-autoconnect.service
```

## One-shot mode

```sh
bluetooth-autoconnect
```

This scans currently available BlueZ objects once and attempts to connect
eligible devices. `--daemon` enables persistent monitoring and reconnection.

## Restore the previous installed version

The installer prints a timestamped backup directory. To restore its contents,
copy the backed-up script and unit back to their original locations, then run:

```sh
sudo systemctl daemon-reload
sudo systemctl restart bluetooth-autoconnect.service
```

Do not put `/var/lib/bluetooth` pairing keys in a public Git repository. Those
keys are separate from this project and must be backed up privately if you want
to preserve pairings after a disk failure.

## PulseAudio helper

`pulseaudio-bluetooth-autoconnect.service` is retained as an optional legacy
helper for systems that actually use PulseAudio. It is not installed or enabled
by the system installer. Do not enable it for a PipeWire-only session without
first checking the audio session manager and the unit's purpose.

## Development checks

```sh
python3 -m py_compile bluetooth-autoconnect
systemd-analyze verify bluetooth-autoconnect.service
```

## Fork changes

This fork extends Jonathan Rouleau's original project with persistent BlueZ monitoring and automatic reconnection of trusted devices. Original project: https://github.com/jrouleau/bluetooth-autoconnect

The daemon monitors D-Bus events, retries disconnected devices with exponential backoff and recovers after Bluetooth adapter or BlueZ restarts. It does not perform continuous Bluetooth discovery.
