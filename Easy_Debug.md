## Host Chrome မှာ web app ဖွင့်ပြီး target hardware ပေါ် deploy မလုပ်ခင် feature စမ်းသပ်ခြင်း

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

## ARM64 Release Build တည်ဆောက်ခြင်း

Project root မှာ အောက်ပါ command ကို run ပါ။ Project နှင့် target sysroot ကို
container ထဲသို့ mount လုပ်ပြီး Flutter app ကို ARM64 GBM release အဖြစ် build ပါမယ်။

```bash
TARGET_SYSROOT="$PWD/00_setup_dwin_lcd_device/.sysroot/target"

docker run --rm -it \
	-v "$PWD:/workspace" \
	-v "$TARGET_SYSROOT:/opt/target-sysroot:ro" \
	-w /workspace \
	romrobotics/flutter_elinux_builder:ubuntu22 \
	bash -ec '
		flutter-elinux pub get
		flutter-elinux build elinux \
			--release \
			--target-arch=arm64 \
			--target-backend-type=gbm \
			--target-compiler-triple=aarch64-linux-gnu \
			--target-sysroot=/opt/target-sysroot \
			--target-compiler-flags="--gcc-toolchain=/opt/target-sysroot/usr -fuse-ld=lld -L/opt/target-sysroot/usr/lib/gcc/aarch64-linux-gnu/10 -L/opt/target-sysroot/usr/lib/aarch64-linux-gnu -Wno-unused-command-line-argument"
	'
```


## Deploy လုပ်လိုက်ပါက ။

01_use_dockerimages_to_build_flutterapp/03_deploy_via_adb.md

ကိုဖတ်ပြီးလုပ်ပါ။ 