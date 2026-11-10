#!/usr/bin/env python3
"""Build release packages for Android and/or Windows into dist/.

The version comes from pubspec.yaml. The current git commit is passed the same
way CI does (--dart-define=GIT_COMMIT=<sha>), so the app's sidebar footer shows
it. Files are named gcurl-<version>-<hash>-<platform>, with -dirty added to the
hash, in the file names and in the app, when the working tree has uncommitted
changes.

Usage: python tool/build.py [all|android|windows]
"""

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
ANDROID_ABIS = ("arm64-v8a", "armeabi-v7a", "x86_64")


def warn(message: str) -> None:
    print(f"WARNING: {message}", file=sys.stderr)


def git(*args: str) -> str:
    return subprocess.run(
        ["git", *args], cwd=ROOT, check=True, capture_output=True, text=True
    ).stdout.strip()


def flutter(*args: str) -> None:
    # shutil.which resolves flutter.bat on Windows.
    executable = shutil.which("flutter")
    if executable is None:
        sys.exit("flutter was not found on PATH")
    subprocess.run([executable, *args], cwd=ROOT, check=True)


def read_version() -> str:
    pubspec = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    match = re.search(r"^version:\s*([^+\s]+)", pubspec, re.MULTILINE)
    if match is None:
        sys.exit("No version found in pubspec.yaml")
    return match.group(1)


def build_android(prefix: str, commit_define: str) -> list[Path]:
    if not (ROOT / "android" / "key.properties").exists():
        warn("No android/key.properties: APKs will be signed with the debug key.")
    flutter("build", "apk", "--release", "--split-per-abi", commit_define)
    outputs = []
    for abi in ANDROID_ABIS:
        source = ROOT / "build/app/outputs/flutter-apk" / f"app-{abi}-release.apk"
        target = DIST / f"{prefix}-android-{abi}.apk"
        shutil.copy2(source, target)
        outputs.append(target)
    return outputs


def build_windows(prefix: str, commit_define: str) -> list[Path]:
    # Flutter reuses this bundle across incremental builds without redoing the
    # icon-font subset, so an icon first used since the last build would be
    # missing from the package. Removing it forces the bundle to be rebuilt.
    shutil.rmtree(ROOT / "build/flutter_assets", ignore_errors=True)
    flutter("build", "windows", "--release", commit_define)
    archive = shutil.make_archive(
        str(DIST / f"{prefix}-windows-x64"),
        "zip",
        ROOT / "build/windows/x64/runner/Release",
    )
    return [Path(archive)]


def main() -> None:
    parser = argparse.ArgumentParser(description="Build gcurl release packages into dist/.")
    parser.add_argument("target", nargs="?", default="all", choices=("all", "android", "windows"))
    target = parser.parse_args().target

    commit = git("rev-parse", "HEAD")
    # Seven characters, the same as the sidebar footer (BuildInfo.shortCommit).
    build_hash = commit[:7]
    if git("status", "--porcelain"):
        warn("Uncommitted changes: the build will not match the commit it reports.")
        build_hash += "-dirty"
        # The app shows this marker too (BuildInfo.shortCommit keeps it).
        commit += "-dirty"

    prefix = f"gcurl-{read_version()}-{build_hash}"
    commit_define = f"--dart-define=GIT_COMMIT={commit}"
    DIST.mkdir(exist_ok=True)
    print(f"Building {prefix} ({target})", flush=True)

    outputs = []
    if target in ("all", "android"):
        outputs += build_android(prefix, commit_define)
    if target in ("all", "windows"):
        outputs += build_windows(prefix, commit_define)

    print("\nBuilt:")
    for path in outputs:
        print(f"  {path}")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as e:
        sys.exit(f"Command failed with exit code {e.returncode}: {e.cmd}")
