"""Starts the app in the simulator on the asked screens and saves pictures: shots.py App.app outdir sudoku_ru go_en ..."""
import json, os, subprocess, sys, time
app, out, names = sys.argv[1], sys.argv[2], sys.argv[3:]
def sh(*a, **k): return subprocess.run(a, capture_output=True, text=True, **k)
rt = [r for r in json.loads(sh("xcrun", "simctl", "list", "runtimes", "-j").stdout)["runtimes"] if r["isAvailable"] and r["platform"] == "iOS"]
rt.sort(key=lambda r: [int(x) for x in r["version"].split(".")]); r = rt[-1]
ty = [t for t in r["supportedDeviceTypes"] if "Pro Max" in t["name"]]; t = sorted(ty, key=lambda t: t["name"])[-1]
print(r["name"], t["name"])
small = [t for t in r["supportedDeviceTypes"] if "SE" in t["name"]]
def start(t):
    global u; u = sh("xcrun", "simctl", "create", "shots", t["identifier"], r["identifier"]).stdout.strip()
    sh("xcrun", "simctl", "boot", u); sh("xcrun", "simctl", "bootstatus", u, "-b")
    sh("xcrun", "simctl", "status_bar", u, "override", "--time", "9:41", "--batteryState", "charged", "--batteryLevel", "100", "--cellularBars", "4", "--wifiBars", "3")
    print(t["name"], sh("xcrun", "simctl", "install", u, app).stderr)
b = "com.aries-rst.silkwardens.app"; start(t); tiny = False
sh("xcrun", "simctl", "launch", u, b, "-shot", "camp_ru"); time.sleep(40)  # the first start of a new simulator is slow
for full in names:
    n = full.split(".")[-1]  # "se.camp_ru": the same screen on the smallest phone
    if full != n and not tiny:
        if not small: continue
        sh("xcrun", "simctl", "shutdown", u); start(small[-1]); tiny = True; sh("xcrun", "simctl", "launch", u, b, "-shot", "camp_ru"); time.sleep(40)
    sh("xcrun", "simctl", "terminate", u, b); e = sh("xcrun", "simctl", "launch", u, b, "-shot", n).stderr
    p = f"{out}/{full}.png"
    for _ in range(20):  # a slow machine shows the empty launch screen for a while
        time.sleep(4); e2 = sh("xcrun", "simctl", "io", u, "screenshot", "--type=png", p).stderr
        if os.path.exists(p) and os.path.getsize(p) > 150000: break
    time.sleep(14 if n.split("_")[0] not in ("camp", "start", "arsenal", "weapon", "chests", "train", "items", "settings") else 5)
    e += sh("xcrun", "simctl", "io", u, "screenshot", "--type=png", p).stderr
    print(n, "" if "Wrote" in e else e)
print(sh("bash", "-c", "ls ~/Library/Logs/DiagnosticReports | grep -i silk").stdout)
