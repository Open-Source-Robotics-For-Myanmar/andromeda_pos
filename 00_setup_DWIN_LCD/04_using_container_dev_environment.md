# Container Development Environment — Build လုပ်ခြင်း

`00_setup_DWIN_LCD/Dockerfile` က Andromeda POS အတွက် x86_64 Linux container
image တစ်ခုကို တည်ဆောက်ပါတယ်။ Flutter နဲ့ flutter-elinux ကို host မှာ
clone လုပ်ပြီး Dart SDK၊ tool dependencies နဲ့ engine artifacts တွေကိုပါ
ကြိုတင် download လုပ်ထားပါတယ်။ Docker က အဲဒီဖိုင်တွေကို ကူးယူပြီး
Flutter နဲ့ flutter-elinux အဆင့်တွေကို network ပိတ်ထားပြီး စစ်ပါတယ်။

## Image ထဲမှာ ပါဝင်တာများ

- **Flutter SDK 3.50.0** (Dart 3.14.0) — web build နဲ့ Chrome debug အတွက်
- **flutter-elinux 3.50.0** — Embedded Linux ARM64/GBM build အတွက်
  (သက်ဆိုင်ရာ Flutter framework နဲ့ eLinux engine artifacts ပါ precache လုပ်ထားသည်)
- **Google Chrome stable** — `CHROME_EXECUTABLE=/usr/local/bin/google-chrome`
  (container အတွင်း run နိုင်ရန် `--no-sandbox --disable-dev-shm-usage` wrapper ပါသည်)
- **eLinux host toolchain** — `clang`, `lld`, `cmake`, `ninja-build`,
  `pkg-config`, `libegl1-mesa-dev`, `libgles2-mesa-dev`, `build-essential`
- **Android platform-tools (`adb`)** — နောက်ပိုင်း device ဆီ deploy လုပ်ဖို့
- **Non-root user `dev`** — host user ရဲ့ UID/GID နဲ့ ကိုက်ညီအောင် build arg နဲ့ သတ်မှတ်နိုင်သည်

> Project source ကို image ထဲ copy မလုပ်ပါဘူး။ နောက်ပိုင်း container run
> လုပ်တဲ့အခါ `flutter_app` ကို volume အဖြစ် mount လုပ်ပြီး အသုံးပြုပါမယ်။
> eLinux ARM64 build အတွက် target device ရဲ့ rootfs မှာ လာတဲ့ target
> sysroot ကို သီးခြား mount လုပ်ဖို့ လိုပါမယ် (Chrome web debug အတွက် မလိုပါ)။

## လိုအပ်ချက်များ

- Docker Engine (BuildKit အသုံးပြုနိုင်တဲ့ version)
- Host မှာ Bash, Git, curl, unzip, xz-utils နဲ့ internet ချိတ်ဆက်မှု လိုပါတယ်။
- Docker cache မရှိရင် Ubuntu base image၊ Ubuntu packages၊ Chrome နဲ့
  Android platform-tools အတွက် Docker ထဲမှာလည်း internet လိုပါတယ်။
- Disk space အနည်းဆုံး **10 GB ခန့်** (build cache အပါအဝင်)
- x86_64 host (Chrome နဲ့ prebuilt Flutter binaries များအတွက်)

## Host မှာ SDK ပြင်ဆင်ခြင်း

ပထမဆုံး build မလုပ်ခင် repo root ကနေ တစ်ကြိမ် run ပါ။

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
./00_setup_DWIN_LCD/prepare_sdks.sh
```

SDK တွေနဲ့ သီးသန့် Pub cache ကို Git ကနေ ချန်ထားတဲ့
`00_setup_DWIN_LCD/.sdk/` မှာ သိမ်းပါတယ်။ ရှိပြီးသား checkout တွေရဲ့
revision ကို စစ်ပြီး ပြန်သုံးပါတယ်။ `.sdk/` ကို ဖယ်ထားရင် နောက်တစ်ကြိမ်
build မလုပ်ခင် script ကို ပြန် run ပါ။

## Docker Build Command

Repo root ကနေ run လုပ်ရန်:

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app

docker build \
  --build-arg UID="$(id -u)" \
  --build-arg GID="$(id -g)" \
  -f 00_setup_DWIN_LCD/Dockerfile \
  -t andromeda-pos-dev:3.50.0 .
```

- `UID`/`GID` ကို ချန်ထားခဲ့ရင် default `1000:1000` ဖြစ်ပါတယ်။
  Host user ရဲ့ UID/GID နဲ့ တူအောင် `$(id -u)`/`$(id -g)` ပေးတာ အကောင်းဆုံးပါ။
- Build context ကို project root (`.`) ထားပါ။
  `00_setup_DWIN_LCD/Dockerfile.dockerignore` က SDK တွေနဲ့ လိုအပ်တဲ့
  Pub packages တွေကိုပဲ ထည့်ပြီး 3.7 GB Debian image နဲ့ app source ကို ချန်ထားပါတယ်။

## ပြီးကြောင်း စစ်ဆေးခြင်း

Build အောင်မြင်သွားရင်:

```bash
docker image inspect andromeda-pos-dev:3.50.0 \
  --format '{{.Id}} {{.Size}} bytes'
```

Image ထဲက tool versions စစ်ရန် (build ပြီးနောက်):

```bash
docker run --rm --network none andromeda-pos-dev:3.50.0 bash -ec '
  flutter --version
  flutter-elinux --version
  google-chrome --version
  adb version
'
```

## Build ရလဒ်

- Image name: `andromeda-pos-dev:3.50.0`
- Flutter SDK: `/opt/flutter`
- flutter-elinux: `/opt/flutter-elinux`
- adb: `/opt/android-sdk/platform-tools/adb`
- Working directory: `/workspace`
- Default user: `dev`

> ပထမဆုံး host setup မှာ SDK နဲ့ engine artifacts download လုပ်တာကြောင့်
> network speed အပေါ်မူတည်ပြီး အချိန်ကြာနိုင်ပါတယ်။ နောက်ပိုင်း source
> ပြောင်းလဲမှုတွေအတွက် image ကို ပြန် build ရမှာ မဟုတ်ဘဲ project ကို
> mount လုပ်ပြီး container ထဲမှာ build/debug လုပ်နိုင်ပါတယ်။
