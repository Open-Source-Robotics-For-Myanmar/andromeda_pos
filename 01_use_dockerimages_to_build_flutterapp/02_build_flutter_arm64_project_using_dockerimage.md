# ရှိပြီးသား Flutter Project ကို Docker ဖြင့် ARM64 Build လုပ်ခြင်း

အောက်ပါ command များကို `pubspec.yaml` ရှိတဲ့ Flutter project ရဲ့ root
directory မှ run ပါ။ `romrobotics/flutter_app_builder:arm64` image ကို
အရင် build လုပ်ထားဖို့ လိုပါတယ်။

## eLinux Platform ပြင်ဆင်ခြင်း

Project ထဲမှာ `elinux/` မရှိသေးရင် ဒီ command ကို တစ်ကြိမ် run ပါ။ ရှိပြီးသား
source ဖိုင်တွေကို မဖျက်ဘဲ eLinux platform ဖိုင်တွေ ထည့်ပေးပါမယ်။

```bash
docker run --rm -it \
	-v "$PWD:/workspace" \
	-w /workspace \
	romrobotics/flutter_app_builder:arm64 \
	flutter-elinux create --platforms=elinux .
```

## Host Sysroot ပြင်ဆင်ခြင်း

ARM64 target rootfs နှင့် C++ headers/libraries ပါသော cross-sysroot နှစ်ခုကို
host ပေါ်မှာ သီးခြားပြင်ဆင်ထားပါ။ ဥပမာအောက်ပါ path များသည် setup guide တွင်
အသုံးပြုထားသော path များဖြစ်သည်။

Project root နှင့် sysroot များ အဆင်သင့်ဖြစ်ကြောင်း စစ်ပါ:

```bash
test -d elinux && echo "eLinux platform is ready"
TARGET_SYSROOT="$PWD/00_setup_DWIN_LCD/.sysroot/target"
CROSS_SYSROOT="$PWD/00_setup_DWIN_LCD/.sysroot/cross"
test -f "$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu/libstdc++.so.6"
test -f "$CROSS_SYSROOT/usr/include/c++/8/bits/c++config.h"
```

Sysroot များကို အခြားနေရာတွင်ထားပါက path များကို ပြောင်းပါ။ ပြင်ဆင်နည်းကို
[sysroot preparation guide](00_prepare_target_sysroot.md) တွင် ကြည့်ပါ။

## ARM64 Release Build

Project root မှာ အောက်ပါ command ကို run ပါ။ Project နှင့် sysroot နှစ်ခုကို
container ထဲသို့ mount လုပ်ပြီး Flutter app ကို ARM64 GBM release အဖြစ် build ပါမယ်။

```bash
TARGET_SYSROOT="$PWD/00_setup_DWIN_LCD/.sysroot/target"
CROSS_SYSROOT="$PWD/00_setup_DWIN_LCD/.sysroot/cross"

docker run --rm -it \
	-v "$PWD:/workspace" \
	-v "$TARGET_SYSROOT:/opt/target-sysroot:ro" \
	-v "$CROSS_SYSROOT:/opt/cross-sysroot:ro" \
	-w /workspace \
	romrobotics/flutter_app_builder:arm64 \
	bash -ec '
		flutter-elinux pub get
		flutter-elinux build elinux \
			--release \
			--target-arch=arm64 \
			--target-backend-type=gbm \
			--target-compiler-triple=aarch64-linux-gnu \
			--target-sysroot=/opt/target-sysroot \
			--target-compiler-flags="--gcc-toolchain=/opt/cross-sysroot/usr -fuse-ld=lld -L/opt/cross-sysroot/usr/lib/gcc/aarch64-linux-gnu/8 -L/opt/cross-sysroot/usr/lib/aarch64-linux-gnu -L/opt/target-sysroot/usr/lib/aarch64-linux-gnu -Wno-unused-command-line-argument"
	'
```

Project က `POS_DATA_DIR` compile-time define ကို အသုံးပြုတယ်ဆိုရင် build command
ထဲမှာ အောက်ပါ option ကို ထပ်ထည့်ပါ:

```text
--dart-define=POS_DATA_DIR=/userdata/andromeda_pos
```

Build ပြီးရင် ARM64 bundle ကို ဒီနေရာမှာ ရပါမယ်:

```text
build/elinux/arm64/release/bundle/
```

Container က pub packages ရယူဖို့ internet လိုပါတယ်။ Build ပြီးနောက် ARM64 bundle
ဖိုင်များကို `build/elinux/arm64/release/bundle/` မှာ ရယူနိုင်ပါမယ်။