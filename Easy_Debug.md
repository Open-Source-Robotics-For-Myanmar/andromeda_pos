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

01 bundle push မလုပ်ခင် test မယ်။ 

```bash

test -x build/elinux/arm64/release/bundle/andromeda_pos \
  && echo "bundle ready"

test -f build/elinux/arm64/release/bundle/data/flutter_assets/assets/fonts/NotoSansMyanmarUI-Regular.otf \
  && test -f build/elinux/arm64/release/bundle/data/flutter_assets/assets/fonts/NotoSansMyanmarUI-Bold.otf \
  && grep -q NotoSansMyanmar build/elinux/arm64/release/bundle/data/flutter_assets/FontManifest.json \
  && echo "Myanmar fonts OK"

```



02 bundle push လုပ်မယ်။ 

```bash
tar -C build/elinux/arm64/release/bundle -cf /tmp/andromeda_pos_bundle.tar .
ls -lh /tmp/andromeda_pos_bundle.tar

adb push /tmp/andromeda_pos_bundle.tar /tmp/andromeda_pos_bundle.tar
```

03 service ရှိရင် kill မယ်။ 



```bash
adb shell 'systemctl stop andromeda-pos.service 2>/dev/null || true'

adb shell 'set -e
  rm -rf /opt/andromeda_pos.new
  mkdir -p /opt/andromeda_pos.new
  tar -xf /tmp/andromeda_pos_bundle.tar -C /opt/andromeda_pos.new

  if [ -d /opt/andromeda_pos/lib ]; then
    cp -a /opt/andromeda_pos/lib/libstdc++* /opt/andromeda_pos.new/lib/ 2>/dev/null || true
  fi
  if [ -d /opt/andromeda_pos/licenses ]; then
    cp -a /opt/andromeda_pos/licenses /opt/andromeda_pos.new/
  fi

  chown -R root:root /opt/andromeda_pos.new
  chmod 0755 /opt/andromeda_pos.new/andromeda_pos

  rm -rf /opt/andromeda_pos.old
  if [ -d /opt/andromeda_pos ]; then
    mv /opt/andromeda_pos /opt/andromeda_pos.old
  fi
  mv /opt/andromeda_pos.new /opt/andromeda_pos
  rm -rf /opt/andromeda_pos.old /tmp/andromeda_pos_bundle.tar
'

```

04 delivery checksum စစ်မယ်။ 

```bash

adb shell 'sha256sum \
  /opt/andromeda_pos/lib/libapp.so \
  /opt/andromeda_pos/data/flutter_assets/AssetManifest.bin \
  /opt/andromeda_pos/data/flutter_assets/assets/fonts/NotoSansMyanmarUI-Regular.otf'

sha256sum \
  build/elinux/arm64/release/bundle/lib/libapp.so \
  build/elinux/arm64/release/bundle/data/flutter_assets/AssetManifest.bin \
  build/elinux/arm64/release/bundle/data/flutter_assets/assets/fonts/NotoSansMyanmarUI-Regular.otf

```

05 data dir ဆောက်မယ်။ 

```bash

adb shell 'set -e
  mkdir -p /userdata/andromeda_pos
  chown -R linaro:linaro /userdata/andromeda_pos
  chmod 0755 /userdata/andromeda_pos
'

adb shell 'df -h /userdata; ls -la /userdata/andromeda_pos'
```

```bash
adb shell 'tar -C /userdata/andromeda_pos -cf /tmp/andromeda_pos_backup.tar . 2>/dev/null || true'
adb pull /tmp/andromeda_pos_backup.tar ./andromeda_pos_backup.tar
adb shell 'rm -f /tmp/andromeda_pos_backup.tar'
```


```bash
#service file push မယ်။ 
adb push 00_setup_dwin_lcd_device/andromeda-pos.service /tmp/andromeda-pos.service
```


app ကိုစမ်းသပ်မယ်။ 

```bash
adb shell 'set -e
  systemctl start andromeda-pos.service
  systemctl is-active andromeda-pos.service
'

adb shell 'systemctl status andromeda-pos.service --no-pager -l'
adb shell 'journalctl -u andromeda-pos.service -b --no-pager -n 80'
adb shell 'pgrep -a andromeda_pos || true'

```

