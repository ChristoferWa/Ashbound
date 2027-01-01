# ASHBOUND

A landscape action roguelite for Android built with Godot 4.5.1 stable.

[Android releases](https://github.com/ChristoferWa/Ashbound/releases) · [Changelog](CHANGELOG.md) · [Signing and save transfer](docs/ANDROID_SIGNING_092.md)

## Updating to 0.9.2a

Install Ashbound-0.9.2a.apk over the permanently signed 0.9.2 build. Choose **Update**, then **Continue saved run** at the Gatekeeper. If Android refuses the update, keep the old installation while checking the signing guide. Uninstalling deletes local progress.

The APK uses a permanent certificate and the debuggable Godot template for direct installation. It is not a Play Store bundle.

## Development

Open project.godot in Godot 4.5.1. For regression tests on Linux, put that version of godot on PATH and run from the project root.

```bash
XDG_DATA_HOME=$(mktemp -d) godot --headless --editor --path . --import --quit
bash tools/regression_092.sh
XDG_DATA_HOME=$(mktemp -d) LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 640x360 -s tests/camera/alignment.gd
```
