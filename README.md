## Docker workflow နဲ့ create/build/release လုပ်တဲ့အခါ host ရဲ့ Flutter SDK, host `PATH` က `flutter-elinux`, host `clang/lld` တွေကို မသုံးတော့ဘူး။ ဒါပေမယ့် အတိအကျပြောရင် အောက်ကလို ကွဲပါတယ်။

### Container run ချိန် (create/build/release)
- **Host ကနေ mount လုပ်တာ ၂ ခုပဲ**
  - `$PWD:/workspace` → project source
  - `$TARGET_SYSROOT:/opt/target-sysroot:ro` → `.sysroot/target` (DMG ထဲက rootfs)
- **Container/image ထဲက**
  - `/opt/flutter-elinux`, `/opt/flutter` (Flutter SDK 3.50.0)
  - `/opt/android-sdk` (adb)
  - `clang`, `lld`, `cmake`, `ninja`, `pkg-config`, Ubuntu packages
- **Output**
  - `build/elinux/arm64/release/bundle/` က mount ထားတဲ့ `/workspace` ထဲ ရေးတာမို့ host ရဲ့ `flutter_app/build/...` မှာ ပေါ်လာတယ်။

### ဒါပေမယ့် သတိထားရမယ့် အချက်တွေ
1. **`.sdk/` ကို host မှာ လိုနေဆဲ** — `docker build` လုပ်ချိန် Dockerfile က host ရဲ့ `00_setup_dwin_lcd_device/.sdk/flutter`, `.sdk/flutter-elinux`, `.sdk/pub-cache`, `.sdk/platform-tools.zip` ကို image ထဲ `COPY` လုပ်တယ်။ ဒါကြောင့် image ကို ပထမဆုံးတစ်ကြိမ် သို့မဟုတ် ပြန် build တဲ့အခါ host `.sdk` လိုတယ်။ Image ရပြီးသားဆိုရင်တော့ run ချိန်မှာ host `.sdk` မသုံးတော့ဘူး။
2. **Image build က host `.sdk` ကို download လုပ်ထားတဲ့ copy ဖြစ်တယ်** — `prepare_sdks.sh` ကို host ပေါ် တစ်ကြိမ် run ထားရတယ်။
3. **`pub get`** က container ရဲ့ `/home/dev/.pub-cache` (image ထဲ copy ထားတာ) ကို သုံးတယ်။ Package အသစ်လိုရင် internet လိုပြီး container layer ထဲ ရေးတယ်၊ host `~/.pub-cache` ကို မသုံးဘူး။
4. **Host manual workflow** (`03_setup_dev_environment.md`) မှာတော့ ဆန့်ကျင်ဘက် — host `.sdk/flutter-elinux`, host `clang/lld`, host `.sysroot/target` ကို တိုက်ရိုက်သုံးတယ်။
5. **Docker Engine + host kernel** ကတော့ အမြဲလိုတယ် (container က VM မဟုတ်လို့)။

အချုပ်အားဖြင့် — **Docker workflow မှာ build toolchain နဲ့ SDK အားလုံး container/image ထဲက; host ကနေ ယူတာက project source နဲ့ `.sysroot/target` ပဲ** (ပြီးတော့ image ကို build/rebuild လုပ်ချိန်မှာတော့ host `.sdk` ကို build context အဖြစ် လိုတယ်)။