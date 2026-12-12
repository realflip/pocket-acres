"""Claude's test harness for Pocket Acres (runs inside Blender's Python, through the Blender MCP).

Load it in a new chat with:
    exec(open(r"E:\\Programming Project\\Pocket Acres\\tools\\claude_harness.py", encoding="utf-8").read())
It puts the helpers in builtins._rg:
    _rg['check'](["main", "build_mode"])     -> {} when the scripts parse, else {name: [errors]}
    _rg['autotest_start'](["--build"])       -> blank-farm test (~5-7 min); no args = starter farm
    _rg['autotest_poll']()                   -> {'done', 'rc', 'errors', 'auto'} (log: renders/autotest/_stdout.txt)
    _rg['godot_import']()                    -> import new assets
    _rg['commit'](msg, tag)                  -> git add game/ docs/, commit, tag (put the Co-Authored-By trailer in msg)
Keep each MCP call's sleep at 115 s or less. renders/autotest is wiped at each run.
To stop a run: taskkill /PID <_rg['_proc']['p'].pid> /T /F
"""
import builtins, os, re, shutil, subprocess

ROOT = r"E:\Programming Project\Pocket Acres"
GD = r"E:\Internet Download\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
G = os.path.join(ROOT, "game")
OUT = os.path.join(ROOT, "renders", "autotest")

ns = {"GD": GD, "G": G, "OUT": OUT, "_proc": {}}


def clean(t):
    return re.sub(r"\x1b\[[0-9;]*m", "", t or "")


def godot_import():
    p = subprocess.run([GD, "--headless", "--path", G, "--import"], capture_output=True, text=True, timeout=110)
    return [l for l in clean(p.stdout + p.stderr).splitlines()
            if "ERROR" in l or "SCRIPT" in l or "Parse" in l or "at:" in l]


def check(names):
    out = {}
    for n in names:
        p = subprocess.run([GD, "--headless", "--path", G, "--check-only", "--script", "res://scripts/%s.gd" % n],
                           capture_output=True, text=True, timeout=120)
        lines = clean(p.stdout + p.stderr).splitlines()
        errs = []
        for i, l in enumerate(lines):
            if "Parse Error" in l: # ("Compilation failed" alone is normal: autoloads aren't loaded here)
                errs.append(" ".join(lines[i:i + 2]))
        if errs:
            out[n] = errs[:6]
    return out


def autotest_start(extra=None):
    if os.path.isdir(OUT):
        shutil.rmtree(OUT, ignore_errors=True)
    os.makedirs(OUT, exist_ok=True)
    f = open(os.path.join(OUT, "_stdout.txt"), "w")
    args = [GD, "--path", G, "--", "--autotest=" + OUT.replace("\\", "/")] + list(extra or [])
    ns["_proc"]["p"] = subprocess.Popen(args, stdout=f, stderr=subprocess.STDOUT, text=True)


def autotest_poll():
    p = ns["_proc"].get("p")
    done = p is not None and p.poll() is not None
    path = os.path.join(OUT, "_stdout.txt")
    txt = clean(open(path, encoding="utf-8", errors="ignore").read()) if os.path.exists(path) else ""
    lines = txt.splitlines()
    errors = [l for l in lines if "ERROR" in l or "SCRIPT" in l or "at:" in l][:30]
    auto = [l for l in lines if "[autotest]" in l][-30:]
    return {"done": done, "rc": p.returncode if done else None, "errors": errors, "auto": auto}


def commit(msg, tag=None):
    out = []
    cmds = [["add", "-A", "game", "docs"], ["commit", "-m", msg]]
    if tag:
        cmds.append(["tag", "-f", tag])
    cmds.append(["log", "--oneline", "-1"])
    for a in cmds:
        p = subprocess.run(["git"] + a, cwd=ROOT, capture_output=True, text=True)
        out.append((a[0], p.returncode, (p.stdout + p.stderr)[-200:]))
    return out


ns.update({"clean": clean, "godot_import": godot_import, "check": check,
           "autotest_start": autotest_start, "autotest_poll": autotest_poll, "commit": commit})
builtins._rg = ns
