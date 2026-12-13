"""Exercise the updater against an isolated CI emulator, never a physical device."""
import re
import subprocess
import time
import urllib.request
from pathlib import Path
import xml.etree.ElementTree as ET

PACKAGE = "io.github.krolbot.vospool"
RUNNER = PACKAGE + ".test/androidx.test.runner.AndroidJUnitRunner"


def adb(*args):
    return subprocess.check_output(["adb", "-e", *args], text=True, timeout=240)


def instrument(method):
    output = adb("shell", "am", "instrument", "-w", "-e", "class", method, RUNNER)
    print(output, flush=True)
    assert re.search(r"OK \(\d+ tests?\)", output), "Android test did not pass"


def tap_control(labels, packages):
    labels = {label.lower() for label in labels}
    xml = ""
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        try:
            adb("shell", "rm", "-f", "/sdcard/update-window.xml")
            adb("shell", "uiautomator", "dump", "/sdcard/update-window.xml")
            xml = adb("shell", "cat", "/sdcard/update-window.xml")
            Path("update-window.xml").write_text(xml)
            root = ET.fromstring(xml)
        except (subprocess.CalledProcessError, ET.ParseError):
            # The accessibility root can be absent while the Activity is starting.
            time.sleep(1)
            continue
        for node in root.iter("node"):
            text = node.get("text", "").strip().lower()
            description = node.get("content-desc", "").strip().lower()
            if ((text in labels or description in labels)
                    and node.get("package") in packages and node.get("enabled") == "true"):
                x1, y1, x2, y2 = map(int, re.findall(r"-?\d+", node.attrib["bounds"]))
                if x1 < 0 or y1 < 0 or x2 <= x1 or y2 <= y1:
                    continue
                adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
                return
        time.sleep(1)
    print(xml, flush=True)
    raise AssertionError(f"Expected control {labels} did not appear in {packages}")

def main():
    devices = adb("shell", "getprop", "ro.kernel.qemu").strip()
    assert devices == "1", "This check is emulator-only"
    adb("install", "-r", "build/app/outputs/flutter-apk/app-debug.apk")
    adb("install", "-r", "build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk")
    folder = f"/sdcard/Android/data/{PACKAGE}/files/fixtures"
    adb("shell", "mkdir", "-p", folder)
    adb("push", "update-fixture.apk", folder + "/candidate.apk")
    adb("push", "wrong-signer.apk", folder + "/wrong-signer.apk")
    instrument(PACKAGE + ".AppUpdaterTest")
    url = "https://github.com/krolbot/Valve-Oil-Spool/releases/download/v0.3.3/build-info.json"
    with urllib.request.urlopen(url, timeout=60) as response:
        Path("published.json").write_bytes(response.read())
    adb("push", "published.json", folder + "/published.json")
    for outcome in ["cancelRestoredRealDownload", "downloadedOlderReleaseIsRejectedAfterProcessRestart"]:
        instrument(PACKAGE + ".UpdateHandoffTest#startRealDownload")
        adb("shell", "am", "kill", PACKAGE)
        instrument(PACKAGE + ".UpdateHandoffTest#" + outcome)
    for method in ["validatedDownloadRestoresAndCancellationRemovesOnlyUpdaterFiles",
                   "foreignPackageIsRejectedDespiteMatchingSizeAndDigest",
                   "foreignSignerIsRejectedDespiteMatchingIdentityAndDigest",
                   "tamperedArchiveIsRejectedAgainAtInstallTime"]:
        instrument(PACKAGE + ".UpdateHandoffTest#" + method)
    instrument(PACKAGE + ".UpdateHandoffTest#openPermissionSettings")
    adb("shell", "uiautomator", "dump", "/sdcard/update-permission.xml")
    screen = ET.fromstring(adb("shell", "cat", "/sdcard/update-permission.xml"))
    assert any(n.get("package") == "com.android.settings" for n in screen.iter("node")), "Expected Android permission settings"
    adb("shell", "input", "keyevent", "KEYCODE_BACK")
    instrument(PACKAGE + ".UpdateHandoffTest#deniedPermissionRemainsRetryable")
    adb("shell", "appops", "set", PACKAGE, "REQUEST_INSTALL_PACKAGES", "allow")
    instrument(PACKAGE + ".UpdateHandoffTest#prepareVerifiedInstaller")
    adb("shell", "am", "start", "-W", "-n", PACKAGE + "/.MainActivity")
    tap_control({"Update available", "Доступно обновление"}, {PACKAGE})
    install_labels = {"Install update", "Установить обновление"}
    installers = {"com.android.packageinstaller", "com.google.android.packageinstaller",
                  "com.android.permissioncontroller", "com.google.android.permissioncontroller"}
    tap_control(install_labels, {PACKAGE})
    tap_control({"Cancel", "Отмена"}, installers)
    tap_control(install_labels, {PACKAGE})
    tap_control({"Install", "Update", "Установить", "Обновить"}, installers)
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        if re.search(r"versionCode=11\b", adb("shell", "dumpsys", "package", PACKAGE)):
            break
        time.sleep(1)
    else:
        raise AssertionError("System installer did not install native version 11")
    instrument(PACKAGE + ".UpdateHandoffTest#verifyAfterUpdate")
    print("Verified system update 10 -> 11, signer continuity, data preservation and cleanup", flush=True)


if __name__ == "__main__":
    main()
