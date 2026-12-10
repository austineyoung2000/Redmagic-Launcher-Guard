#!/system/bin/sh
MODDIR=${0%/*}
PATH=/system/bin:/system/xbin
export PATH
umask 077
. "$MODDIR/guard-lib.sh"
is_redmagic11pro || exit 0
# In-memory state and lock disappear at reboot. Never kill an unrelated PID.
STATE=/data/adb/redmagic_launcher_guard
mkdir -p "$STATE"
LOCK=/dev/.redmagic_launcher_guard.lock
mkdir "$LOCK" 2>/dev/null || exit 0
trap 'rmdir "$LOCK" 2>/dev/null' EXIT
trap 'exit 0' INT TERM
BASE_HOLDER=
BASE_COMPONENT=
last_attempt=0
attempts=0
LAST_RESULT=none
detect_stock_launcher
printf '%s\n' "$$" > "$STATE/monitor.pid"
cat /proc/sys/kernel/random/boot_id > "$STATE/monitor.boot"
write_status "monitoring selected Home role"
log_event "monitor started; confirmed-stale recovery enabled; no healthy baseline required"
while active_module; do
    # Poll more frequently around boot so the grace period is not followed by
    # another 30-second wait. Normal monitoring stays at the original interval.
    if [ "$(uptime_seconds)" -lt 120 ]; then
        sleep 5
    else
        sleep 30
    fi
    # Retry incomplete discovery lazily after boot, retaining legacy recovery.
    if [ "${DETECTION_MODE:-verified-fallback}" != discovered ] && [ "$(getprop sys.boot_completed)" = 1 ] && [ "${discovery_retried:-0}" = 0 ]; then
        detect_stock_launcher
        discovery_retried=1
    fi
    holder=$(read_role)
    if ! third_party_holder "$holder"; then
        BASE_HOLDER=
        BASE_COMPONENT=
        write_status "no eligible third-party Home role"
        continue
    fi
    if [ "$holder" != "$BASE_HOLDER" ]; then
        BASE_HOLDER=$holder
        BASE_COMPONENT=
    fi
    if ! eligible; then
        write_status "paused: $GATE_REASON"
        continue
    fi
    routing_dump=$(read_routing)
    route=$(printf '%s\n' "$routing_dump" | routing_state)
    if [ "$route" = healthy ]; then
        component=$(printf '%s\n' "$routing_dump" | home_component)
        if [ "${component%%/*}" = "$BASE_HOLDER" ]; then
            if [ "$BASE_COMPONENT" != "$component" ]; then
                log_event "healthy Home component observed: $component"
            fi
            BASE_COMPONENT=$component
            write_status "monitoring: healthy baseline learned"
        else
            write_status "blocked: routing does not match saved default"
        fi
        continue
    fi
    if [ "$route" != stale ]; then
        write_status "blocked: unknown routing output"
        continue
    fi
    SELECTED_COMPONENT=
    if foreground_ok; then
        RECOVERY_FOREGROUND=stock
    else
        SELECTED_COMPONENT=$(selected_home_component)
        if [ -z "$SELECTED_COMPONENT" ]; then
            write_status "stale routing: waiting for eligible Home foreground"
            continue
        fi
        RECOVERY_FOREGROUND=selected
    fi
    remember_incident "stale routing with $RECOVERY_FOREGROUND Home foreground" "$routing_dump"
    now=$(uptime_seconds)
    if [ "$last_attempt" != 0 ] && [ "$((now-last_attempt))" -lt 600 ]; then
        write_status "stale routing: cooldown"
        continue
    fi
    if [ "$attempts" -ge 3 ]; then
        write_status "blocked: recovery limit reached this boot"
        continue
    fi
    if ! target_available; then
        write_status "blocked: $TARGET_REASON"
        continue
    fi
    write_status "confirming persistent stale routing"
    confirmed=1
    for sample in 2 3; do
        sleep 5
        if ! eligible || ! recovery_foreground_ok || [ "$(read_routing | routing_state)" != stale ]; then
            confirmed=0
            break
        fi
    done
    [ "$confirmed" = 1 ] || continue
    capture "three persistent stale-routing samples with $RECOVERY_FOREGROUND Home foreground"
    # Recheck after capture: never act on stale observations from diagnostics.
    eligible && target_available && recovery_foreground_ok && [ "$(read_routing | routing_state)" = stale ] || continue
    last_attempt=$(uptime_seconds)
    attempts=$((attempts+1))
    write_status "recovering confirmed stale routing"
    log_event "confirmed mismatch; recovery attempt $attempts of 3 this boot"
    stop_output=$(timeout 8 /system/bin/am force-stop --user 0 "$STOCK" </dev/null 2>&1)
    stop_status=$?
    if [ "$stop_status" -ne 0 ] || printf '%s' "$stop_output" | grep -qiE 'failed|error|exception'; then
        LAST_RESULT="force-stop failed"
        log_event "force-stop failed; no further action: $stop_output"
        write_status "recovery failed; cooldown before another confirmed attempt"
        continue
    fi
    # Do not bring the default launcher over another app if focus changed during the restart.
    eligible || continue
    focus=$(dumpsys -t 4 activity activities 2>/dev/null | grep 'topResumedActivity=')
    if printf '%s' "$focus" | grep -q 'topResumedActivity=null' || printf '%s' "$focus" | stock_home_foreground; then
        if [ -n "$BASE_COMPONENT" ] && [ "${BASE_COMPONENT%%/*}" = "$BASE_HOLDER" ]; then
            result=$(timeout 8 /system/bin/am start --user 0 -n "$BASE_COMPONENT" </dev/null 2>&1)
        else
            result=$(timeout 8 /system/bin/am start --user 0 -a android.intent.action.MAIN -c android.intent.category.HOME -p "$BASE_HOLDER" </dev/null 2>&1)
        fi
        log_event "Default launcher launch result: $result"
    else
        log_event "focus changed; left current app untouched"
    fi
    sleep 5
    result=$(read_routing | routing_state)
    LAST_RESULT=$result
    write_status "recovery attempted; routing result: $result"
    log_event "post-recovery routing: $result"
 done
write_status "monitor stopped"
log_event "monitor stopped"
