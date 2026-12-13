"""Exercise the updater against an isolated CI emulator, never a physical device."""
import re
import subprocess
import time
import xml.etree.ElementTree as ET

PACKAGE = "io.github.krolbot.vospool"
RUNNER = PACKAGE + ".test/androidx.test.runner.AndroidJUnitRunner"


def adb(*args):
    return subprocess.check_output(["adb", "-e", *args], text=True, timeout=120)


def instrument(method):
    output = adb("shell", "am", "instrument", "-w", "-e", "class", method, RUNNER)
    print(output, flush=True)
    assert re.search(r"OK \(\d+ tests?\)", output), "Android test did not pass"


def confirm_installer():
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        adb("shell", "uiautomator", "dump", "/sdcard/update-window.xml")
        root = ET.fromstring(adb("shell", "cat", "/sdcard/update-window.xml"))
        for node in root.iter("node"):
            if (node.get("text", "").lower() in {"install", "update"}
                    and "packageinstaller" in node.get("package", "")
                    and node.get("enabled") == "true"):
                x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.attrib["bounds"]))
                adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
                return
        time.sleep(1)
    raise AssertionError("Expected system installer confirmation did not appear")


def main():
    devices = adb("shell", "getprop", "ro.kernel.qemu").strip()
    assert devices == "1", "This check is emulator-only"
    adb("install", "-r", "build/app/outputs/flutter-apk/app-debug.apk")
    adb("install", "-r", "build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk")
    folder = f"/sdcard/Android/data/{PACKAGE}/files/fixtures"
    adb("shell", "mkdir", "-p", folder)
    adb("push", "update-fixture.apk", folder + "/candidate.apk")
    instrument(PACKAGE + ".AppUpdaterTest")
    for method in ["validatedDownloadRestoresAndCancellationRemovesOnlyUpdaterFiles",
                   "foreignPackageIsRejectedDespiteMatchingSizeAndDigest",
                   "tamperedArchiveIsRejectedAgainAtInstallTime"]:
        instrument(PACKAGE + ".UpdateHandoffTest#" + method)
    adb("shell", "appops", "set", PACKAGE, "REQUEST_INSTALL_PACKAGES", "allow")
    instrument(PACKAGE + ".UpdateHandoffTest#openVerifiedInstaller")
    confirm_installer()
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
