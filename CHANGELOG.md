# Changelog

All notable changes to DraxState will be documented here.

## 0.1.0 - Initial release

- Added named state creation, replacement, and removal.
- Added `OnEnter`, `OnUpdate`, and `OnLeave` lifecycle callbacks.
- Added `CanChange` and `ForceChangeState`.
- Added configurable initial state and removal fallback behavior.
- Added automatic Heartbeat updates and manual `Update()`.
- Added protected callback execution with traceback warnings.
- Added transition re-entrancy protection.
- Added explicit machine destruction and cleanup.