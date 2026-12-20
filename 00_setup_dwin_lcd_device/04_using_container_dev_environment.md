# Container Development Environment — Build လုပ်ခြင်း

`00_setup_dwin_lcd_device/Dockerfile` က Andromeda POS အတွက် x86_64 Linux container
image တစ်ခုကို တည်ဆောက်ပါတယ်။ Flutter နဲ့ flutter-elinux ကို host မှာ
clone လုပ်ပြီး Dart SDK၊ tool dependencies နဲ့ engine artifacts တွေကိုပါ
ကြိုတင် download လုပ်ထားပါတယ်။ Flutter web server ကို container ထဲမှာ
run ပြီး host OS ရဲ့ Chrome ကနေ ဖွင့်သုံးပါတယ်။

## Image ထဲမှာ ပါဝင်တာများ

- **Flutter SDK 3.50.0** (Dart 3.14.0) — web build နဲ့ web server အတွက်
- **flutter-elinux 3.50.0** — Embedded Linux ARM64/GBM build အတွက်
  (သက်ဆိုင်ရာ Flutter framework နဲ့ eLinux engine artifacts ပါ precache လုပ်ထားသည်)
- **eLinux host toolchain** — `clang`, `lld`, `cmake`, `ninja-build`,
  `pkg-config`, `libegl1-mesa-dev`, `libgles2-mesa-dev`, `build-essential`
- **Android platform-tools (`adb`)** — နောက်ပိုင်း device ဆီ deploy လုပ်ဖို့
- **Non-root user `dev`** — host user ရဲ့ UID/GID နဲ့ ကိုက်ညီအောင် build arg နဲ့ သတ်မှတ်နိုင်သည်

> Project source ကို image ထဲ copy မလုပ်ပါဘူး။ နောက်ပိုင်း container run
> လုပ်တဲ့အခါ `flutter_app` ကို volume အဖြစ် mount လုပ်ပြီး အသုံးပြုပါမယ်။
> ARM64 build အတွက် DMG firmware ထဲက target rootfs ကို host ပေါ်တွင်
> `.sysroot/target` အဖြစ် ပြင်ဆင်ပြီး Docker container ထဲသို့ mount လုပ်ရပါမယ်။
> ဒီ image ထဲမှာ ARM64 toolchain သို့မဟုတ် sysroot မပါဝင်ပါ။

## လိုအပ်ချက်များ

- Docker Engine (BuildKit အသုံးပြုနိုင်တဲ့ version)
- Host မှာ Bash, Git, curl, tar, unzip, xz-utils နဲ့ internet ချိတ်ဆက်မှု လိုပါတယ်။
- Web app ကို စမ်းဖို့ host OS မှာ Chrome လိုပါတယ်။
- Disk space အနည်းဆုံး **10 GB ခန့်** (build cache အပါအဝင်)
- Linux x86_64 host

## Host မှာ SDK ပြင်ဆင်ခြင်း

ပထမဆုံး build မလုပ်ခင် repo root ကနေ တစ်ကြိမ် run ပါ။

```bash
cd /home/mr_robot/Desktop/Git2/andromeda_pos
./00_setup_dwin_lcd_device/prepare_sdks.sh
```

Script က Android platform-tools, Flutter SDK, flutter-elinux နဲ့ Pub cache
တွေကို Git ကနေ ချန်ထားတဲ့ `00_setup_dwin_lcd_device/.sdk/` မှာ ပြင်ဆင်ပေးပါတယ်။
SDK checkout ရှိပြီးသားဖြစ်ပါက revision ကို စစ်ပြီး ပြန်သုံးပါတယ်။ ARM64 build
အတွက် target rootfs ကို `00_setup_dwin_lcd_device/DMG10600C101-40WTCZOS-1.img` ထဲကနေ
`.sysroot/target` မှာ ပြင်ဆင်ပါ။ ပြင်ဆင်နည်းကို
[`../01_use_dockerimages_to_build_flutterapp/00_prepare_target_sysroot.md`](../01_use_dockerimages_to_build_flutterapp/00_prepare_target_sysroot.md)
တွင် ကြည့်ပါ။ `.sdk/` ကို ဖယ်ထားရင် image build မလုပ်ခင် script ကို ပြန် run ပါ။

## Docker Build Command

`arm64` tag က build ထုတ်မယ့် target ကို ညွှန်ပြပါတယ်။ Image ကိုယ်တိုင်က Linux x86_64 မှာ run ပါတယ်။

Repo root ကနေ run လုပ်ရန်:

```bash
cd /home/mr_robot/Desktop/Git2/andromeda_pos

docker build \
  --build-arg UID="$(id -u)" \
  --build-arg GID="$(id -g)" \
  -f 00_setup_dwin_lcd_device/Dockerfile \
  -t romrobotics/flutter_elinux_builder:ubuntu22 .
```

- `UID`/`GID` ကို ချန်ထားခဲ့ရင် default `1000:1000` ဖြစ်ပါတယ်။
  Host user ရဲ့ UID/GID နဲ့ တူအောင် `$(id -u)`/`$(id -g)` ပေးတာ အကောင်းဆုံးပါ။
- Build context ကို project root (`.`) ထားပါ။
  `00_setup_dwin_lcd_device/Dockerfile.dockerignore` က SDK တွေနဲ့ လိုအပ်တဲ့
  Pub packages တွေကိုပဲ ထည့်ပြီး 3.7 GB Debian image နဲ့ app source ကို ချန်ထားပါတယ်။

## ပြီးကြောင်း စစ်ဆေးခြင်း

Build အောင်မြင်သွားရင်:

```bash
docker image inspect romrobotics/flutter_elinux_builder:ubuntu22 \
  --format '{{.Id}} {{.Size}} bytes'
```

Image ထဲက tool versions စစ်ရန် (build ပြီးနောက်):

```bash
docker run --rm --network none romrobotics/flutter_elinux_builder:ubuntu22 bash -ec '
  flutter --version
  flutter-elinux --version
  adb version
'
```

## Host Chrome မှာ web app ဖွင့်ခြင်း

Linux host ရဲ့ project root မှာ အောက်ပါ command ကို run ပါ။
Container က host network ကို သုံးပြီး web server ကို ဒီစက်ကပဲ
ဝင်ကြည့်နိုင်တဲ့ `127.0.0.1` မှာ ဖွင့်ပါတယ်။

```bash
docker run --rm -it --network host \
  -v "$PWD:/workspace" \
  romrobotics/flutter_elinux_builder:ubuntu22 \
  flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8080
```

Server အဆင်သင့်ဖြစ်ရင် host Chrome မှာ [http://127.0.0.1:8080](http://127.0.0.1:8080)
ကို ဖွင့်ပါ။ App ရဲ့ Pub packages တွေကို ပထမဆုံးယူချိန် internet လိုပါတယ်။
Server ကို ရပ်ဖို့ terminal မှာ `q` နှိပ်ပါ။

## Build ရလဒ်

- Image name: `romrobotics/flutter_elinux_builder:ubuntu22`
- Flutter SDK: `/opt/flutter`
- flutter-elinux: `/opt/flutter-elinux`
- adb: `/opt/android-sdk/platform-tools/adb`
- Working directory: `/workspace`
- Default user: `dev`

> ပထမဆုံး host setup မှာ SDK နဲ့ engine artifacts download လုပ်တာကြောင့်
> network speed အပေါ်မူတည်ပြီး အချိန်ကြာနိုင်ပါတယ်။ နောက်ပိုင်း source
> ပြောင်းလဲမှုတွေအတွက် image ကို ပြန် build ရမှာ မဟုတ်ဘဲ project ကို
> mount လုပ်ပြီး container ထဲမှာ build/debug လုပ်နိုင်ပါတယ်။
