#!/usr/bin/env python3
"""Makes dist/PulseView-LB16.app from ./prefix: the two programs, every library they need that macOS does not have,
Python with its standard library, the decoders and the FPGA design.  Then signs it for this Mac's own rules ("ad hoc":
no Apple certificate) and zips it.    python3 macos/bundle.py"""
import glob, os, re, shutil, subprocess, sys
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PREFIX = os.path.join(HERE, "prefix")
APP = os.path.join(HERE, "dist", "PulseView-LB16.app")
MACOS, FW, RES, PLUG = (os.path.join(APP, "Contents", d) for d in ("MacOS", "Frameworks", "Resources", "PlugIns"))
VERSION = re.search(r"^VERSION=(\S+)", open(os.path.join(HERE, "versions.sh")).read(), re.M).group(1)
QUIET = dict(check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def sh(*a): return subprocess.run(a, check=True, capture_output=True, text=True).stdout
def brew(*a): return sh("brew", "--prefix", *a).strip()
def system(p): return p.startswith(("/usr/lib/", "/System/"))
def is_macho(p):
    with open(p, "rb") as f: return f.read(4) in (b"\xcf\xfa\xed\xfe", b"\xca\xfe\xba\xbe")

def deps(p):
    own = sh("otool", "-D", p).splitlines()[1:]
    return [l.split(" (")[0].strip() for l in sh("otool", "-L", p).splitlines()[1:] if l.startswith("\t")
            and l.split(" (")[0].strip() not in own]

def rpaths(p): return re.findall(r"cmd LC_RPATH\n.*\n\s+path (.*) \(offset", sh("otool", "-l", p))

def find(dep, user):
    """The real file behind a dependency's name, as `user` (its original place) would find it."""
    here = os.path.dirname(user)
    fix = lambda s: s.replace("@loader_path", here).replace("@executable_path", here)
    tries = [fix(r) + dep[6:] for r in rpaths(user)] + [brew() + "/lib" + dep[6:]] if dep.startswith("@rpath") else [fix(dep)]
    for t in tries:
        if os.path.exists(t): return os.path.realpath(t)
    sys.exit("not found: %s, needed by %s" % (dep, user))

placed = {}                                   # real path -> file name in Frameworks
def place(src):
    if src in placed: return placed[src]
    name = os.path.basename(src)
    if ".framework/" in src: name = "lib" + name + ".dylib"
    if name in placed.values(): sys.exit("two libraries called " + name)
    placed[src] = name
    adopt(src, os.path.join(FW, name))
    return name

def adopt(src, dst):
    """Copies a program, library or plugin and points it at the libraries in Frameworks."""
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copyfile(src, dst); os.chmod(dst, 0o755)
    args = []
    for d in deps(src):
        if not system(d): args += ["-change", d, "@executable_path/../Frameworks/" + place(find(d, src))]
    for r in dict.fromkeys(rpaths(src)): args += ["-delete_rpath", r]
    if dst.endswith((".dylib", ".so")): args += ["-id", "@executable_path/../Frameworks/" + os.path.basename(dst)]
    if args: subprocess.run(["install_name_tool", *args, dst], **QUIET)

def main():
    shutil.rmtree(APP, ignore_errors=True)
    for d in (MACOS, FW, RES, PLUG): os.makedirs(d)
    for prog in ("pulseview", "sigrok-cli"):
        real = os.path.join(PREFIX, "bin", prog)
        adopt(real, os.path.join(MACOS, prog + "-bin"))
        subprocess.run(["cc", "-O2", "-o", os.path.join(MACOS, prog), os.path.join(HERE, "macos", "launcher.c")], check=True)
    qt = brew("qt")
    plugins = next(p for p in (sh(shutil.which("qmake") or qt + "/bin/qmake", "-query", "QT_INSTALL_PLUGINS").strip(), qt + "/share/qt/plugins",
                               brew() + "/share/qt/plugins") if os.path.isdir(p + "/platforms"))
    for rel in ("platforms/libqcocoa.dylib", "platforms/libqoffscreen.dylib", "styles/libqmacstyle.dylib",
                "imageformats/libqsvg.dylib", "iconengines/libqsvgicon.dylib"):
        found = [p for p in (os.path.join(plugins, rel), os.path.join(brew(), "share/qt/plugins", rel)) if os.path.exists(p)]
        if not found: sys.exit("no Qt plugin " + rel)
        adopt(os.path.realpath(found[0]), os.path.join(PLUG, rel))
    open(os.path.join(RES, "qt.conf"), "w").write("[Paths]\nPlugins = PlugIns\n")

    python = next(s for s in placed if "Python.framework" in s)          # .../Versions/3.x/Python
    ver = os.path.basename(os.path.dirname(python))
    lib = os.path.join(RES, "python", "lib", "python" + ver)
    drop = shutil.ignore_patterns("__pycache__", "test", "tests", "idlelib", "tkinter", "turtledemo", "ensurepip", "lib2to3",
                                  "site-packages", "config-*", "lib-dynload", "*.a", "*.o")
    src = os.path.join(os.path.dirname(python), "lib", "python" + ver)
    shutil.copytree(src, lib, ignore=drop)
    os.makedirs(lib + "/lib-dynload")
    for so in glob.glob(src + "/lib-dynload/*.so"):                       # the modules that need nothing more
        if all(system(d) or "Python.framework" in d for d in deps(so)) and "_test" not in so:
            adopt(os.path.realpath(so), os.path.join(lib, "lib-dynload", os.path.basename(so)))

    shutil.copytree(PREFIX + "/share/libsigrokdecode/decoders", RES + "/decoders", ignore=shutil.ignore_patterns("__pycache__"))
    os.makedirs(RES + "/firmware")
    shutil.copy(os.path.join(HERE, "board/logic-boole-16-gateware.bin"), RES + "/firmware/logic-boole-16-gateware.bin")
    shutil.copy(os.path.join(HERE, "get-firmware.sh"), RES)
    shutil.copytree(os.path.join(HERE, "licenses"), RES + "/licenses")
    kegs = sorted({m.group(1, 2) for m in (re.search(r"/Cellar/([^/]+)/([^/]+)/", src) for src in placed) if m})
    for name, ver_ in kegs:                                                # each library's own licence
        keg = os.path.join(brew(), "Cellar", name, ver_)
        for f in sorted(glob.glob(keg + "/LICEN[SC]E*") + glob.glob(keg + "/COPYING*") + glob.glob(keg + "/COPYRIGHT*")):
            if os.path.isfile(f): shutil.copy(f, "%s/licenses/%s-%s" % (RES, name, os.path.basename(f)))
    open(RES + "/licenses/libraries.txt", "w").write("Libraries inside, built by Homebrew (https://github.com/Homebrew/homebrew-core has "
        "the address of each one's source):\n" + "".join("  %s %s\n" % k for k in kegs))
    icons = os.path.join(HERE, "pulseview.iconset"); shutil.rmtree(icons, ignore_errors=True); os.makedirs(icons)
    png = os.path.join(HERE, "macos/icon.png")
    for s in (16, 32, 128, 256):
        for k, tag in ((1, ""), (2, "@2x")):
            subprocess.run(["sips", "-z", str(s * k), str(s * k), png, "--out", "%s/icon_%dx%d%s.png" % (icons, s, s, tag)], **QUIET)
    subprocess.run(["iconutil", "-c", "icns", icons, "-o", RES + "/pulseview.icns"], check=True)
    files = [os.path.join(r, f) for r, _, fs in os.walk(APP) for f in fs]
    macho = [f for f in files if not os.path.islink(f) and os.path.getsize(f) > 4 and is_macho(f)]
    need = max((tuple(map(int, m.split("."))) for f in macho
                for m in re.findall(r"(?:minos|LC_VERSION_MIN_MACOSX\n.*\n\s+version) ([\d.]+)", sh("otool", "-l", f))))
    minos = ".".join(map(str, need))
    plist = open(os.path.join(HERE, "macos/Info.plist")).read().replace("@VERSION@", VERSION).replace("@MINOS@", minos)
    open(os.path.join(APP, "Contents/Info.plist"), "w").write(plist)
    left = sorted({d for f in macho for d in deps(f) if not system(d) and not d.startswith("@executable_path")})
    if left: sys.exit("still pointing outside the app: %s" % left)
    main_program = os.path.join(MACOS, "pulseview")
    for f in macho:
        if f != main_program: subprocess.run(["codesign", "--force", "-s", "-", f], **QUIET)
    subprocess.run(["codesign", "--force", "-s", "-", APP], check=True)
    subprocess.run(["codesign", "--verify", "--deep", "--strict", APP], check=True)
    arch = os.uname().machine
    out = os.path.join(HERE, "dist", "PulseView-LB16-%s-macos-%s.zip" % (VERSION, "apple-silicon" if arch == "arm64" else "intel"))
    if os.path.exists(out): os.remove(out)
    subprocess.run(["ditto", "-c", "-k", "--keepParent", "--norsrc", APP, out], check=True)
    print("%s  %.0f MB  %d libraries  macOS %s or later" % (out, os.path.getsize(out) / 1e6, len(placed), minos))

main()
