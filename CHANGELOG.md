# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- `--esconder-pilula`: hide the gesture navigation pill while keeping Circle to Search on, working around the Motorola Settings block.
- `--desligar-dev`: turn off developer options and USB debugging through `settings`, so `disable_window_blurs` keeps its value.
- `revert.sh` disables the navigation overlay recorded in the backup.
- README steps for Circle to Search on the back double tap (Quick Launch + MiCTS).

### Fixed

- `revert.sh` did not restore any setting when the backup was on `/sdcard`, while logging "restore" for each one.
