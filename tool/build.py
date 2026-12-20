#!/usr/bin/env python3
"""Build gcurl's release packages from this checkout into dist/ (or --out), with the tools on
PATH.

It knows nothing of where it runs: tool/release.py (eyvant/release-kit) decides that.

Windows: a zip of the app folder and a setup.exe built from windows/installer.iss with
Inno Setup 6 (winget install JRSoftware.InnoSetup). The VC++ runtime is in both
(windows/CMakeLists.txt). Neither has a code signature, so SmartScreen may warn.

Android: one APK, arm64-v8a only (the 32-bit and x86_64 APKs tripled the build time for few
users), signed with the release key named in android/key.properties (see
android/app/build.gradle.kts). Without that key this stops: an APK signed with another key
cannot update the installed app. --debug-signed signs it with the debug key instead, for
whoever holds the release key to sign it again.

Linux (on Linux): a tar.gz of the app folder, as gcurl/. It runs on the glibc it was built with
or newer.

The version comes from pubspec.yaml. The commit is passed as --dart-define=GIT_COMMIT=<sha>,
so the app's sidebar footer shows it. Files are named gcurl-<version>-<hash>-<platform>, with
-dirty added to the hash, in the file names and in the app, when the working tree has
uncommitted changes; --prefix replaces gcurl-<version>-<hash>.

Usage: python tool/build.py [all|windows|android|linux|test] [--prefix NAME] [--out DIR]
"all" is what this computer builds: on Windows the installer, the zip and the APK; on Linux
the tar.gz. "test" runs flutter analyze and flutter test.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tarfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
PRODUCT = "gcurl"


def git(*args: str) -> str:
    return subprocess.run(
        ["git", *args], cwd=ROOT, check=True, capture_output=True, text=True
    ).stdout.strip()


def run(*args: str) -> None:
    # shutil.which resolves flutter.bat on Windows.
    executable = shutil.which(args[0])
    if executable is None:
        sys.exit(f"{args[0]} was not found on PATH")
    subprocess.run([executable, *args[1:]], cwd=ROOT, check=True)


def read_version() -> str:
    pubspec = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    match = re.search(r"^version:\s*([^+\s]+)", pubspec, re.MULTILINE)
    if match is None:
        sys.exit("No version found in pubspec.yaml")
    return match.group(1)


def flutter_build(platform: str, commit: str, *extra: str) -> None:
    # Flutter reuses this bundle across incremental builds without redoing the icon-font
    # subset, so an icon first used since the last build would be missing from the package.
    # Removing it forces the bundle to be rebuilt.
    shutil.rmtree(ROOT / "build/flutter_assets", ignore_errors=True)
    run("flutter", "pub", "get", "--enforce-lockfile")
    run("flutter", "build", platform, "--release", f"--dart-define=GIT_COMMIT={commit}", *extra)


def find_iscc() -> str:
    """The Inno Setup compiler, from PATH or its default install folders."""
    found = shutil.which("iscc")
    if found:
        return found
    # A per-user install goes under Programs\, a machine-wide one does not.
    for variable, folder in (("LOCALAPPDATA", "Programs/Inno Setup 6"),
                             ("ProgramFiles(x86)", "Inno Setup 6"),
                             ("ProgramFiles", "Inno Setup 6")):
        candidate = Path(os.environ.get(variable, "")) / folder / "ISCC.exe"
        if os.environ.get(variable) and candidate.exists():
            return str(candidate)
    sys.exit("Inno Setup 6 was not found: winget install JRSoftware.InnoSetup")


def build_windows(prefix: str, version: str, commit: str) -> list[Path]:
    iscc = find_iscc()
    # The build copies files into this folder but never removes one, and both packages take
    # every file there, so a file an earlier build left would ship: start empty.
    bundle = ROOT / "build/windows/x64/runner/Release"
    shutil.rmtree(bundle, ignore_errors=True)
    flutter_build("windows", commit)
    archive = shutil.make_archive(str(DIST / f"{prefix}-windows-x64"), "zip", bundle)
    name = f"{prefix}-windows-x64-setup"
    subprocess.run(
        [iscc, "/Qp", f"/DAppVersion={version}", f"/DSourceDir={bundle}",
         f"/DOutputDir={DIST}", f"/DOutputName={name}", str(ROOT / "windows/installer.iss")],
        check=True,
    )
    return [DIST / f"{name}.exe", Path(archive)]


def build_android(prefix: str, commit: str, debug_signed: bool) -> list[Path]:
    if not debug_signed and not (ROOT / "android/key.properties").exists():
        sys.exit("android/key.properties is missing: no release key to sign the APK with "
                 "(see android/app/build.gradle.kts), or --debug-signed")
    flutter_build("apk", commit, "--split-per-abi", "--target-platform", "android-arm64")
    target = DIST / f"{prefix}-android-arm64-v8a.apk"
    shutil.copy2(ROOT / "build/app/outputs/flutter-apk/app-arm64-v8a-release.apk", target)
    return [target]


def build_linux(prefix: str, commit: str) -> list[Path]:
    bundle = ROOT / "build/linux/x64/release/bundle"
    shutil.rmtree(bundle, ignore_errors=True)
    flutter_build("linux", commit)
    target = DIST / f"{prefix}-linux-x64.tar.gz"
    with tarfile.open(target, "w:gz") as archive:
        archive.add(bundle, arcname=PRODUCT)
    return [target]


def run_tests() -> None:
    run("flutter", "pub", "get", "--enforce-lockfile")
    run("flutter", "analyze")
    run("flutter", "test")


TARGETS = ("windows", "android", "linux")
HERE = {"win32": ("windows", "android"), "linux": ("linux",)}


def main() -> None:
    parser = argparse.ArgumentParser(description="Build gcurl release packages into dist/.")
    parser.add_argument("target", nargs="?", default="all", choices=("all", "test", *TARGETS))
    parser.add_argument("--prefix", help="start of the file names, instead of the version and commit")
    parser.add_argument("--out", type=Path, help="where the packages go, instead of dist/")
    parser.add_argument("--debug-signed", action="store_true",
                        help="android: sign with the debug key (to be signed again)")
    args = parser.parse_args()
    if args.out is not None:
        global DIST
        DIST = args.out.resolve()
    if args.target == "test":
        run_tests()
        return

    version = read_version()
    commit = git("rev-parse", "HEAD")
    # Seven characters, the same as the sidebar footer (BuildInfo.shortCommit).
    build_hash = commit[:7]
    if git("status", "--porcelain"):
        print("WARNING: uncommitted changes: the build will not match the commit it names.",
              file=sys.stderr)
        build_hash += "-dirty"
        # The app shows this marker too (BuildInfo.shortCommit keeps it).
        commit += "-dirty"
    prefix = args.prefix or f"{PRODUCT}-{version}-{build_hash}"
    DIST.mkdir(parents=True, exist_ok=True)

    outputs = []
    for name in TARGETS:
        if args.target == name or (args.target == "all" and name in HERE.get(sys.platform, ())):
            print(f"Building {prefix} ({name})", flush=True)
            if name == "windows":
                outputs += build_windows(prefix, version, commit)
            elif name == "android":
                outputs += build_android(prefix, commit, args.debug_signed)
            else:
                outputs += build_linux(prefix, commit)

    print("\nBuilt:")
    for path in outputs:
        print(f"  {path}  ({path.stat().st_size / 1e6:.1f} MB)")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as e:
        sys.exit(f"Command failed with exit code {e.returncode}: {e.cmd}")
