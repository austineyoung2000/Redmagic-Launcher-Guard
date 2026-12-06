# Launcher Routing Diagnostics

Experimental LSPosed-compatible diagnostic companion for the stock RedMagic launcher package `com.zte.mifavor.launcher`. It logs Home lookup, any Binder lookup exception, the vendor Game Space check, and resulting Quickstep targets. It does not alter results or settings. Hooks use names observed in the supplied firmware; unsupported hooks are reported and do not stop the launcher.

Install the debug APK, enable the module in LSPosed with the stock launcher as its only scope, and reboot. Reproduce the issue with the existing Launcher Guard enabled. Collect the bounded log below as soon as possible:

```
su -c 'logcat -d -v threadtime -s LauncherRouteDiag:I > /sdcard/Download/launcher-routing-diagnostics.txt'
```

Send the diagnostic file and Launcher Guard Action report. Logs include launcher component names and timestamps. Android log buffers can rotate and evidence can be lost on reboot. This APK is not a fix and has not been validated on a phone.
