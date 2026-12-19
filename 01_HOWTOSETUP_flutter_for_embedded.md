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
> - Target: RK3568 / Debian 11 (Buster) / `aarch64` / GBM backend
>
> Device ကို deploy လုပ်တဲ့အပိုင်းကို သီးခြား
> [`DEPLOY_ADB.md`](DEPLOY_ADB.md) မှာ ဖတ်ပါ။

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
5. **Target ARM64 sysroot** — device ရဲ့ root filesystem (`rootfs.img` သို့မဟုတ်
   mounted rootfs)
6. **Target C++ headers/libs** — Debian Buster အတွက် `libstdc++-8-dev`,
   `libgcc-8-dev` ARM64 `.deb` များ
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
- `fuse2fs`, `e2fsprogs` — target `rootfs.img` ကို read-only mount / inspect ဖို့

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

လက်ရှိ workspace မှာ `/tmp/opencode/flutter-elinux-src` ကို သုံးထားပါတယ်။
`/tmp` က ပြန်ရှင်းခံရနိုင်တာမို့ ရေရှည်သုံးချင်ရင် `/opt/flutter-elinux`
သို့မဟုတ် `$HOME/flutter-elinux` ကို သုံးနိုင်ပါတယ် (အောက်က command တွေမှာ
path ကို ကိုယ့် path နဲ့ အစားထိုးပါ)။

```bash
git clone https://github.com/flutter-elinux/flutter-elinux.git \
  /tmp/opencode/flutter-elinux-src

export PATH=/tmp/opencode/flutter-elinux-src/bin:$PATH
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
export PATH=/tmp/opencode/flutter-elinux-src/bin:$PATH
flutter-elinux precache --elinux -v
```

စစ်ဆေးရန်:

```bash
ls -la /tmp/opencode/flutter-elinux-src/flutter/bin/cache/artifacts/engine/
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
export PATH=/tmp/opencode/flutter-elinux-src/bin:$PATH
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
echo 'export PATH=/tmp/opencode/flutter-elinux-src/bin:$PATH' >> ~/.bashrc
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
အနေနဲ့ ပေးရပါတယ်။ Device ပေါ်ကို တိုက်ရိုက် မဝင်ဘဲ firmware image ထဲက
`rootfs.img` ကို host ပေါ်မှာ read-only mount လုပ်ပြီး သုံးနိုင်ပါတယ်။

### 4.1 Rootfs Image ရယူခြင်း

- Firmware `update.img` (RKFW/RKAF) ထဲက `rootfs.img` ကို unpack လုပ်ထားရပါမယ်။
  လက်ရှိ workspace မှာ unpack လုပ်ထားပြီးသား:
  ```text
  /tmp/opencode/rootfs-work/rootfs.img
  ```
  (unpack လုပ်ထားတဲ့ copy မရှိရင် Rockchip `afptool`/vendor unpack tool နဲ့
  firmware ထဲက `rootfs.img` ကို ထုတ်ပါ။)
- Firmware image ကို ဒီ guide မှာ ပြင်တာ/repack လုပ်တာ မဟုတ်ပါဘူး။

### 4.2 Rootfs ကို Read-only Mount လုပ်ခြင်း

```bash
mkdir -p /tmp/opencode/rootfs-work/mnt

fuse2fs -o ro,uid=1000,gid=1000 \
  /tmp/opencode/rootfs-work/rootfs.img \
  /tmp/opencode/rootfs-work/mnt
```

- `/tmp/opencode/fuse2fs-root/usr/bin/fuse2fs` ကို သုံးထားရင်လည်း ရပါတယ်။
- Mount မလုပ်နိုင်ရင် `debugfs` နဲ့ inspect/extract လုပ်နိုင်ပါတယ်:
  ```bash
  debugfs -R "ls -l /usr/lib/aarch64-linux-gnu" \
    /tmp/opencode/rootfs-work/rootfs.img
  ```
- Mount ပြီးရင် target rootfs ကို `--target-sysroot=/tmp/opencode/rootfs-work/mnt`
  အနေနဲ့ သုံးပါမယ်။
- Build ပြီးလို့ rootfs image ထဲ write လုပ်ချင်ရင် mount ကို အရင် unmount
  လုပ်ပါ: `fusermount -u /tmp/opencode/rootfs-work/mnt`။

စစ်ဆေးရန်:

```bash
ls -la /tmp/opencode/rootfs-work/mnt/usr/lib/aarch64-linux-gnu/libstdc++.so.6
ls -la /tmp/opencode/rootfs-work/mnt/lib/aarch64-linux-gnu/libgcc_s.so.1
ls -la /tmp/opencode/rootfs-work/mnt/usr/include
```

### 4.3 ARM64 C++ Headers/Libs ထည့်ခြင်း (Debian Buster)

Debian Buster rootfs မှာ Flutter runner ကို cross-compile ဖို့ လိုအပ်တဲ့
ARM64 C++ development headers (`bits/c++config.h` စသည်) နဲ့ crt/static libs
တွေ မပါပါဘူး။ ဒါကြောင့် Debian snapshot ကနေ ARM64 `.deb` နှစ်ခု သွင်းပြီး
သီးခြား `cross-sysroot` ထဲ ထုတ်ထားရပါတယ်။

```bash
mkdir -p /tmp/opencode/debs /tmp/opencode/cross-sysroot

wget -P /tmp/opencode/debs \
  https://snapshot.debian.org/archive/debian/20230701T000000Z/pool/main/g/gcc-8/libstdc++-8-dev_8.3.0-6_arm64.deb

wget -P /tmp/opencode/debs \
  https://snapshot.debian.org/archive/debian/20230701T000000Z/pool/main/g/gcc-8/libgcc-8-dev_8.3.0-6_arm64.deb

dpkg-deb -x /tmp/opencode/debs/libstdc++-8-dev_8.3.0-6_arm64.deb \
  /tmp/opencode/cross-sysroot
dpkg-deb -x /tmp/opencode/debs/libgcc-8-dev_8.3.0-6_arm64.deb \
  /tmp/opencode/cross-sysroot
```

> Snapshot server မရရင် Debian Buster mirror (`archive.debian.org`) သို့မဟုတ်
> ကိုယ့်ဒေသ mirror ကနေ အလားတူ filename ကို ရှာပြီး download လုပ်ပါ။
> `.deb` file နှစ်ခုလုံး `arm64` architecture ဖြစ်ရပါမယ်။

### 4.4 Broken Symlinks ပြင်ခြင်း

`.deb` ထဲက `libgcc_s.so`/`libstdc++.so` symlink တွေက host ပေါ်မှာ broken
ဖြစ်နေနိုင်တာမို့ rootfs ထဲက runtime libraries တွေကို copy ကူးပြီး
relative symlink ပြန်ချိတ်ပါ:

```bash
mkdir -p /tmp/opencode/cross-sysroot/usr/lib/aarch64-linux-gnu

cp -L /tmp/opencode/rootfs-work/mnt/lib/aarch64-linux-gnu/libgcc_s.so.1 \
  /tmp/opencode/cross-sysroot/usr/lib/aarch64-linux-gnu/

cp -L /tmp/opencode/rootfs-work/mnt/usr/lib/aarch64-linux-gnu/libstdc++.so.6 \
  /tmp/opencode/cross-sysroot/usr/lib/aarch64-linux-gnu/

ln -sfn ../../../aarch64-linux-gnu/libgcc_s.so.1 \
  /tmp/opencode/cross-sysroot/usr/lib/gcc/aarch64-linux-gnu/8/libgcc_s.so
```

စစ်ဆေးရန်:

```bash
ls -la /tmp/opencode/cross-sysroot/usr/lib/gcc/aarch64-linux-gnu/8/libgcc_s.so
ls -la /tmp/opencode/cross-sysroot/usr/lib/gcc/aarch64-linux-gnu/8/libstdc++.so
ls -la /tmp/opencode/cross-sysroot/usr/include/c++/8/bits/c++config.h
```

- `libgcc_s.so` → `../../../aarch64-linux-gnu/libgcc_s.so.1` ဖြစ်ရမယ်။
- `libstdc++.so` → `../../../aarch64-linux-gnu/libstdc++.so.6` ဖြစ်ရမယ်။
- `c++config.h` ရှိရမယ်။

---

## 5. ARM64 GBM Release Bundle Build လုပ်ခြင်း

### 5.1 Build Command

```bash
export PATH=/tmp/opencode/flutter-elinux-src/bin:$PATH
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app

flutter-elinux build elinux \
  --release \
  --target-arch=arm64 \
  --target-backend-type=gbm \
  --target-compiler-triple=aarch64-linux-gnu \
  --target-sysroot=/tmp/opencode/rootfs-work/mnt \
  --target-compiler-flags="--gcc-toolchain=/tmp/opencode/cross-sysroot/usr -fuse-ld=lld -L/tmp/opencode/cross-sysroot/usr/lib/gcc/aarch64-linux-gnu/8 -L/tmp/opencode/cross-sysroot/usr/lib/aarch64-linux-gnu -L/tmp/opencode/rootfs-work/mnt/usr/lib/aarch64-linux-gnu -Wno-unused-command-line-argument" \
  --dart-define=POS_DATA_DIR=/userdata/andromeda_pos
```

### 5.2 Option တစ်ခုချင်းစီရဲ့ အဓိပ္ပာယ်

| Option | အဓိပ္ပာယ် |
|---|---|
| `--release` | AOT compile လုပ်ပြီး `libapp.so` ထုတ်တယ်။ Device မှာ debug VM မလိုဘဲ performance ကောင်းတယ်။ |
| `--target-arch=arm64` | Target device architecture = ARM64 (`aarch64`)။ |
| `--target-backend-type=gbm` | DRM/KMS + GBM + EGL/GLES နဲ့ တိုက်ရိုက် render တယ်။ Wayland/X11/desktop environment မလိုဘူး။ |
| `--target-compiler-triple=aarch64-linux-gnu` | Clang ကို `aarch64-linux-gnu` target triple နဲ့ cross-compile ခိုင်းတယ်။ |
| `--target-sysroot=...` | Target device rootfs (read-only mount) ကို sysroot အဖြစ် သုံးတယ်။ |
| `--target-compiler-flags="..."` | `--gcc-toolchain` နဲ့ ARM64 C++ headers/crt ရှိတဲ့ cross-sysroot ကို ညွှန်တယ်; `-fuse-ld=lld` နဲ့ link တယ်; `-L...` တွေက library search path ဖြည့်တယ်။ |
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

### 6.1 Debian Buster ရဲ့ `GLIBCXX_3.4.26` ပြဿနာ

Debian Buster (Debian 10) ရဲ့ system `libstdc++` မှာ `GLIBCXX_3.4.26`
မရှိပါဘူး။ Flutter engine embedder (`libflutter_elinux_gbm.so`) က
`GLIBCXX_3.4.26` လိုအပ်တာမို့ device ပေါ်မှာ app run ရင် အောက်ပါ error
မျိုး တက်နိုင်ပါတယ်:

```text
libflutter_elinux_gbm.so: /usr/lib/aarch64-linux-gnu/libstdc++.so.6:
version `GLIBCXX_3.4.26' not found
```

ဖြေရှင်းနည်း (လက်ရှိ image/service မှာ လုပ်ထားပြီး):

1. Bundle ရဲ့ `/opt/andromeda_pos/lib/` ထဲကို ပိုသစ်တဲ့
   `libstdc++.so.6.0.28` နဲ့ symlink `libstdc++.so.6` ကို ထည့်ပါ
   (Debian `libstdc++6` package ထဲက file; license ကို
   `licenses/libstdc++/copyright` နေရာမှာ ထည့်ပါ)။
2. Service မှာ `LD_LIBRARY_PATH=/opt/andromeda_pos/lib` ပေးပါ။
3. App ကို `--bundle=/opt/andromeda_pos` argument နဲ့ run ပါ။

လက်ရှိ bundle မှာ `libstdc++.so.6.0.28` ကို rootfs/service packaging
အဆင့်မှာ ထည့်ထားပါတယ်; build output ထဲမှာ သူ့ဘာသာ မပါဘူး။
Target device ရဲ့ `strings /usr/lib/aarch64-linux-gnu/libstdc++.so.6 | grep GLIBCXX_3.4.26`
ကို စစ်ပြီး မရှိရင် ဒီအဆင့်ကို လုပ်ပါ။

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

  # Debian Buster အတွက် bundled libstdc++ ကို ထိန်းထားရန်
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

Service file က `build_debian_os/andromeda-pos.service` မှာ ရှိပါတယ်။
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
[`DEPLOY_ADB.md`](DEPLOY_ADB.md) ရဲ့ Section 5–8 မှာ ကြည့်ပါ။
အခြား Linux devices (GNOME/KDE/XFCE, GDM/SDDM/LightDM, kernel+shell only)
အတွက်လည်း [`DEPLOY_ADB.md`](DEPLOY_ADB.md) Section 11 မှာ ဖော်ပြထားပါတယ်။

---

## 8. Host ပေါ်မှာ Local စမ်းသပ်ခြင်း (Optional)

Device မလိုဘဲ host ပေါ်မှာ UI စမ်းချင်ရင် `flutter-elinux run` ကို
Wayland/X11 device နဲ့ run နိုင်ပါတယ်။

```bash
export PATH=/tmp/opencode/flutter-elinux-src/bin:$PATH
cd flutter_app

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
  --target-sysroot=/tmp/opencode/rootfs-work/mnt \
  --target-compiler-flags="--gcc-toolchain=/tmp/opencode/cross-sysroot/usr -fuse-ld=lld -L/tmp/opencode/cross-sysroot/usr/lib/gcc/aarch64-linux-gnu/8 -L/tmp/opencode/cross-sysroot/usr/lib/aarch64-linux-gnu -L/tmp/opencode/rootfs-work/mnt/usr/lib/aarch64-linux-gnu -Wno-unused-command-line-argument" \
  --dart-define=POS_DATA_DIR=/userdata/andromeda_pos
```

Build cache ကြောင့် ပြဿနာတက်ရင်:

```bash
flutter-elinux clean
flutter-elinux pub get
# ပြီးရင် build ပြန် run ပါ
```

> `--target-sysroot` နဲ့ `cross-sysroot` ကို `/tmp/opencode` အောက်မှာ ထားတဲ့အတွက်
> reboot/`/tmp` cleanup ဖြစ်သွားရင် section 4 ကို ပြန် run ဖို့ လိုပါတယ်။
> `/tmp/opencode` ကို မရှင်းဘဲ ထားနိုင်ရင် ဒီ build command ကို တိုက်ရိုက်
> ပြန်သုံးနိုင်ပါတယ်။

SDK/Flutter version upgrade လုပ်ချင်ရင်:

```bash
cd /tmp/opencode/flutter-elinux-src
git pull
# wrapper က bin/internal/flutter.version နဲ့ engine version အသစ်ကို
# auto clone/fetch/download လုပ်ပါလိမ့်မယ်
./bin/flutter-elinux --version
./bin/flutter-elinux precache --elinux -v
```

Version အသစ်မှာ Flutter/Dart SDK constraint ပြောင်းလဲနိုင်တာမို့
`pubspec.yaml` ရဲ့ `environment.sdk` နဲ့ dependencies ကို စစ်ပါ။

---

## 10. မကြုံတွေ့ချင်တဲ့ Error များနှင့် ဖြေရှင်းနည်း

### `flutter-elinux: command not found`

```bash
export PATH=/tmp/opencode/flutter-elinux-src/bin:$PATH
```

`~/.bashrc` ထဲ ထည့်ထားရင် terminal အသစ်ဖွင့်ပြီး စစ်ပါ။

### `Failed to download ... elinux-arm64-release.zip`

```bash
flutter-elinux precache --elinux -v
```

မရသေးရင် GitHub release page ကနေ zip ကို manual download လုပ်ပြီး
`flutter/bin/cache/artifacts/engine/elinux-arm64-release/` စသည့်
သက်ဆိုင်ရာ folder ထဲ unzip ပါ။ သို့မဟုတ်
`ELINUX_ENGINE_BASE_LOCAL_DIRECTORY` ကို သုံးပါ။

### `fatal error: bits/c++config.h: No such file or directory`

- Section 4.3 က `libstdc++-8-dev`/`libgcc-8-dev` `.deb` တွေကို
  `/tmp/opencode/cross-sysroot` ထဲ ထုတ်ထားပါ။
- Build command ရဲ့ `--target-compiler-flags` ထဲ
  `--gcc-toolchain=/tmp/opencode/cross-sysroot/usr` ပါရမယ်။
- `/tmp/opencode/cross-sysroot/usr/include/c++/8/bits/c++config.h`
  ရှိမရှိ စစ်ပါ။

### `cannot find -lstdc++` / `libgcc_s.so: file too short`

Section 4.4 အတိုင်း runtime libraries copy ကူးပြီး relative symlink ပြန်ချိတ်ပါ။
Broken symlink ဖြစ်နေရင်:

```bash
ls -la /tmp/opencode/cross-sysroot/usr/lib/gcc/aarch64-linux-gnu/8/libgcc_s.so
ls -la /tmp/opencode/cross-sysroot/usr/lib/gcc/aarch64-linux-gnu/8/libstdc++.so
```

### `version 'GLIBCXX_3.4.26' not found` (device)

Device system `libstdc++` က Flutter engine အတွက် အိုဟောင်းနေတာပါ။
`/opt/andromeda_pos/lib/libstdc++.so.6.0.28` နဲ့ symlink ထည့်ပြီး
`LD_LIBRARY_PATH=/opt/andromeda_pos/lib` ပေးပါ (section 6.1)။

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
- [ ] `flutter-elinux` clone ပြီး `PATH` ထဲ ထည့်ပြီး
- [ ] `flutter-elinux --version` အောင်မြင် (Flutter framework + eLinux artifacts auto download)
- [ ] `flutter-elinux doctor` မှာ eLinux toolchain ✓
- [ ] Flutter project မှာ `flutter-elinux create --platforms=elinux .` run ပြီး
      `elinux/` ရှိ
- [ ] `flutter-elinux pub get` / `analyze` / `test` အောင်မြင်
- [ ] Target rootfs ကို `/tmp/opencode/rootfs-work/mnt` မှာ read-only mount ပြီး
- [ ] `cross-sysroot` ထဲ ARM64 `libstdc++-8-dev`, `libgcc-8-dev` headers/libs
      နဲ့ fixed symlink များ ရှိ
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
