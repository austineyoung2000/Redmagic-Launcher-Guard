package com.elitedarkkaiser.launcherdiagnostics;

import android.content.ComponentName;
import android.content.Intent;
import android.util.Log;
import de.robv.android.xposed.IXposedHookLoadPackage;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.XposedHelpers;
import de.robv.android.xposed.callbacks.XC_LoadPackage;
import java.lang.reflect.Method;

/** Observation only: never replaces arguments, results, or launcher state. */
public final class Entry implements IXposedHookLoadPackage {
    private static final String TARGET = "com.zte.mifavor.launcher";
    private static final String TAG = "LauncherRouteDiag";
    private static void log(String message) { Log.i(TAG, message); }
    private static String result(XC_MethodHook.MethodHookParam p) {
        return p.hasThrowable() ? "threw=" + p.getThrowable().getClass().getName()
                : "result=" + String.valueOf(p.getResult());
    }
    private static String component(Object observer, String field) {
        try {
            Intent intent = (Intent) XposedHelpers.getObjectField(observer, field);
            ComponentName name = intent == null ? null : intent.getComponent();
            return name == null ? "null" : name.flattenToShortString();
        } catch (Throwable t) { return "unavailable(" + t.getClass().getSimpleName() + ")"; }
    }
    private static String flag(Object observer, String field) {
        try { return Boolean.toString(XposedHelpers.getBooleanField(observer, field)); }
        catch (Throwable t) { return "unavailable"; }
    }
    private static void install(String name, Runnable action) {
        try { action.run(); log("hook installed: " + name); }
        catch (Throwable t) { log("hook unavailable: " + name + " " + t.getClass().getName()); }
    }
    @Override public void handleLoadPackage(XC_LoadPackage.LoadPackageParam lp) {
        if (!TARGET.equals(lp.packageName) || !TARGET.equals(lp.processName)) return;
        log("diagnostics loaded; process=" + lp.processName + "; observation only; version=1");
        final ClassLoader loader = lp.classLoader;
        install("home lookup", () -> {
            Class<?> wrapper = XposedHelpers.findClass("com.android.systemui.shared.system.PackageManagerWrapper", loader);
            XposedBridge.hookAllMethods(wrapper, "getHomeActivities", new XC_MethodHook() {
                @Override protected void afterHookedMethod(MethodHookParam p) { log("home lookup " + result(p)); }
            });
        });
        install("package manager binder", () -> {
            Class<?> proxy = XposedHelpers.findClass("android.content.pm.IPackageManager$Stub$Proxy", null);
            XposedBridge.hookAllMethods(proxy, "getHomeActivities", new XC_MethodHook() {
                @Override protected void afterHookedMethod(MethodHookParam p) { log("binder home lookup " + result(p)); }
            });
        });
        install("vendor game-space check", () -> {
            Class<?> vendor = XposedHelpers.findClass("v1.O", loader);
            XposedHelpers.findAndHookMethod(vendor, "d", android.content.Context.class, ComponentName.class,
                new XC_MethodHook() {
                    @Override protected void afterHookedMethod(MethodHookParam p) {
                        log("vendor check home=" + String.valueOf(p.args[1]) + " " + result(p));
                    }
                });
        });
        install("routing updates", () -> {
            Class<?> observer = XposedHelpers.findClass("com.android.quickstep.OverviewComponentObserver", loader);
            int count = 0;
            for (Method method : observer.getDeclaredMethods()) {
                if (!method.getName().equals("updateOverviewTargets") || method.getParameterTypes().length != 0) continue;
                XposedBridge.hookMethod(method, new XC_MethodHook() {
                    @Override protected void beforeHookedMethod(MethodHookParam p) { log("update begin"); }
                    @Override protected void afterHookedMethod(MethodHookParam p) {
                        if (p.hasThrowable()) { log("update " + result(p)); return; }
                        Object o = p.thisObject;
                        log("update end home=" + component(o, "mCurrentHomeIntent")
                                + " overview=" + component(o, "mOverviewIntent")
                                + " same=" + flag(o, "mIsHomeAndOverviewSame")
                                + " stockDefault=" + flag(o, "mIsDefaultHome")
                                + " homeDisabled=" + flag(o, "mIsHomeDisabled"));
                    }
                });
                count++;
            }
            if (count == 0) throw new IllegalStateException("No zero-argument routing method");
        });
    }
}
