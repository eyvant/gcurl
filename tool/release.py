#!/usr/bin/env python3
"""Build and publish a gcurl release with eyvant/release-kit, at the revision release.toml names.

    python tool/release.py tag        # tests, then the tag v<version> on GitHub
    python tool/release.py build      # every platform of the tag into dist/v<version>/
    python tool/release.py release    # publish them as the tag's GitHub Release

See release-kit's README.md for where each platform is built and how. RELEASE_KIT names a
local checkout of it instead (while changing the tool).
"""

import io
import os
import shutil
import subprocess
import sys
import tarfile
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RELEASE_KIT = "ssh://git@github-eyvant/eyvant/release-kit.git"
CACHE = Path(os.environ.get("LOCALAPPDATA", Path.home())) / "eyvant-release"


def kit() -> Path:
    if os.environ.get("RELEASE_KIT"):
        return Path(os.environ["RELEASE_KIT"])
    revision = tomllib.loads((ROOT / "release.toml").read_text(encoding="utf-8"))["kit"]
    folder = CACHE / "kit" / revision
    if not (folder / "release_kit.py").exists():
        mirror = CACHE / "release-kit.git"
        if mirror.exists():
            subprocess.run(["git", "--git-dir", str(mirror), "fetch", "-q", "--prune", "origin"],
                           check=True)
        else:
            subprocess.run(["git", "clone", "-q", "--mirror", RELEASE_KIT, str(mirror)], check=True)
        archive = subprocess.run(["git", "--git-dir", str(mirror), "archive", "--format=tar",
                                  revision], check=True, capture_output=True).stdout
        temp = folder.parent / f"{revision}.tmp"
        shutil.rmtree(temp, ignore_errors=True)
        with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
            tar.extractall(temp, filter="data")
        temp.rename(folder)
    return folder


if __name__ == "__main__":
    sys.path.insert(0, str(kit()))
    import release_kit  # noqa: E402

    release_kit.main(ROOT)
