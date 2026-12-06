# Redmagic Launcher Guard

Standalone Magisk / KernelSU module for the REDMAGIC 11 Pro **NX809J**, designed for stock REDMAGICOS. Automatically recovers confirmed stale stock-launcher Home gesture routing for the selected third-party launcher. Independent of nubia-ly, Vector, Redmagic 11 Toolbox and Trigger Bridge. No launcher package is hardcoded as the preferred Home app.

**0.1.6-test — phone validation required.** Adds recovery for a confirmed stale Quickstep route while the selected launcher's Home is foreground. The original stock-Home recovery remains enabled. The original automatic recovery was verified on REDMAGICOS11.0.18MR1_GB / launcher 16.0.020.000.2603171131; these identify the tested build, not a requirement. There is no exact Android SDK, REDMAGICOS or launcher-version restriction. Unknown failure evidence never triggers a speculative restart.

The new path checks the focused component belongs to the unchanged selected Home package and has an activity resolver filter containing both HOME and LAUNCHER_APP. This distinguishes Nova's regular Home from its separate HomeReset activity. Some launchers may lack this filter and remain on the existing stock-Home path. The selected Home must remain foreground throughout confirmation and the final check; a focus change cancels the attempt. After restarting the stock provider, the guard does not relaunch Home over the selected launcher.

## Compatibility across firmware and launcher versions

Version 0.1.5 removes the SDK 36 / Android 16 installation and service gates. The device family remains NX809J (including vendor identity properties and NX809J regional suffixes). Firmware identity is reported from the installed build, without an exact REDMAGICOS-version allowlist.

The guard discovers the current system Recents provider through SystemUI, verifies that it is a system package, and reads its unique HOME activity and Quickstep service from the installed package resolver tables. When all components resolve unambiguously, the routing/foreground checks use those package and component names instead of assuming one launcher version. Discovery is performed at startup, with one later retry if the first attempt was incomplete; it is not repeated on every poll.

**The previously verified automatic recovery remains enabled.** Incomplete, ambiguous or unavailable discovery retains the original `com.zte.mifavor.launcher` / Quickstep checks; it does not switch the guard into diagnostics-only mode. The original known routing mismatch therefore still triggers the same confirmation and recovery. SystemUI discovery and the original fallback both have regression tests. Neither path restarts launchers for an unknown failure signature.

Action remains available for other firmware/launcher versions, even if the monitor cannot recognize a new failure reason. It reports firmware/SDK, detected stock package/components, discovery/fallback mode and the stock package dump so users can submit a useful capture. Recognized configuration does not mean every firmware was tested on a phone; different failure causes may need future detection support.

## Capture an issue from KernelSU / Magisk

When a takeover does not recover, open this module and tap **Action**. Leave the Action screen open until it prints:

```text
REPORT SAVED: /sdcard/Download/redmagic-launcher-guard-report.txt
```

Upload **Download/redmagic-launcher-guard-report.txt** with the issue report. Capture normally takes several seconds, with bounded dump/log commands taking up to about a minute. No Termux command is required. Action collects evidence only; it never restarts either launcher, changes the Home default, clears data or forces recovery.

The report combines current live routing/foreground, exact eligibility results, selected-package state, exit history, recent stock-launcher logs, recorded monitor status and events, plus retained pre-recovery and stale-incident snapshots. Each section is timestamped. Opening KernelSU changes foreground: live Action state is explicitly separated from pre-Action incident evidence. If no incident was observed, the report says so; it cannot reconstruct evidence retroactively.

Starting with 0.1.4, when the monitor observes stale routing while stock Home is foreground and basic eligibility passes, it retains a small incident snapshot before cooldown, target-availability or attempt-limit checks. It saves at most once every ten minutes per monitor session and keeps two snapshots. It does not capture every healthy poll or keep logcat running. These incident files remain separate from manual reports and existing pre-recovery captures. Recovery confirmation conditions are unchanged.

Action always keeps a root-private copy at `/data/adb/redmagic_launcher_guard/manual-latest.txt`. If shared storage is unavailable, it reports the export failure and that private path instead of claiming success. The exported Download file is replaced on the next Action; send it before collecting another report if you want to preserve that occurrence. Reports include app/component names and recent launcher messages; inspect before sharing.

## What changed in 0.1.3

Fix launcher availability parsing against the complete package dump: Android also prints a `User 0:` heading under `Queries → queryable via interaction`. Earlier code counted that heading as a second package-state record and rejected an available launcher. Only `User 0:` records with an `installed=` attribute now count. Missing, incomplete or contradictory records remain blocked and are reported as unknown rather than as a disabled launcher. Action prints the selected launcher's availability result. No recovery conditions were relaxed by this parser fix.

## What changed in 0.1.2

The installed module's report exposed two blocked checks: `am get-current-user` failed with a Binder transaction error, and this firmware prints `KeyguardServiceDelegate` rather than `mKeyguardDelegate`. Eligibility now uses the working `dumpsys user` output to verify both current user 0 and `RUNNING_UNLOCKED`, accepts both observed keyguard labels, and reports the exact failed check.

A prior healthy routing observation is no longer required. A stale-at-startup session can recover after a 90-second startup grace period if every mismatch and eligibility check passes. A previously observed healthy Home component is optional; otherwise the post-restart Home launch is constrained to the selected package with `MAIN` / `HOME` intent categories. Android resolves that launch, rather than guessing an activity name.

Version 0.1.1 fixed Android whitespace-formatted `roles.xml` parsing and added monitor visibility. Earlier 0.1.0 and 0.1.1 test versions could remain blocked on the affected device; do not treat their lack of recoveries as evidence that the firmware issue disappeared.

## When it acts

Automatic recovery requires all of these conditions:

- NX809J, completed boot, at least 90 seconds uptime, awake screen, current user 0 in `RUNNING_UNLOCKED`, and keyguard explicitly showing false.
- Exactly one saved HOME role holder that is a third-party package. Selecting the stock launcher, Game Space or a setup/provisioning Home does not qualify.
- Three consecutive stale observations over at least ten seconds: `isDefaultHome=false`, `isHomeDisabled=false`, `homeAndOverviewSame=true`, and the identified stock Home activity targeted for both Home and Overview (or the verified legacy Quickstep target).
- The saved default remains the same package throughout confirmation and immediately before recovery.
- Either the stock Home activity, or the selected launcher's verified foreground Home activity, remains foreground throughout confirmation and immediately before recovery. Merely opening Recents does not qualify; another app in front defers recovery.
- The selected package is installed for user 0, visible, enabled, not suspended and not quarantined, checked before confirmation and again immediately before recovery.
- No recovery attempt within the last ten minutes, and fewer than three attempts this boot/monitor session.

Then it saves bounded diagnostics and force-stops **only** `com.zte.mifavor.launcher`. It opens the selected Home only if focus is still stock Home or explicitly null and eligibility still passes. If another app takes focus, it leaves that app alone. Commands use null stdin; a failed force-stop is reported as failure, consumes an attempt, and does not proceed to a launcher launch. Later attempts require a new complete confirmation and respect cooldown/limits.

Normal checks never restart launchers. There is no unconditional startup restart, scheduled launcher refresh, data/cache clearing, default-app reassignment, system APK modification or Vector hook. Unknown, missing or ambiguous state causes no action. No permission or SELinux policy changes.

## Monitoring overhead

The loop sleeps 30 seconds between checks; only a suspect state adds two five-second confirmation intervals. Detection normally takes about 10–40 seconds after an eligible stale stock Home screen appears, plus bounded command/capture time. No wake lock, continuous logcat collection or per-poll diagnostic writes. Status is rewritten only when its state changes; Android dump calls still have a polling cost. Screen-off state stops the deeper user/keyguard/routing checks. This is a recovery workaround, not a patch to the underlying firmware.

## Install and test

1. Get the ZIP from **Actions → Validate and package → Artifacts**, or run `python3 scripts/build.py` locally.
2. Install the module ZIP through Magisk or KernelSU Manager and reboot once.
3. Keep your preferred third-party launcher selected in Android settings.
4. After unlocking and at least 90 seconds uptime, use the module's **Action** button. It prints the module version, monitor liveness, selected Home, current routing, exact live eligibility result and recorded recovery results. Action saves a support report and never restarts launchers.
5. If the bug is present, leave stock Home visible for about a minute. Read Action afterward; `confirmed mismatch; recovery attempt ...` followed by `post-recovery routing: healthy` is evidence of an automatic recovery.

Healthy routing should show `monitoring: healthy baseline learned`; that observed component improves launch specificity but is optional. A stale state while another app is foreground shows `waiting for eligible Home foreground`. Paused checks report their reason. Zero attempts alone is not proof that recovery works.

Script-only module: no mount/metamodule dependency. Installation through Magisk and KernelSU still needs phone validation for this test version.

## Diagnostics

Root-private files under `/data/adb/redmagic_launcher_guard`:

- `status.txt`, `monitor.pid`, `monitor.boot`: transition state and liveness metadata.
- `incident.txt`, `incident.previous.txt`: automatic stale snapshots, at most 128 KiB each.
- `manual-latest.txt`: latest Action report, bounded sections totaling under 3 MiB; also exported to Download on demand.
- `events.log`, `events.previous.log`: approximately 32 KiB per event-log generation.
- `latest.txt`, `previous.txt`: at most 512 KiB per diagnostic capture.

The Action display distinguishes current live eligibility from the monitor's recorded status, which can be up to one poll behind. Logs contain package/component names and recent launcher messages; inspect before sharing. No network activity or telemetry. Disable/remove via the root manager; the monitor exits after its current bounded check/sleep. Diagnostics remain after uninstall for investigation.

Copy a capture with Termux:

```bash
su -c 'cp /data/adb/redmagic_launcher_guard/latest.txt /sdcard/Download/redmagic-launcher-guard.txt'
```

## Evidence and limits

The saved HOME holder remained Nova while the gesture service targeted stock Quickstep Home for both Home and Overview. Restarting the stock launcher restored Nova Home and the separate Recents activity without clearing data. Synthetic tests cover other third-party component names; those launchers have not all been tested on-device.

The stock APK has a `getHomeActivities()` wrapper returning null after a `RemoteException`, and a routing path that can fall back to stock Home when no Home component is available. This is a plausible trigger, not a proven cause. The failure predates nubia-ly. No claim about vendor intent or responsibility of customization modules is made.

No private uploaded reports or vendor APKs are included in this repository. Diagnostic formats and eligibility checks from the supplied reports are covered using synthetic fixtures.

## Development

```bash
python3 -m unittest discover -s tests -v
python3 scripts/build.py
```

The installer entry is the upstream Magisk `scripts/module_installer.sh`, distributed under GPL-3.0. See `THIRD_PARTY.md` and `LICENSE-MAGISK`.
