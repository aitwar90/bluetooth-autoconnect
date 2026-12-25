# Changelog

## Unreleased

### Added
- Persistent monitoring of trusted BlueZ devices through D-Bus.
- Optional host-initiated reconnection after device disconnection, controlled by `AUTO_CONNECT`.
- Recovery after Bluetooth adapter power changes or BlueZ restarts.
- Exponential retry backoff when host-initiated reconnection is enabled: 2, 4, 8, 16, 32 and up to 60 seconds.
- With `AUTO_CONNECT=True`, the initial host-side reconnect attempt occurs 1 second after a disconnect event.

### Changed
- Reconnect attempts are limited to paired, trusted and unblocked devices.
- Pending retries are cancelled when a device becomes unpaired,
  untrusted, blocked, connected, removed, or its adapter powers off.
- The systemd unit runs the persistent daemon and restarts it after
  unexpected failures.

### Compatibility
- Original project attribution and MIT license are retained.

### Connection policy
- Added `AUTO_CONNECT`, defaulting to `False`.
- Added passive monitoring mode without host-initiated connection attempts.
