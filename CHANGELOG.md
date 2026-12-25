# Changelog

## Unreleased

### Added
- Persistent monitoring of trusted BlueZ devices through D-Bus.
- Automatic reconnection after device disconnection.
- Recovery after Bluetooth adapter power changes or BlueZ restarts.
- Exponential retry backoff: 2, 4, 8, 16, 32, 40 and up to 60 seconds.
- Initial reconnect attempt 1 second after a disconnect event.

### Changed
- Reconnect attempts are limited to paired, trusted and unblocked devices.
- Pending retries are cancelled when a device becomes unpaired,
  untrusted, blocked, connected, removed, or its adapter powers off.
- The systemd unit runs the persistent daemon and restarts it after
  unexpected failures.

### Compatibility
- Original project attribution and MIT license are retained.
