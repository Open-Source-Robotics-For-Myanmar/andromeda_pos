# Flutter App ကို Embedded ARM64 Linux Device ပေါ် တပ်ဆင်ရန် Host Setup လမ်းညွှန်

ဒီစာရွက်စာတမ်းက Flutter project ကို **embedded ARM64 Linux device**
(ဥပမာ RK3568 Debian device) ပေါ် တပ်ဆင်ချင်တဲ့သူတွေအတွက်
**host (Linux PC) ပေါ်မှာ Flutter SDK, `flutter-elinux`, cross-compile
toolchain, target sysroot တွေကို အစအဆုံး setup လုပ်နည်း** နဲ့
**Flutter project ကို ဘယ်လိုတည်ဆောက်/build လုပ်ရမလဲ** ဆိုတာကို
အဆင့်ဆင့် ရှင်းပြထားပါတယ်။

> ဒီ guide ကို လက်ရှိ workspace မှာ အောင်မြင်စွာ အသုံးပြုထားတဲ့
> command တွေနဲ့ version တွေအပေါ် အခြေခံထားပါတယ်:
> - Host: Ubuntu 22.04 x86_64
> - `flutter-elinux`: commit `b6644ab1c0afb3747433a805bc0887c786d9def9`
> - Bundled Flutter: `3.50.0` (revision `ab2912035e`)
> - Dart: `3.14.0`
> - eLinux engine revision: `371f77202a73e8dff57a8b3bff75bca55c090aee`
> - Target: RK3568 / Debian 11 (bullseye) / `aarch64` / GBM backend
>
> Device ကို deploy လုပ်တဲ့အပိုင်းကို သီးခြား
> [`02_DEPLOY_ADB.md`](../02_DEPLOY_ADB.md) မှာ ဖတ်ပါ။

---

## 0. အကျဉ်းချုပ် — ဘာတွေလိုအပ်မလဲ

Flutter ကို embedded Linux device ပေါ် run ဖို့ **device ပေါ်မှာ Flutter
SDK သို့မဟုတ် Android runtime တင်စရာ မလိုပါဘူး**။ Host ပေါ်မှာ
cross-compile လုပ်ပြီး ထွက်လာတဲ့ **bundle** ကို device ဆီ ကူးထည့်ရုံပါပဲ။

```text
Linux Host (x86_64)                                 Target Device (ARM64)
─────────────────────────────────────────────       ────────────────────────────
flutter-elinux SDK + Flutter framework      ──▶     /opt/andromeda_pos/
  ├─ Dart / AOT compiler (gen_snapshot)               ├─ andromeda_pos
  ├─ eLinux engine artifacts (GBM/Wayland/X11)        ├─ lib/libapp.so
  └─ CMake runner (C++ embedder)                      ├─ lib/libflutter_elinux_gbm.so
                                                       ├─ lib/libflutter_engine.so
Host clang + lld + target sysroot  ──────────▶        └─ data/...
  └─ cross-compile / link ARM64 runner                 │
                                                       ▼
Device runtime libraries                            DRM/KMS + GBM + EGL/GLES
  (libdrm, libgbm, EGL, GLES, libinput, ...)         + touch input
                                                       │
                                                       ▼
                                                  systemd (သို့မဟုတ် အခြား
                                                  init/autostart) ကနေ launch
```

လိုအပ်တဲ့ အစိတ်အပိုင်းများ:

1. **Host packages** — git, curl, clang, lld, cmake, ninja, pkg-config, host EGL/GLES dev libs
2. **`flutter-elinux` repository** — Flutter for Embedded Linux CLI + patch
3. **Flutter framework** — `flutter-elinux` က သူ့ဘာသာ auto clone လုပ်ပေးတယ်
   (သို့မဟုတ် manual clone လုပ်နိုင်တယ်)
4. **eLinux engine artifacts** — GitHub release ကနေ auto download လုပ်တယ်
   (သို့မဟုတ် manual download/precache လုပ်နိုင်တယ်)
5. **Target ARM64 sysroot** — `DMG10600C101-40WTCZOS-1.img` ထဲက
   `rootfs.img` ကို `.sysroot/target` မှာ extract လုပ်ထားတဲ့ root filesystem
6. **Target C++ headers/libs** — ဒီ DMG rootfs ထဲမှာ Debian 11 Bullseye ရဲ့
   GCC 10 dev packages (`g++-10`, `libstdc++-10-dev`, `libgcc-10-dev`) တွေ
   install ပြီးသားပါလို့ သီးခြား `cross-sysroot` မလိုပါဘူး
7. **Project** — `flutter-elinux create --platforms=elinux .` နဲ့
   `elinux/` platform folder ဖန်တီးထားတဲ့ Flutter app

---

## 1. Host Prerequisites (Ubuntu/Debian x86_64)

Ubuntu 22.04 (သို့မဟုတ် ဆင်တူ Debian/Ubuntu 64-bit Linux) ကို သုံးပါ။
Disk space အနည်းဆုံး ~8–10 GB လိုအပ်ပါတယ် (Flutter SDK + build cache +
engine artifacts + build output)။

```bash
sudo apt-get update
sudo apt-get install -y \
  git curl wget unzip tar xz-utils ca-certificates \
  clang lld cmake ninja-build pkg-config \
  libegl1-mesa-dev libgles2-mesa-dev \
  python3 file \
  fuse2fs e2fsprogs
```

- `clang`, `lld` — ARM64 target ကို host ကနေ cross-compile/link လုပ်ဖို့
- `cmake`, `ninja-build`, `pkg-config` — Flutter eLinux runner ကို build ဖို့
- `libegl1-mesa-dev`, `libgles2-mesa-dev` — `flutter-elinux doctor` က
  host ပေါ်မှာ `egl`, `glesv2` ရှိမရှိ စစ်တာမို့ လိုပါတယ်
- `e2fsprogs` (`debugfs`) — target `rootfs.img` ကို inspect/extract ဖို့
  (`fuse2fs` က read-only mount လုပ်ချင်ရင် optional)

စစ်ဆေးရန်:

```bash
git --version
clang++ --version
ld.lld --version
cmake --version
ninja --version
pkg-config --version
pkg-config --exists egl && echo "EGL dev OK"
pkg-config --exists glesv2 && echo "GLESv2 dev OK"
```

---

## 2. `flutter-elinux` SDK ကို Install လုပ်ခြင်း

### 2.1 Clone လုပ်ခြင်း

လက်ရှိ workspace မှာ `00_setup_dwin_lcd_device/prepare_sdks.sh` က
`00_setup_dwin_lcd_device/.sdk/flutter-elinux` (နဲ့ `.sdk/flutter`) ကို
ပြင်ဆင်ပေးထားပါတယ်။ `00_setup_dwin_lcd_device/.sdk/` က git ignore
ထားတာမို့ အသစ် checkout လုပ်ရင် script ကို အရင် run ပါ။

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
./00_setup_dwin_lcd_device/prepare_sdks.sh

export PATH="$PWD/00_setup_dwin_lcd_device/.sdk/flutter-elinux/bin:$PATH"
flutter-elinux --version
```

- Official repo: <https://github.com/flutter-elinux/flutter-elinux>
- အကယ်၍ `/opt/flutter-elinux` ထဲ install လုပ်ချင်ရင်:

```bash
sudo git clone https://github.com/flutter-elinux/flutter-elinux.git /opt/flutter-elinux
echo 'export PATH=/opt/flutter-elinux/bin:$PATH' >> ~/.bashrc
source ~/.bashrc
flutter-elinux --version
```

### 2.2 First Run မှာ Flutter နဲ့ Engine Artifacts Auto Download ဖြစ်ခြင်း

`flutter-elinux --version` (သို့မဟုတ် ပထမဆုံး `flutter-elinux` command)
ကို run လိုက်တာနဲ့ wrapper script (`bin/internal/shared.sh`) က
အောက်ပါအလုပ်တွေကို အလိုအလျောက် လုပ်ပါတယ်:

1. **Flutter framework clone** — `bin/internal/flutter.version` မှာ သတ်မှတ်ထားတဲ့
   version (`ab2912035e...`, tag `3.50.0`) ကို
   `https://github.com/flutter/flutter.git` ကနေ
   `<flutter-elinux>/flutter` ထဲ `--depth=1` နဲ့ clone လုပ်ပါတယ်။
2. `flutter-elinux` tool ရဲ့ pub dependencies တွေကို pub.dev ကနေ
   `pub upgrade` လုပ်ပြီး `bin/cache/flutter-elinux.snapshot` ကို compile လုပ်ပါတယ်။
3. Build/run လုပ်တဲ့အခါ eLinux engine artifacts ကို
   `https://github.com/flutter-elinux/flutter-embedded-linux/releases`
   ရဲ့ `<engine-short-revision>/` အောက်ကနေ download လုပ်ပြီး
   `flutter/bin/cache/artifacts/engine/` ထဲ ထည့်ပါတယ်။
   လက်ရှိ engine revision `371f77202a...` အတွက် download URLs:
   - `https://github.com/flutter-elinux/flutter-embedded-linux/releases/download/371f77202a/elinux-common.zip`
   - `https://github.com/flutter-elinux/flutter-embedded-linux/releases/download/371f77202a/elinux-arm64-debug.zip`
   - `https://github.com/flutter-elinux/flutter-embedded-linux/releases/download/371f77202a/elinux-arm64-profile.zip`
   - `https://github.com/flutter-elinux/flutter-embedded-linux/releases/download/371f77202a/elinux-arm64-release.zip`
   - (x64 host အတွက် `elinux-x64-debug/profile/release.zip` များလည်း ရှိပါတယ်)

Engine artifacts ကို အရင်ဆွဲထားချင်ရင်:

```bash
export PATH="$PWD/00_setup_dwin_lcd_device/.sdk/flutter-elinux/bin:$PATH"
flutter-elinux precache --elinux -v
```

စစ်ဆေးရန်:

```bash
ls -la 00_setup_dwin_lcd_device/.sdk/flutter/bin/cache/artifacts/engine/
# ဥပမာ: elinux-common, elinux-arm64-debug, elinux-arm64-profile,
#        elinux-arm64-release, elinux-x64-release, linux-x64 ...
```

အောက်ပါ error မျိုးတွေ့ရင်:

- **`fatal: unable to access 'https://github.com/...'`** — network/proxy စစ်ပါ။
  Corporate proxy ရှိရင် `git config --global http.proxy ...` သတ်မှတ်ပါ။
- **`<flutter-elinux>/flutter is not a git directory`** — clone မပြီးဘဲ ကျန်နေတဲ့
  `<flutter-elinux>/flutter` ကို ဖျက်ပြီး `flutter-elinux --version` ပြန် run ပါ။
- **GitHub release download မရ** — နောက်က URL တွေကို browser/curl နဲ့
  manual download လုပ်ပြီး zip ကို သက်ဆိုင်ရာ directory ထဲ unzip ပါ:
  - `elinux-common.zip` → `flutter/bin/cache/artifacts/engine/elinux-common/`
  - `elinux-arm64-release.zip` → `flutter/bin/cache/artifacts/engine/elinux-arm64-release/`
  - စသည်။
  - သို့မဟုတ် `ELINUX_ENGINE_BASE_LOCAL_DIRECTORY=/path/to/zips` environment
    variable ပေးပြီး offline သုံးနိုင်ပါတယ်။
- **`ELINUX_ENGINE_BASE_URL`** — mirror URL ကို ပြောင်းချင်ရင် ဒီ env var ကို သုံးနိုင်ပါတယ်။

### 2.3 `flutter-elinux doctor` စစ်ဆေးခြင်း

```bash
export PATH="$PWD/00_setup_dwin_lcd_device/.sdk/flutter-elinux/bin:$PATH"
flutter-elinux doctor -v
```

မျှော်မှန်းရလဒ်:

```text
[✓] eLinux toolchain - develop for embedded Linux devices
    • Ubuntu clang version ...
    • cmake version ...
    • pkg-config version ...
```

- Android/Chrome/Windows warning တွေက ဒီ setup အတွက် မသက်ဆိုင်ပါဘူး။
- `eLinux toolchain` မှာ `egl`/`glesv2` missing ဖြစ်နေရင်:
  ```bash
  sudo apt-get install -y libegl1-mesa-dev libgles2-mesa-dev
  ```
- `clang++`, `cmake`, `pkg-config` missing ဖြစ်နေရင် section 1 ကို ပြန် run ပါ။

### 2.4 Environment ကို အမြဲသုံးနိုင်အောင် သိမ်းခြင်း

```bash
echo 'export PATH=/home/mr_robot/Desktop/Git2/embedded_devices/flutter_app/00_setup_dwin_lcd_device/.sdk/flutter-elinux/bin:$PATH' >> ~/.bashrc
source ~/.bashrc
which flutter-elinux
```

> Note: Host မှာ သီးခြား standard Flutter SDK (`~/flutter/bin/flutter`)
> ရှိနေရင် `flutter` နဲ့ `flutter-elinux` ကို ရောမသုံးပါနဲ့။
> eLinux build အတွက် `flutter-elinux` ကိုပဲ သုံးပါ။
> Unit test/analyze အတွက် standard `flutter` ကို သုံးနိုင်ပေမယ့်
> eLinux project ကို build လုပ်တဲ့အခါ `flutter-elinux` ပဲ သုံးပါ။

---

## 3. Flutter Project တည်ဆောက်ခြင်း (eLinux platform)

### 3.1 Project အသစ် ဖန်တီးခြင်း

```bash
cd ~/projects
flutter-elinux create --platforms=elinux my_app
cd my_app
flutter-elinux pub get
```

`flutter-elinux create` က standard Flutter project အပြင် **`elinux/`**
platform folder ကိုပါ ဖန်တီးပေးပါတယ်။

### 3.2 ရှိပြီးသား Flutter project မှာ eLinux platform ထည့်ခြင်း

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
flutter-elinux create --platforms=elinux .
flutter-elinux pub get
```

- `flutter-elinux create --platforms=elinux .` က ရှိပြီးသား Dart/source ဖိုင်တွေကို
  မဖျက်ဘဲ လိုအပ်တဲ့ `elinux/` platform ဖိုင်တွေကို ဖန်တီး/ပြန်ပြည့်စုံစေပါတယ်။
- `elinux/` ထဲမှာ ရှိမယ့် အဓိကဖိုင်များ:
  ```text
  elinux/
  ├── CMakeLists.txt
  ├── .gitignore
  ├── runner/
  │   ├── CMakeLists.txt
  │   ├── main.cc
  │   ├── flutter_window.cc / .h
  │   ├── flutter_embedder_options.h
  │   └── command_options.h
  ├── flutter/
  │   ├── CMakeLists.txt
  │   ├── generated_plugin_registrant.cc / .dart / .h
  │   ├── generated_plugins.cmake
  │   └── ephemeral/          ← build လုပ်တဲ့အခါ generate ဖြစ်တဲ့ cache
  └── .gitignore
  ```
- `elinux/flutter/ephemeral/` ကို commit မလုပ်ပါနဲ့။ `elinux/CMakeLists.txt` နဲ့
  `elinux/runner/` တို့ကို project ထဲ ထိန်းသိမ်းထားပါ။
- နောက်ပိုင်း platform folder ပျက်သွားရင် `flutter-elinux create --platforms=elinux .`
  ကို ပြန် run နိုင်ပါတယ်။

### 3.3 Flutter Project ရဲ့ လိုအပ်ချက်များ

- **`pubspec.yaml`**:
  - `environment.sdk` က သုံးထားတဲ့ Flutter/Dart version နဲ့ ကိုက်ရမယ်။
    လက်ရှိ Flutter 3.50.0 / Dart 3.14.0 အတွက် ဥပမာ:
    ```yaml
    environment:
      sdk: '>=3.14.0 <3.15.0'
    ```
  - Pure Dart packages (ဥပမာ `cryptography`) က eLinux မှာ ရပါတယ်။
  - Platform plugin လိုတဲ့ package တွေက eLinux support ရှိမရှိ စစ်ပါ။
    eLinux plugins များကို <https://github.com/flutter-elinux/flutter-elinux-plugins>
    မှာ ရှာနိုင်ပါတယ်။ Android/iOS/Linux-desktop-only plugin တွေက
    `MissingPluginException` ဖြစ်နိုင်ပါတယ်။ eLinux အတွက် plugin အသစ်ထည့်ပြီးရင်
    `flutter-elinux create --platforms=elinux .` ပြန် run ပြီး plugin registrant
    ကို update လုပ်ပါ။
- **Fonts/Assets**:
  - Device မှာ Myanmar system font မရှိတာမျိုးအတွက် font ကို app ထဲ bundle လုပ်ပါ:
    ```yaml
    flutter:
      uses-material-design: true
      fonts:
        - family: NotoSansMyanmar
          fonts:
            - asset: assets/fonts/NotoSansMyanmarUI-Regular.otf
            - asset: assets/fonts/NotoSansMyanmarUI-Bold.otf
              weight: 700
    ```
  - Build ပြီးရင် font ဖိုင်တွေက `data/flutter_assets/assets/fonts/` ထဲ
    ရောက်သွားပြီး `FontManifest.json` မှာ ပါလာမယ်။
- **On-screen keyboard**:
  - Device မှာ GBoard/IBus/Fcitx/X11 IME မရှိနိုင်တာမို့ app ထဲက
    in-app keyboard (ဥပမာ `lib/widgets/floating_keyboard.dart`) ကို
    `MaterialApp.builder` နဲ့ ချိတ်ထားပါ။
  - Text input အားလုံး အတွက် platform IME ကို မမှီခိုပါနဲ့။
- **Data storage**:
  - Embedded device မှာ writable path ကို compile-time define နဲ့ ပေးပါ:
    ```dart
    const posDataDir = String.fromEnvironment(
      'POS_DATA_DIR',
      defaultValue: '',
    );
    ```
  - Build လုပ်တဲ့အခါ `--dart-define=POS_DATA_DIR=/userdata/andromeda_pos`
    ပေးပြီး service user က ရေးနိုင်တဲ့ directory ဖြစ်ရပါမယ်။
  - လက်ရှိ app မှာ:
    - `/userdata/andromeda_pos/pos_data.json` — POS database
    - `/userdata/andromeda_pos/keyboard_prefs.json` — keyboard language/position
- **Host checks**:
  ```bash
  flutter-elinux analyze
  flutter-elinux test
  ```
  (Platform channel plugin မပါတဲ့ pure Dart test တွေဆိုရင် standard
  `flutter analyze` / `flutter test` နဲ့လည်း run နိုင်ပါတယ်။)

---

## 4. Target Sysroot ပြင်ဆင်ခြင်း (ARM64 Linux Rootfs)

Cross-compile လုပ်ဖို့ target device ရဲ့ root filesystem ကို sysroot
အနေနဲ့ ပေးရပါတယ်။ Device ပေါ်ကို တိုက်ရိုက် မဝင်ဘဲ
`00_setup_dwin_lcd_device/DMG10600C101-40WTCZOS-1.img` ထဲက `rootfs.img` ကို
host ပေါ်မှာ `debugfs` နဲ့ extract လုပ်ပြီး သုံးပါတယ်။

အသေးစိတ်ကို
[`../01_use_dockerimages_to_build_flutterapp/00_prepare_target_sysroot.md`](../01_use_dockerimages_to_build_flutterapp/00_prepare_target_sysroot.md)
မှာ ကြည့်နိုင်ပါတယ်။

### 4.1 Rootfs Image ရယူခြင်း

`DMG10600C101-40WTCZOS-1.img` က RK3568 အတွက် Rockchip `RKFW`/`RKAF`
firmware ဖြစ်ပြီး Debian 11 (bullseye) `aarch64` rootfs ပါပါတယ်။
Image ကို မပြင်ဘဲ `rootfs` partition ကို `/tmp/opencode/dmg-extract/rootfs.img`
ဆီ ထုတ်ပါ:

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
mkdir -p /tmp/opencode/dmg-extract

python3 - <<'PY'
import struct
from pathlib import Path

img = Path("00_setup_dwin_lcd_device/DMG10600C101-40WTCZOS-1.img")
out = Path("/tmp/opencode/dmg-extract")
out.mkdir(parents=True, exist_ok=True)

with img.open("rb") as f:
    rkfw = f.read(0x66)
    assert rkfw[:4] == b"RKFW", "not an RKFW image"
    image_off, image_len = struct.unpack_from("<II", rkfw, 0x21)
    f.seek(image_off)
    rkaf = f.read(0x800)
    assert rkaf[:4] == b"RKAF", "RKAF header not found"
    count = struct.unpack_from("<I", rkaf, 0x88)[0]
    for i in range(count):
        p = 0x8C + i * 0x70
        name = rkaf[p:p+32].split(b"\0", 1)[0].decode()
        filename = rkaf[p+32:p+92].split(b"\0", 1)[0].decode()
        pos, nand_addr, padded_size, size = struct.unpack_from(
            "<IIII", rkaf, p + 0x60
        )
        print(f"{name:12} {filename:20} offset={image_off + pos:#x} size={size}")
        if name != "rootfs":
            continue
        f.seek(image_off + pos)
        with (out / filename).open("wb") as dst:
            remaining = size
            while remaining:
                chunk = f.read(min(8 << 20, remaining))
                if not chunk:
                    raise EOFError(filename)
                dst.write(chunk)
                remaining -= len(chunk)
PY

file /tmp/opencode/dmg-extract/rootfs.img
```

မျှော်မှန်းရလဒ်:

```text
rootfs       rootfs.img           offset=0x52de226 size=3593469952
/tmp/opencode/dmg-extract/rootfs.img: Linux rev 1.0 ext4 filesystem data, ...
```

### 4.2 Extract လုပ်ပြီး Target Sysroot ထားခြင်း

`debugfs` ကို သုံးပြီး `rootfs.img` ကို mount မလုပ်ဘဲ files အားလုံးကို
`00_setup_dwin_lcd_device/.sysroot/target/` ထဲ ထုတ်ပါ:

```bash
SYSROOT="$PWD/00_setup_dwin_lcd_device/.sysroot"
rm -rf "$SYSROOT/target"
mkdir -p "$SYSROOT/target"

debugfs -R "rdump / $SYSROOT/target" \
  /tmp/opencode/dmg-extract/rootfs.img \
  > /tmp/opencode/dmg-extract/rdump.log 2>&1

du -sh "$SYSROOT/target"
```

- `debugfs` ကို non-root user အနေနဲ့ run ရင် log ထဲမှာ
  `Operation not permitted while changing ownership` warning များ
  ပါနိုင်ပါတယ်။ Files နဲ့ symlink များကို ဆက်ထုတ်ပေးတာမို့ build
  အတွက် အဆင်ပြေပါတယ်။
- `rootfs.img` ကို ဖျက်ပြီးရင် လိုအပ်တာက `.sysroot/target/` ထဲက
  files များပဲ ဖြစ်ပါတယ်။
- DMG rootfs ထဲမှာ Debian 11 Bullseye ရဲ့ `g++-10`, `libstdc++-10-dev`,
  `libgcc-10-dev`, `libc6-dev`, `libdrm-dev`, `libegl1-mesa-dev`,
  `libgles2-mesa-dev` တွေ install ပြီးသားပါလို့ သီးခြား `cross-sysroot`
  သို့မဟုတ် `.deb` download မလိုပါဘူး။

### 4.3 Check လုပ်ခြင်း

```bash
TARGET_SYSROOT="$PWD/00_setup_dwin_lcd_device/.sysroot/target"

grep PRETTY_NAME "$TARGET_SYSROOT/etc/os-release"
test -f "$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu/libstdc++.so.6"
test -f "$TARGET_SYSROOT/usr/include/c++/10/iostream"
test -f "$TARGET_SYSROOT/usr/include/aarch64-linux-gnu/c++/10/bits/c++config.h"
test -f "$TARGET_SYSROOT/usr/lib/gcc/aarch64-linux-gnu/10/crtbeginS.o"
test -f "$TARGET_SYSROOT/usr/include/EGL/egl.h"
test -f "$TARGET_SYSROOT/usr/include/GLES2/gl2.h"
test -f "$TARGET_SYSROOT/usr/include/libdrm/drm.h"
test -f "$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu/libEGL.so"
test -f "$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu/libGLESv2.so"
test -f "$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu/libgbm.so.1"
test -f "$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu/libdrm.so.2"
echo "target sysroot OK"
```

မျှော်မှန်းရလဒ်:

```text
PRETTY_NAME="Debian GNU/Linux 11 (bullseye)"
target sysroot OK
```

`00_setup_dwin_lcd_device/.sysroot/` က `flutter_app/.gitignore` ထဲမှာ ignore
လုပ်ထားပြီး `.gitkeep` တစ်ခုတည်းကိုပဲ track လုပ်ပါတယ်။ Extract
လုပ်ထားတဲ့ files တွေကို git commit မလုပ်ပါဘူး။

---

## 5. ARM64 GBM Release Bundle Build လုပ်ခြင်း

### 5.1 Build Command

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
export PATH="$PWD/00_setup_dwin_lcd_device/.sdk/flutter-elinux/bin:$PATH"
TARGET_SYSROOT="$PWD/00_setup_dwin_lcd_device/.sysroot/target"

flutter-elinux build elinux \
  --release \
  --target-arch=arm64 \
  --target-backend-type=gbm \
  --target-compiler-triple=aarch64-linux-gnu \
  --target-sysroot="$TARGET_SYSROOT" \
  --target-compiler-flags="--gcc-toolchain=$TARGET_SYSROOT/usr -fuse-ld=lld -L$TARGET_SYSROOT/usr/lib/gcc/aarch64-linux-gnu/10 -L$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu -Wno-unused-command-line-argument" \
  --dart-define=POS_DATA_DIR=/userdata/andromeda_pos
```

### 5.2 Option တစ်ခုချင်းစီရဲ့ အဓိပ္ပာယ်

| Option | အဓိပ္ပာယ် |
|---|---|
| `--release` | AOT compile လုပ်ပြီး `libapp.so` ထုတ်တယ်။ Device မှာ debug VM မလိုဘဲ performance ကောင်းတယ်။ |
| `--target-arch=arm64` | Target device architecture = ARM64 (`aarch64`)။ |
| `--target-backend-type=gbm` | DRM/KMS + GBM + EGL/GLES နဲ့ တိုက်ရိုက် render တယ်။ Wayland/X11/desktop environment မလိုဘူး။ |
| `--target-compiler-triple=aarch64-linux-gnu` | Clang ကို `aarch64-linux-gnu` target triple နဲ့ cross-compile ခိုင်းတယ်။ |
| `--target-sysroot=...` | DMG rootfs ကနေ extract ထားတဲ့ `.sysroot/target` ကို sysroot အဖြစ် သုံးတယ်။ |
| `--target-compiler-flags="..."` | `--gcc-toolchain` နဲ့ `.sysroot/target/usr` ထဲက ARM64 C++ headers/crt ကို ညွှန်တယ်; `-fuse-ld=lld` နဲ့ link တယ်; `-L...` တွေက GCC 10 နဲ့ ARM64 library search path ဖြည့်တယ်။ |
| `--dart-define=POS_DATA_DIR=/userdata/andromeda_pos` | App code ထဲက `String.fromEnvironment('POS_DATA_DIR')` ကို compile-time value ပေးတယ်။ Data ကို `/userdata/andromeda_pos/` မှာ သိမ်းစေတယ်။ |

> အခြား backend တွေ လိုချင်ရင် `--target-backend-type` ကို `wayland`,
> `x11`, `eglstream` စသည်ဖြင့် ပြောင်းနိုင်ပါတယ်။ ဒါပေမယ့် device ပေါ်မှာ
> သက်ဆိုင်ရာ compositor/display server ရှိရပါမယ်။ RK3568 POS device အတွက်
> **GBM** ကို သုံးထားပါတယ်။
>
> Debug build စမ်းချင်ရင် `--release` အစား `--debug` သုံးနိုင်ပါတယ်။
> Deploy အတွက် `--release` ကို အကြံပြုပါတယ်။

### 5.3 Build Output Bundle

```text
flutter_app/build/elinux/arm64/release/bundle/
├── andromeda_pos                    # ARM64 ELF64 executable (runner)
├── data/
│   ├── icudtl.dat
│   └── flutter_assets/
│       ├── AssetManifest.bin
│       ├── FontManifest.json
│       ├── NativeAssetsManifest.json
│       ├── NOTICES.Z
│       ├── assets/fonts/
│       │   ├── NotoSansMyanmarUI-Regular.otf
│       │   └── NotoSansMyanmarUI-Bold.otf
│       ├── fonts/MaterialIcons-Regular.otf
│       └── shaders/
└── lib/
    ├── libapp.so                    # AOT-compiled Dart code
    ├── libflutter_elinux_gbm.so     # GBM embedder
    └── libflutter_engine.so         # Flutter engine
```

### 5.4 Build Output မှန်/မမန် စစ်ဆေးခြင်း

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app

file build/elinux/arm64/release/bundle/andromeda_pos
readelf -h build/elinux/arm64/release/bundle/andromeda_pos | grep -E 'Class|Type|Machine'

readelf -d build/elinux/arm64/release/bundle/andromeda_pos | grep NEEDED
readelf -d build/elinux/arm64/release/bundle/lib/libflutter_elinux_gbm.so | grep NEEDED

test -f build/elinux/arm64/release/bundle/data/flutter_assets/assets/fonts/NotoSansMyanmarUI-Regular.otf \
  && echo "Regular font OK"
test -f build/elinux/arm64/release/bundle/data/flutter_assets/assets/fonts/NotoSansMyanmarUI-Bold.otf \
  && echo "Bold font OK"
grep -q NotoSansMyanmar \
  build/elinux/arm64/release/bundle/data/flutter_assets/FontManifest.json \
  && echo "FontManifest OK"
```

မျှော်မှန်းရလဒ်:

- `ELF64`, `Machine: AArch64`
- `NEEDED` list မှာ `libflutter_engine.so`, `libflutter_elinux_gbm.so`,
  `libstdc++.so.6`, `libgcc_s.so.1`, `libc.so.6`
- `libflutter_elinux_gbm.so` က `libEGL.so.1`, `libgbm.so.1`, `libdrm.so.2`,
  `libxkbcommon.so.0`, `libinput.so.10`, `libudev.so.1`, `libsystemd.so.0`,
  `libflutter_engine.so`, `libstdc++.so.6`, `libgcc_s.so.1`, `libc.so.6`
  တို့ကို `NEEDED` အဖြစ် link ထားတယ်။ GLES/GL (`libGLESv2.so.2` သို့မဟုတ်
  vendor `libmali`) နဲ့ fontconfig တို့ကို runtime မှာ လိုအပ်ပါတယ်။

---

## 6. Target Runtime အတွက် လိုအပ်ချက်များ

### 6.1 Debian 11 Bullseye ရဲ့ `libstdc++`

DMG10600C101-40WTCZOS-1.img ရဲ့ rootfs က Debian 11 Bullseye ဖြစ်ပြီး
system `libstdc++.so.6` → `libstdc++.so.6.0.28` ပါလာတာမို့ Flutter engine
လိုအပ်တဲ့ `GLIBCXX_3.4.26` အပါအဝင် version များ ရှိပါတယ်။ ဒါကြောင့်
ဒီ image ပေါ်မှာ app run ဖို့ သီးခြား `libstdc++` bundle မလိုပါဘူး။

အကယ်၍ အရင် Debian Buster (Debian 10) image လို `GLIBCXX_3.4.26`
မရှိတဲ့ device ပေါ် deploy လုပ်ရင် အောက်ပါ error တက်နိုင်ပါတယ်:

```text
libflutter_elinux_gbm.so: /usr/lib/aarch64-linux-gnu/libstdc++.so.6:
version `GLIBCXX_3.4.26' not found
```

အဲဒီအခြေအနေအတွက် ဖြေရှင်းနည်း:

1. Bundle ရဲ့ `/opt/andromeda_pos/lib/` ထဲကို ပိုသစ်တဲ့
   `libstdc++.so.6.0.28` နဲ့ symlink `libstdc++.so.6` ကို ထည့်ပါ
   (Debian `libstdc++6` package ထဲက file; license ကို
   `licenses/libstdc++/copyright` နေရာမှာ ထည့်ပါ)။
2. Service မှာ `LD_LIBRARY_PATH=/opt/andromeda_pos/lib` ပေးပါ။
3. App ကို `--bundle=/opt/andromeda_pos` argument နဲ့ run ပါ။

Target device ရဲ့ `strings /usr/lib/aarch64-linux-gnu/libstdc++.so.6 | grep GLIBCXX_3.4.26`
ကို စစ်ပြီး မရှိမှသာ ဒီအဆင့်ကို လုပ်ပါ။

### 6.2 Device Runtime Libraries

Target device မှာ အောက်ပါတို့ ရှိရမယ် (Debian image မှာ မူရင်းထည့်ထားပြီး
သို့မဟုတ် GPU vendor package နဲ့ လာပါတယ်):

- GPU/DRM: `libdrm.so.2`, `libgbm.so.1`, EGL (`libEGL.so.1`),
  GLES (`libGLESv2.so.2` သို့မဟုတ် vendor `libmali`), Mesa/vendor GPU driver
- Input: `libinput.so.10`, `libudev.so.1`, `libxkbcommon.so.0`
- System: `libsystemd.so.0`, `libfontconfig.so.1`, `libstdc++.so.6`,
  `libgcc_s.so.1`, `libc.so.6`
- Kernel: DRM/KMS driver, panel/device-tree/backlight configuration,
  `/dev/dri/card0` (သို့မဟုတ် cardN), `/dev/dri/renderD128`,
  touchscreen အတွက် `/dev/input/event*`
- User permissions: app service user က `video`, `input`, `render` groups ထဲ ပါရမယ်
  (service မှာ `SupplementaryGroups=video input render` ပေးထားတယ်)။

Missing library စစ်ရန် (bundle ကို device ပေါ်ရောက်ပြီးနောက်):

```bash
adb shell 'for f in \
  /opt/andromeda_pos/andromeda_pos \
  /opt/andromeda_pos/lib/libflutter_elinux_gbm.so \
  /opt/andromeda_pos/lib/libflutter_engine.so; do
    echo "== $f"
    LD_LIBRARY_PATH=/opt/andromeda_pos/lib ldd "$f" 2>&1 | grep "not found" || echo "all found"
  done'
```

---

## 7. Device ပေါ် Deploy လုပ်ခြင်းနှင့် Run ခြင်း

### 7.1 Bundle ကို Device ဆီ ပို့ခြင်း (ဥပမာ — ADB)

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app

tar -C build/elinux/arm64/release/bundle -cf /tmp/andromeda_pos_bundle.tar .
adb push /tmp/andromeda_pos_bundle.tar /tmp/andromeda_pos_bundle.tar

adb shell 'set -e
  rm -rf /opt/andromeda_pos.new
  mkdir -p /opt/andromeda_pos.new
  tar -xf /tmp/andromeda_pos_bundle.tar -C /opt/andromeda_pos.new

  # ရှိပြီးသား bundled libstdc++ နဲ့ licenses ရှိရင် ထိန်းထားရန်
  if [ -d /opt/andromeda_pos/lib ]; then
    cp -a /opt/andromeda_pos/lib/libstdc++* /opt/andromeda_pos.new/lib/ 2>/dev/null || true
  fi
  if [ -d /opt/andromeda_pos/licenses ]; then
    cp -a /opt/andromeda_pos/licenses /opt/andromeda_pos.new/
  fi

  chown -R root:root /opt/andromeda_pos.new
  chmod 0755 /opt/andromeda_pos.new/andromeda_pos

  rm -rf /opt/andromeda_pos.old
  [ -d /opt/andromeda_pos ] && mv /opt/andromeda_pos /opt/andromeda_pos.old
  mv /opt/andromeda_pos.new /opt/andromeda_pos
  rm -rf /opt/andromeda_pos.old /tmp/andromeda_pos_bundle.tar
'
```

### 7.2 Data Directory ပြင်ဆင်ခြင်း

```bash
adb shell 'set -e
  mkdir -p /userdata/andromeda_pos
  chown -R linaro:linaro /userdata/andromeda_pos
  chmod 0755 /userdata/andromeda_pos
'
```

- Data files: `/userdata/andromeda_pos/pos_data.json`,
  `/userdata/andromeda_pos/keyboard_prefs.json`
- App ကို `linaro` user နဲ့ run မယ်ဆိုရင် directory owner က `linaro:linaro`
  ဖြစ်ရပါမယ်။

### 7.3 Manual Run စမ်းသပ်ခြင်း

Desktop environment (LightDM/Xorg) ကို ခဏ stop လုပ်ထားပြီး:

```bash
adb shell 'systemctl stop lightdm.service 2>/dev/null || true'
adb shell 'systemctl stop display-manager.service 2>/dev/null || true'

adb shell 'cd /opt/andromeda_pos && \
  LD_LIBRARY_PATH=/opt/andromeda_pos/lib \
  /opt/andromeda_pos/andromeda_pos --bundle=/opt/andromeda_pos'
```

- `--bundle=/opt/andromeda_pos` မပါရင် runner က `bundle option is mandatory`
  ဆိုပြီး ချက်ချင်း exit ဖြစ်ပါတယ်။
- Screen ပေါ်မှာ Flutter POS UI ပေါ်ရမယ်။

### 7.4 Systemd Service နဲ့ Boot မှာ Auto-start လုပ်ခြင်း

Service file က `00_setup_dwin_lcd_device/andromeda-pos.service` မှာ ရှိပါတယ်။
အဓိကအချက်များ:

```ini
[Service]
User=linaro
Group=linaro
SupplementaryGroups=video input render
Environment=HOME=/home/linaro
Environment=XDG_DATA_HOME=/home/linaro/.local/share
Environment=LD_LIBRARY_PATH=/opt/andromeda_pos/lib
WorkingDirectory=/opt/andromeda_pos
ExecStartPre=+/bin/mkdir -p /userdata/andromeda_pos
ExecStartPre=+/bin/chown linaro:linaro /userdata/andromeda_pos
ExecStart=/opt/andromeda_pos/andromeda_pos --bundle=/opt/andromeda_pos
Restart=on-failure
RestartSec=2

[Install]
WantedBy=multi-user.target
```

Install/enable လုပ်ပြီး desktop environment ကို ပိတ်ကာ
`multi-user.target` ကို default လုပ်ခြင်း အပြည့်အစုံကို
[`02_DEPLOY_ADB.md`](../02_DEPLOY_ADB.md) ရဲ့ Section 5–8 မှာ ကြည့်ပါ။
အခြား Linux devices (GNOME/KDE/XFCE, GDM/SDDM/LightDM, kernel+shell only)
အတွက်လည်း [`02_DEPLOY_ADB.md`](../02_DEPLOY_ADB.md) Section 11 မှာ ဖော်ပြထားပါတယ်။

---

## 8. Host ပေါ်မှာ Local စမ်းသပ်ခြင်း (Optional)

Device မလိုဘဲ host ပေါ်မှာ UI စမ်းချင်ရင် `flutter-elinux run` ကို
Wayland/X11 device နဲ့ run နိုင်ပါတယ်။

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
export PATH="$PWD/00_setup_dwin_lcd_device/.sdk/flutter-elinux/bin:$PATH"

flutter-elinux devices
# eLinux (desktop) • elinux-wayland
# eLinux (desktop) • elinux-x11

# Wayland compositor (ဥပမာ sway) run ထားပြီး:
flutter-elinux run -d elinux-wayland

# သို့မဟုတ် X11 session ထဲမှာ:
flutter-elinux run -d elinux-x11
```

- Host run အတွက် `libegl1-mesa-dev`, `libgles2-mesa-dev` နဲ့
  `pkg-config --exists egl glesv2` ဖြစ်ရမယ်။
- `elinux-wayland` အတွက် sway/weston စတဲ့ compositor လိုအပ်ပါတယ်
  (Ubuntu: `sudo apt install sway`)။
- ဒီ local run က UI/logic စမ်းဖို့သာ ဖြစ်ပြီး ARM64 GBM target
  hardware validation မဟုတ်ပါဘူး။

---

## 9. နောက်ပိုင်း App ပြင်ပြီး Update လုပ်ခြင်း

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
export PATH="$PWD/00_setup_dwin_lcd_device/.sdk/flutter-elinux/bin:$PATH"
TARGET_SYSROOT="$PWD/00_setup_dwin_lcd_device/.sysroot/target"

# 1) Dart code/assets ပြင်ပြီး checks
flutter-elinux pub get
flutter-elinux analyze
flutter-elinux test

# 2) Bundle ပြန် build (section 5.1 command)
flutter-elinux build elinux \
  --release \
  --target-arch=arm64 \
  --target-backend-type=gbm \
  --target-compiler-triple=aarch64-linux-gnu \
  --target-sysroot="$TARGET_SYSROOT" \
  --target-compiler-flags="--gcc-toolchain=$TARGET_SYSROOT/usr -fuse-ld=lld -L$TARGET_SYSROOT/usr/lib/gcc/aarch64-linux-gnu/10 -L$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu -Wno-unused-command-line-argument" \
  --dart-define=POS_DATA_DIR=/userdata/andromeda_pos
```

Build cache ကြောင့် ပြဿနာတက်ရင်:

```bash
flutter-elinux clean
flutter-elinux pub get
# ပြီးရင် build ပြန် run ပါ
```

> Target sysroot က `00_setup_dwin_lcd_device/.sysroot/target` မှာ ရှိပြီး
> `.sdk/flutter-elinux` နဲ့ အတူ `flutter_app/` အောက်မှာ သိမ်းထားတာမို့
> `/tmp` cleanup ဖြစ်ရင်တောင် build command ကို တိုက်ရိုက် ပြန်သုံးနိုင်ပါတယ်။
> `.sysroot/target` သို့မဟုတ် `.sdk` ပျက်သွားရင်တော့ section 2 နဲ့ 4 ကို
> ပြန် run ပါ။

SDK/Flutter version upgrade လုပ်ချင်ရင် `.sdk` ထဲက checkout ကို
update လုပ်ပြီး `prepare_sdks.sh` ရဲ့ pinned revision နဲ့ ကိုက်အောင်
စစ်ပါ; revision ပြောင်းရင် script ထဲက revision/version ကိုလည်း
update ရပါမယ်။ `pubspec.yaml` ရဲ့ `environment.sdk` နဲ့ dependencies ကို
လည်း စစ်ပါ။

---

## 10. မကြုံတွေ့ချင်တဲ့ Error များနှင့် ဖြေရှင်းနည်း

### `flutter-elinux: command not found`

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
export PATH="$PWD/00_setup_dwin_lcd_device/.sdk/flutter-elinux/bin:$PATH"
```

`~/.bashrc` ထဲ ထည့်ထားရင် terminal အသစ်ဖွင့်ပြီး စစ်ပါ။
`.sdk/flutter-elinux` မရှိသေးရင် `./00_setup_dwin_lcd_device/prepare_sdks.sh`
ကို အရင် run ပါ။

### `Failed to download ... elinux-arm64-release.zip`

```bash
flutter-elinux precache --elinux -v
```

မရသေးရင် GitHub release page ကနေ zip ကို manual download လုပ်ပြီး
`flutter/bin/cache/artifacts/engine/elinux-arm64-release/` စသည့်
သက်ဆိုင်ရာ folder ထဲ unzip ပါ။ သို့မဟုတ်
`ELINUX_ENGINE_BASE_LOCAL_DIRECTORY` ကို သုံးပါ။

### `fatal error: bits/c++config.h: No such file or directory`

- `00_setup_dwin_lcd_device/.sysroot/target` ကို section 4 အတိုင်း DMG rootfs
  ကနေ extract ထားပြီး `.sysroot/target/usr/include/c++/10` နဲ့
  `.sysroot/target/usr/include/aarch64-linux-gnu/c++/10/bits/c++config.h`
  ရှိမရှိ စစ်ပါ။
- Build command ရဲ့ `--target-sysroot` က `.sysroot/target` ဖြစ်ပြီး
  `--target-compiler-flags` ထဲ `--gcc-toolchain=$TARGET_SYSROOT/usr` ပါရမယ်။
- `-L$TARGET_SYSROOT/usr/lib/gcc/aarch64-linux-gnu/10` နဲ့
  `-L$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu` လည်း ပါရမယ်။

### `cannot find -lstdc++` / `libgcc_s.so: file too short`

`.sysroot/target` ကို ပြန် extract လုပ်ပြီး ဒီ files များ ရှိမရှိ စစ်ပါ:

```bash
TARGET_SYSROOT="$PWD/00_setup_dwin_lcd_device/.sysroot/target"
ls -la "$TARGET_SYSROOT/usr/lib/gcc/aarch64-linux-gnu/10"
ls -la "$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu/libstdc++.so.6"
ls -la "$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu/libgcc_s.so.1"
```

### `version 'GLIBCXX_3.4.26' not found` (device)

DMG Bullseye image ရဲ့ `libstdc++.so.6` (6.0.28) မှာ `GLIBCXX_3.4.26`
ရှိပြီးသားဖြစ်လို့ ဒီ error မတက်သင့်ပါဘူး။ အဟောင်းဖြစ်တဲ့ device
ပေါ်မှာ တက်ရင် `/opt/andromeda_pos/lib/libstdc++.so.6.0.28` နဲ့
symlink ထည့်ပြီး `LD_LIBRARY_PATH=/opt/andromeda_pos/lib` ပေးပါ
(section 6.1)။

### Screen မှာ kernel logo ပဲကျန် / app မပေါ်

- Service `ExecStart` မှာ `--bundle=/opt/andromeda_pos` ပါမပါ စစ်ပါ။
- `journalctl -u andromeda-pos.service -b --no-pager -n 100` ကြည့်ပါ။
- `lightdm`/`Xorg`/Wayland compositor တစ်ခုခုက DRM device ကို
  ကိုင်ထားနေရင် app က display မရနိုင်ပါဘူး။
  `systemctl is-active lightdm.service` နဲ့ `pgrep -a Xorg` စစ်ပါ။
- `/opt/andromeda_pos/data/flutter_assets` နဲ့
  `/opt/andromeda_pos/lib/libapp.so` ရှိမရှိ စစ်ပါ။

### `GLIBCXX` / `ldd` library missing on target

```bash
adb shell 'LD_LIBRARY_PATH=/opt/andromeda_pos/lib \
  ldd /opt/andromeda_pos/lib/libflutter_elinux_gbm.so | grep "not found"'
```

Target distro ရဲ့ package manager နဲ့ သက်ဆိုင်ရာ runtime package
(`libdrm2`, `libgbm1`, `libegl1`, `libgles2`, `libinput10`, `libxkbcommon0`,
`libsystemd0`, `libfontconfig1` စသည်) ကို install ပါ။ Package အမည်တွေ
distro အလိုက် ကွဲပြားနိုင်ပါတယ်။

### `No plugin found` / `MissingPluginException`

- eLinux အတွက် plugin support ရှိတဲ့ package ကိုပဲ သုံးပါ၊ သို့မဟုတ်
  Dart-only/FFI နည်းလမ်းသို့ ပြောင်းပါ။
- Plugin ထည့်ပြီးရင် `flutter-elinux create --platforms=elinux .` ပြန် run ပါ။
- `elinux/flutter/ephemeral/` ကို ဖျက်ပြီး `flutter-elinux pub get` +
  build ပြန် run ပါ။

### Myanmar font မပေါ် / tofu

- Font file တွေက `assets/fonts/` မှာ ရှိမရှိနဲ့ `pubspec.yaml` ရဲ့
  `flutter.fonts` မှာ ထည့်ထားမရှိ စစ်ပါ။
- Build output ရဲ့ `data/flutter_assets/assets/fonts/` နဲ့
  `FontManifest.json` မှာ ပါမပါ စစ်ပါ။
- Device rootfs မှာ Myanmar system font မလိုဘဲ app bundle font နဲ့
  render ဖို့ theme font fallback ကို သတ်မှတ်ပါ။

### `Exec format error` (device)

`file build/elinux/arm64/release/bundle/andromeda_pos` က
`ELF 64-bit LSB ... ARM aarch64` ဖြစ်ရမယ်။ မဟုတ်ရင်
`--target-arch=arm64` ပါမပါ စစ်ပြီး ပြန် build ပါ။

### `bundle option is mandatory`

App ကို run တဲ့အခါ `--bundle=/opt/andromeda_pos` ကို မဖြစ်မနေ ပေးပါ။

---

## 11. Quick Checklist

- [ ] Host packages (`git`, `clang`, `lld`, `cmake`, `ninja-build`, `pkg-config`,
      `libegl1-mesa-dev`, `libgles2-mesa-dev`) install ပြီး
- [ ] `./00_setup_dwin_lcd_device/prepare_sdks.sh` run ပြီး `.sdk/flutter-elinux`
      ကို `PATH` ထဲ ထည့်ပြီး
- [ ] `flutter-elinux --version` အောင်မြင် (Flutter framework + eLinux artifacts auto download)
- [ ] `flutter-elinux doctor` မှာ eLinux toolchain ✓
- [ ] Flutter project မှာ `flutter-elinux create --platforms=elinux .` run ပြီး
      `elinux/` ရှိ
- [ ] `flutter-elinux pub get` / `analyze` / `test` အောင်မြင်
- [ ] `DMG10600C101-40WTCZOS-1.img` ထဲက `rootfs.img` ကို
      `00_setup_dwin_lcd_device/.sysroot/target` ထဲ extract ပြီး (section 4)
- [ ] `.sysroot/target` ထဲ Debian 11 Bullseye၊ GCC 10 C++ headers
      (`usr/include/c++/10`, `bits/c++config.h`) နဲ့ ARM64 libraries ရှိ
- [ ] `flutter-elinux build elinux --release --target-arch=arm64 --target-backend-type=gbm ...` အောင်မြင်
- [ ] Bundle ထဲ `andromeda_pos` (AArch64), `lib/libapp.so`,
      `lib/libflutter_elinux_gbm.so`, `lib/libflutter_engine.so`,
      `data/flutter_assets/...` ရှိ
- [ ] Device ပေါ် `/opt/andromeda_pos` သို့ bundle ရောက်ပြီး
      `/userdata/andromeda_pos` က service user ရဲ့ ownership ဖြစ်
- [ ] Desktop/LightDM ပိတ်ထား၊ `multi-user.target` default
- [ ] `andromeda-pos.service` က `--bundle=/opt/andromeda_pos` နဲ့
      `LD_LIBRARY_PATH=/opt/andromeda_pos/lib` ပါ
- [ ] Reboot ပြီးနောက် app က boot နဲ့တင် screen ပေါ်ပြီး keyboard/font/data
      အလုပ်လုပ်
