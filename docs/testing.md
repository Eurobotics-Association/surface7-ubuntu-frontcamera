# Camera testing and acceptance

Updated: 30 December 2026

## 30 December 2026 — controlled boot comparison and Brave pass

Tested on Surface Pro 7 with an existing upgraded Ubuntu 26.04 installation and Secure Boot enabled. The installed DKMS modules were signed, but their public signing certificate had to be enrolled as a Machine Owner Key before they would load. This test did not validate the fresh installer or rebuild DKMS.

| Check | Result |
| --- | --- |
| Normal boot without `iommu=pt`, after key enrollment | IPU4P loaded. One DMA read fault preceded PSYS firmware authentication timeout (`-110`). Initialization latched failure after about 13 seconds; ISYS and loopback stayed unloaded. |
| One-time boot with `iommu=pt` | Explicit start loaded the driver and the kernel logged `CSE authenticate_run done`. The media graph and `/dev/video83` appeared. The temporary GRUB entry was removed and the saved default was verified. |
| Bounded direct V4L2 capture | 30 distinct 1280×720 frames; GStreamer exited cleanly on idle. |
| Brave with WebcamTests | The user approved camera access and reported sustained moving video at 1280×720, 29 FPS, RGB. The final stream delivered buffers after 0.567 seconds and remained active for about 65 seconds. Brief requests preceded the sustained stream. Orientation was not recorded. |
| Brave tab close | Capture ended at 373.354 seconds monotonic. The controller invoked idle stop at 375.437 and the source exited with code 0 at 375.721. No capture process remained, the latch stayed clear, and the user confirmed the LED went off. |

This compares two boots and supports `iommu=pt` as a workaround for the observed camera DMA failure. It does not establish a driver root cause or general Brave reliability. Camera support remains experimental.

### Opt-in persistent GRUB setting

The workaround changes IOMMU DMA handling beyond the camera. Use it only after confirming the diagnostic result on the target and accepting that host-wide scope. It does not schedule camera startup. The explicit post-login start remains required.

```sh
bash scripts/deploy-iommu-pt.sh plan
sudo bash scripts/deploy-iommu-pt.sh apply
```

The script backs up the generated GRUB configuration, installs one dedicated drop-in, regenerates GRUB, and verifies the setting without changing the saved boot entry. If applying fails, it restores the previous configuration. Verify the argument in `/proc/cmdline` after a separately approved normal reboot before repeating application tests. To remove the workaround, run `sudo bash scripts/deploy-iommu-pt.sh rollback` and reboot separately.

### Normal boot with the persistent setting

After applying the GRUB drop-in and rebooting through the saved default, `/proc/cmdline` contained `iommu=pt`, Secure Boot was enabled, and there was no pending one-time entry or temporary GRUB configuration. The camera modules were unloaded before explicit startup. The start helper authenticated the firmware and exposed **Surface Pro 7 Front Camera** at `/dev/video83`.

In Brave, the user granted camera access and confirmed sustained moving video at **1280×720, 29 FPS, RGB**. Brief capture requests preceded the final stream. The controller saw the first buffers 0.512 seconds after starting the final source, and the stream delivered video for about 44 seconds. Closing the tab ended capture at 519.474 seconds monotonic. The controller began idle shutdown at 521.557 seconds and GStreamer exited at 521.728 with code 0. No capture process remained, the failure latch stayed clear, and the user confirmed the white LED went out. Orientation was not recorded. This confirms the persistent setting on a normal boot and a second Brave pass. The full application matrix remains open.

## Earlier validation — 12 October 2026

After rebooting with a one-time `iommu=pt` parameter, checks confirmed the failure latch was clear and the camera modules and services were inactive before an explicit start. The temporary GRUB entry was consumed, removed, and the saved GRUB environment restored; the normal saved kernel entry was unchanged.

The French WebcamTests page was already open before the virtual camera appeared. One click on its force-detect control refreshed the device list; it selected **Surface Pro 7 Front Camera** and completed without further retries. The user saw moving frames. The site reported **1280×720**, **29 FPS**, RGB, 0.92 MP, quality rank 2330, and a successful result. The controller reported `source buffers flowing after 1.676s` and did not trigger its startup timeout.

After the user stopped the page, capture demand ended at 317.018 seconds monotonic; the controller stopped the source at 319.028 seconds and it exited with code 0 at 319.180. No source process remained and the failure latch stayed clear. Robert confirmed the physical LED went off. This verifies one live browser run and one normal idle shutdown; reconnect was not tested.

In a later Brave test on 12 October, Robert approved camera access and saw a brief preview before it paused and went black. The controller journal recorded capture demand starting at **80630.702 s** monotonic and ending at **80638.510 s**. After the configured two-second idle grace, GStreamer handled SIGINT but did not exit after SIGTERM/SIGKILL. The on-demand unit failed and the boot failure latch was present at the follow-up check; the idle relay remained active and no source process remained. The inspected 30-minute kernel-log window contained no matching blocked-task or DMAR-fault report. These observations correlate the black-screen test with the request ending and failed source shutdown, but do not establish why Brave ended capture or why the source did not exit. No retry was made in the latched boot; another hardware attempt requires a clean recovery boot and separate approval.

A separate explicit start on the preceding normal boot, without `iommu=pt`, failed PSYS authentication after about 13 seconds. The helper left ISYS unloaded; v4l2loopback and capture services did not start. The journal showed one matching DMAR read fault and no repeated camera-authentication messages or blocked `v4l_id` workers in the inspected log. This is bounded failure evidence, not proof that `iommu=pt` is the root cause.

## Earlier on-demand deployment and result

In this earlier deployment, the experimental on-demand services were installed on Robert's Surface Pro 7. The old always-on camera service and timer were stopped/disabled. The idle relay kept /dev/video83 discoverable with one retained initialization frame; the physical GStreamer/libcamera pipeline started on a V4L2 capture request and stopped after capture became idle. The relay did not emit repeating black frames.

Robert confirmed the white camera LED went out after the old continuous service was stopped. In the latest on-demand WebcamTests.com session, he reports live RGB 1280×720 video at 29 FPS. He did not manually retry. The page initially listed one camera name; after permission approval it showed another name, requested approval again despite the approval just granted, stopped the stream, and restarted it automatically. The page then changed the selected label to “Surface Pro 7 Front Camera” and stable video appeared. The service journal showed multiple capture sessions, consistent with the observed automatic transitions. Closing the successful tab stopped the feed and LED. This confirms one eventual browser success and idle release; the cause of the device/permission churn and its startup smoothness remain unresolved.

The latest Cheese attempt did not discover the synthetic camera. An earlier isolated-provider Cheese run showed a preview, but that result does not establish reliable discovery in the current deployment. Firefox has not been retested on the current on-demand services; earlier tests failed. Robert previously reported Brave and Opera working with the earlier camera service. Those reports do not yet establish current on-demand compatibility.

## Earlier application matrix

| Client/path | Current result | Evidence and limits |
| --- | --- | --- |
| WebcamTests.com | User-reported eventual success; RGB 1280×720 at 29 FPS. | The page changed the camera name after approval, requested approval again, stopped/restarted capture automatically, then settled on “Surface Pro 7 Front Camera.” Robert did not manually retry. Closing the tab stopped capture and the LED. Root cause remains unresolved. |
| Cheese | Current user-reported failure: synthetic camera not discovered. | An earlier isolated GStreamer-provider preview worked once. Treat Cheese as unresolved until the current command reliably discovers the camera and displays moving frames. |
| Firefox | Not retested against the current on-demand deployment; earlier attempt failed. | Previous page showed a generic “in use or blocked” message. Exact WebRTC error remains unknown. |
| Brave | Failed in a 12 October current-deployment attempt after a brief preview. | Capture demand ended; the source did not exit after SIGKILL and the controller latched failure. Cause of the browser request ending and blocked shutdown remains unresolved; no retry was made in the latched boot. |
| Opera | User previously reported a live image on the earlier service. | Must be retested with the current on-demand deployment. |
| Direct V4L2 read | Pass in an earlier on-demand test: 30 frames read from /dev/video83. | A temporary frame was upright, with the ceiling at the top. This proves frame flow, not app discovery. |
| Idle release | Pass for the latest WebcamTests.com session, per Robert. | Closing the tab stopped the source and white LED. LED state is user-observed; it is not software-readable. |

Orientation reports have differed across applications and test sessions. The direct V4L2 sample was upright; some browser/desktop previews appeared inverted while Brave and Opera had earlier looked correct. No global image flip has been applied. Recheck and record orientation per client after its live stream is stable.

The device label changed during the browser permission flow. Media Capture can restrict labels before permission is granted, which could explain a newly readable label after consent. It does not by itself explain the second approval prompt, stream stop/restart, or final label switch. Browser console/WebRTC logs and exact device IDs were not captured, so the cause is unknown. See the [W3C Media Capture and Streams specification](https://www.w3.org/TR/mediacapture-streams/).

## Deployment and rollback audit

The public install entry point is the curl command at the beginning of README.md. scripts/install-from-github.sh fetches the repository from GitHub and invokes scripts/install.sh. The installer checks the target Surface, Ubuntu 24.04 x86_64, running kernel, and matching headers. scripts/install-build-deps.sh checks and installs missing build/GStreamer packages through Ubuntu APT and sudo.

For a fresh install, scripts/install.sh builds and registers the camera modules with DKMS, then deploys the camera services. DKMS AUTOINSTALL is enabled for later kernel installs. On an existing project-owned installation, --install checks ownership and the recorded running kernel, then updates the service design without rebuilding DKMS. --deploy-services updates just the on-demand services.

scripts/deploy-services.sh checks package availability, the active kernel against the deployment record, and the product-built libcamerasrc plugin. It compiles the event watcher and relay with warnings treated as errors, checks Python syntax, snapshots the previous service files and enablement/active states once, disables/removes the old always-on service, and enables the relay/controller. Deployment errors invoke the previous-deployment rollback. The deploy script does not test Cheese or browser previews; systemd activation is not app acceptance.

Previous service rollback:

~~~sh
/usr/local/lib/surface7-ubuntu-frontcamera/scripts/rollback.sh --previous-deployment
~~~

Full project rollback and system-file restoration:

~~~sh
/usr/local/lib/surface7-ubuntu-frontcamera/scripts/rollback.sh
~~~

Previous-deployment rollback restores the prior service and its recorded active/enabled state, so restoring an always-on service may turn the camera LED on again. Full rollback removes the project-owned modules and restores backed-up files; a manual reboot may be needed to restore the prior module state. Neither rollback mode reboots automatically.

## Earlier verified on-demand path

A bounded v4l2-ctl read opened /dev/video83 and triggered the controller. It received 30 frames. Libcamera logs showed the OV5693 front sensor, tuning file, software ISP processing, and autofocus updates. A temporary image from the stream was upright. Temporary capture files were deleted.

The first on-demand GStreamer attempt used an unsupported ae-enable property; that property was removed. The next attempt loaded Ubuntu's stock libcamerasrc and could not find the configured Surface camera. The service lacked the product-built libcamera plugin path used by the old service. PR #15 added the product GST_PLUGIN_PATH, a runtime-scoped GStreamer registry, and a plugin preflight. After merge and redeployment, direct V4L2 capture succeeded. PR #16 recorded the frame and client-test limits. The corresponding GitHub Actions validation passed before those merges.

Cheese has a separate GStreamer discovery issue. Ordinary gst-device-monitor-1.0 Video/Source listing hid /dev/video83; --include-hidden showed the loopback with misleading provider capability metadata. A process-local scoped provider prototype exposed only the Surface loopback and a provider-created v4l2src pipeline read frames, but emitted two GStreamer critical warnings. It was not installed system-wide. The current Cheese failure must be resolved with a repeatable, scoped-provider and Cheese UI test before integrating that workaround.

## Next validation sequence

1. Test Cheese alone. Confirm whether ordinary discovery lists /dev/video83; if not, use the isolated provider script and capture Cheese/GStreamer logs. Verify the selected source is the synthetic Surface camera, then confirm moving frames and orientation. Keep any provider process-scoped until it passes repeatable tests.
2. Test WebcamTests.com in one browser at a time. Close all other camera clients, grant permission, wait for stable frames, note source transitions, then close the tab and verify that capture and the LED stop.
3. Repeat the controlled test in Brave and Opera on the current deployment; then test Firefox alone and record its exact selected device and failure. Capture browser console/devicechange and WebRTC logs across permission approval to determine whether the page or device enumeration is switching identities.
4. Record orientation separately for each app. Do not rotate the shared source to correct a single application's display.
5. Test Teams and Google Meet separately after the basic clients are stable; their compatibility is currently unknown. Keep the deployment experimental until checks are repeatable. Do not reboot or reload camera modules without explicit authorization; before any reboot, broadcast the two-minute all-user warning and wait the full interval.

## Historical investigation

Earlier kernel, module, Firefox, Cheese, GStreamer enumeration, and provider experiments are preserved in the [dated testing archive](testing-archive-2026-10-05-and-06.md). That archive is historical; this page is the current acceptance record.
