# Surface Pro 7 front camera on Ubuntu

Experimental GStreamer/libcamera → V4L2 compatibility camera for Microsoft Surface Pro 7 (not 7+), Ubuntu 24.04 x86_64 and the installed Ubuntu HWE kernel.

**Latest Surface Pro 7 test:** A normal boot with persistent `iommu=pt` and Secure Boot enabled passed a second Brave WebcamTests run at 1280×720 and 29 FPS. The camera remained off until requested, the source exited cleanly after the tab closed, and the user confirmed the LED went off. The [test record](docs/testing.md) includes the firmware failure without `iommu=pt`, the controlled comparison, and the opt-in GRUB workaround. Ubuntu 26.04 was tested with an existing upgraded installation. Fresh installation and the full client matrix remain experimental.

Read the [startup design, exact deployment/rollback plan and verification protocol](docs/explicit-start.md) before changing the host. There is no network-triggered, timer-triggered or automatic login startup.

From the reviewed checkout:

```sh
./scripts/deploy-services.sh --plan
# Only after explicit approval for host deployment:
./scripts/deploy-services.sh
```

The service migration does not install packages, replace DKMS modules or firmware, load/unload camera modules, test the camera or reboot. It preserves rollback snapshots before host changes and rebuilds existing initrds with the module guard. Already loaded modules remain until a separately approved reboot. Fresh hardware installation is temporarily paused pending acceptance of the broader DKMS transaction.

### Enable the camera from the desktop

After logging in, click **Enable Surface Pro 7 Camera** on the desktop or search for it in Applications. A terminal opens for the normal Ubuntu sudo prompt and reports whether the camera is ready. Then open your video app and select **Surface Pro 7 Front Camera**. The launcher runs only when clicked.

Service deployment installs the launcher for the user who runs it. If the camera is already deployed, install just the launcher without sudo:

```sh
bash scripts/install-camera-launcher.sh
```

If GNOME asks, right-click the desktop shortcut and choose **Allow Launching**. The Applications entry is also available. Remove both entries with `bash scripts/install-camera-launcher.sh uninstall`.

On a deployed Surface, log in and run `sudo surface7-camera start` from your own desktop terminal when you first need the camera after boot. Enter your normal Ubuntu sudo password if prompted. Wait for the camera to report that it is armed, then open the video app and select **Surface Pro 7 Front Camera**. No Codex session is required.

```sh
sudo surface7-camera start
sudo surface7-camera status
sudo surface7-camera stop
```

You can leave the camera armed between calls. Use `stop` only when you want to disarm it for the rest of the session or until you explicitly start it again. Once armed, the relay keeps `/dev/video83` discoverable with one initialization frame. Physical capture starts only when an application requests video. A startup or capture failure latches the camera off for that boot; no automatic retry loop is used. The tested host requires `iommu=pt` for reliable firmware authentication in the observed boots. Support remains experimental.

Rollback from the reviewed checkout:

```sh
./scripts/rollback.sh --startup-policy
```

This restores files, initrds and saved unit enablement, keeping services stopped. `--startup-policy-resume` also restores previously active services and requires approval because it may start the old camera design. Keep the reviewed checkout: restoring the installed rollback helper can replace it with the older version.

Earlier WebcamTests sessions produced 1280×720 RGB at about 29 FPS, including observed moving frames, but required repeated manual test clicks. Reliable first-click startup, Cheese, Firefox, Teams and Meet remain unaccepted. See the [handoff](docs/handoff-current.md), [test record](docs/testing.md) and [earlier investigation](docs/on-demand-v4l2-prototype.md).

No PipeWire camera configuration is used. Existing PipeWire audio/desktop services, Surface 5, and `upstream/surface-pro-7-camera` remain unchanged. All package operations use Ubuntu APT and require separate approval in the current task.
