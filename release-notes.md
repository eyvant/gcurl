| Platform | File |
|---|---|
| Windows 10/11 (x64), installer | `{prefix}-windows-x64-setup.exe` |
| Windows 10/11 (x64), portable | `{prefix}-windows-x64.zip` |
| Android 64-bit ARM (arm64-v8a) | `{prefix}-android-arm64-v8a.apk` |
| Linux (x64, glibc 2.39+, GTK 3) | `{prefix}-linux-x64.tar.gz` |

**Windows:** run the installer, or unzip the portable package anywhere and run `{product}.exe`. The app has no code signature yet, so SmartScreen may warn on the first start: *More info → Run anyway*.

**Android:** allow installing from your browser or file manager when asked. Updates install over this version only if signed with the same key; the certificate's SHA-256 is `3ec591f7f3183eb69c3bc7bfc775e197b16ce128ca37266774b8cd343a3b23e6`.

**Linux:** unpack anywhere and run `{product}/{product}`. It needs GTK 3, which mainstream desktops have.

Built from {commit}. Checksums are in `SHA256SUMS`.
