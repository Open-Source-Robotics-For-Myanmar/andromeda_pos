# ADB ကနေ Linux device ဆီ Andromeda POS deploy လုပ်ခြင်း (DWIN RK3568 + အခြား Linux devices)

ဒီစာရွက်စာတမ်းက `flutter_app` ကို Linux host ပေါ်က `adb` နဲ့ RK3568
Debian device ဆီ တိုက်ရိုက် deploy လုပ်ပြီး၊ desktop environment (LightDM/Xorg)
ကို မတက်စေဘဲ boot နဲ့တင် Flutter POS app ကိုပဲ systemd service အနေနဲ့
တန်းတက်စေမယ့် အဆင့်ဆင့် လမ်းညွှန်ချက် ဖြစ်ပါတယ်။

- ဒါက image flash လုပ်တာ မဟုတ်ပါ။ device ပေါ်ကို ADB နဲ့ app နဲ့ service
  ကို update လုပ်တာပါ။
- အောက်က command တွေကို host ပေါ်က `flutter_app` directory ထဲမှာ
  run ပါ။ device ထဲကို ဝင်ဖို့ permission ရှိမှသာ run ပါ။
- Device ADB address ကို လိုအပ်ရင် ကိုယ့် device IP နဲ့ အစားထိုးပါ။
  ဥပမာမှာ `192.168.1.10:5555` ကို သုံးထားပါတယ်။
- Section 1–10 က DWIN/RK3568 Debian အတွက် ဖြစ်ပြီး၊ **section 11** မှာ
  desktop environment မတူတဲ့ Linux devices နဲ့ desktop မပါဘဲ kernel + shell
  ပဲရှိတဲ့ devices အတွက် လိုအပ်တာတွေကို ဖော်ပြထားပါတယ်။

## 0. ADB connection နဲ့ root shell စစ်ဆေးခြင်း

```bash
cd /home/mr_robot/Desktop/Git2/andromeda_pos

export ANDROID_SERIAL=192.168.1.10:5555
adb disconnect "$ANDROID_SERIAL" 2>/dev/null || true
adb connect "$ANDROID_SERIAL"
adb devices -l

adb shell 'id; uname -a; systemctl --version | head -1'
```

လိုအပ်တာတွေ:

- `adb devices -l` မှာ device က `device` state ဖြစ်ရမယ်။
- `adb shell id` ရဲ့ output က `uid=0(root)` ဖြစ်ရမယ်။
  - `/opt/andromeda_pos`, `/etc/systemd/system` နဲ့ systemd ကို ပြင်ရမှာမို့
    root shell မရှိရင် ဆက်မလုပ်ပါနဲ့။
  - `adb root` ကို စမ်းနိုင်ပါတယ်။ မရရင် device ရဲ့ root console/serial
    နဲ့ root shell ရှိမှ ဆက်လုပ်ပါ။

## 1. ARM64 GBM release bundle ရှိ/မရှိ စစ်ဆေးခြင်း

Build ထားပြီးသား bundle ရှိမရှိ အရင်စစ်ပါ:

```bash
test -x build/elinux/arm64/release/bundle/andromeda_pos \
  && echo "bundle ready"

test -f build/elinux/arm64/release/bundle/data/flutter_assets/assets/fonts/NotoSansMyanmarUI-Regular.otf \
  && test -f build/elinux/arm64/release/bundle/data/flutter_assets/assets/fonts/NotoSansMyanmarUI-Bold.otf \
  && grep -q NotoSansMyanmar build/elinux/arm64/release/bundle/data/flutter_assets/FontManifest.json \
  && echo "Myanmar fonts OK"
```

Bundle မရှိသေးရင် `flutter_app/README.md` ရဲ့ **flutter-elinux setup** အပိုင်းကို
လုပ်ပြီး အောက်က command နဲ့ ARM64 GBM release bundle build ပါ။
(`00_setup_dwin_lcd_device/.sdk` နဲ့ `00_setup_dwin_lcd_device/.sysroot/target` ကို
အရင်ပြင်ထားဖို့ လိုပါတယ်။)

```bash
cd /home/mr_robot/Desktop/Git2/andromeda_pos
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

> `POS_DATA_DIR=/userdata/andromeda_pos` ကို compile-time define လုပ်ထားတဲ့အတွက်
> POS database နဲ့ keyboard preference တွေက
> `/userdata/andromeda_pos/pos_data.json` နဲ့
> `/userdata/andromeda_pos/keyboard_prefs.json` မှာ သိမ်းပါတယ်။

### Gallery နဲ့ USB webcam

ပုံတွေကို `/userdata/andromeda_pos/gallery/` မှာ JPEG ဖိုင်အဖြစ် သိမ်းပါတယ်။
Backup ပြန်တင်တဲ့အခါ ဒီ folder ကိုပါ ထည့်ပေးပါ။ USB webcam အတွက်
service user မှာ `/dev/video*` ကို အသုံးပြုခွင့် ရှိရပါမယ်။
Device မှာ GStreamer ပါမပါ အောက်က command တွေနဲ့ စစ်နိုင်ပါတယ်။

```bash
adb shell 'ls -l /dev/video*'
adb shell 'gst-launch-1.0 --version'
adb shell 'for plugin in v4l2src decodebin videorate videoconvert videoscale jpegdec jpegenc fdsink; do gst-inspect-1.0 "$plugin" >/dev/null || echo "Missing $plugin"; done'
```

Debian မှာ လိုအပ်တဲ့ package တွေက `gstreamer1.0-tools`၊
`gstreamer1.0-plugins-base` နဲ့ `gstreamer1.0-plugins-good` ဖြစ်ပါတယ်။
**Gallery → Camera** မှာ preview မြင်ရရင် **Take photo** နှိပ်ပါ။
Video device တစ်ခုထက်ပိုရင် အပေါ်က စာရင်းမှာ ပြောင်းရွေးနိုင်ပါတယ်။
Webcam ကို နောက်မှတပ်ရင် **Retry** နှိပ်ပါ။

### Settings မှာ Keyboard နဲ့ Database backup သတ်မှတ်ခြင်း

- **On-screen keyboard** ပိတ်ထားရင် Login မှာပါ keyboard မပေါ်တော့လို့
  physical keyboard ချိတ်ပြီးမှ ပိတ်သုံးပါ။
- **Back up now** နှိပ်ရင် `/userdata/andromeda_pos/json_backup/` ထဲမှာ ရက်စွဲ၊ အချိန်ပါတဲ့ JSON ဖိုင်
  သိမ်းပေးပါတယ်။ Service user က ဒီ folder မှာ ဖတ်၊ ရေးခွင့် ရှိရပါမယ်။
- **Daily backup** ကိုဖွင့်ပြီး စက်ရဲ့ဒေသစံတော်ချိန်အတိုင်း နာရီ၊ မိနစ်ရွေးပါ။
  App ပိတ်ထားချိန်မှာ လွတ်သွားရင် ပြန်ဖွင့်တဲ့အခါ တစ်ကြိမ်ယူပေးပါတယ်။
- Owner ရဲ့ **Restore database** မှာ ဒီ folder ထဲက JSON ရွေးပြီး အတည်ပြုပါ။
  လက်ရှိ database ကိုလည်း backup တစ်ခု အရင်သိမ်းပါတယ်။
  ပြန်တင်ပြီးရင် backup ထဲက account နဲ့ ပြန်ဝင်ပါ။
- **အရင် version ရဲ့ /tmp/json_backup/ ဖိုင်တွေက စက်ပြန်ဖွင့်ရင် ပျောက်နိုင်ပါတယ်။** အရေးကြီးတဲ့ JSON နဲ့
  `/userdata/andromeda_pos/gallery/` ပုံတွေကို သီးခြားကူးထားပါ။

## 2. Device ပေါ်ကို bundle push လုပ်ခြင်း

```bash
tar -C build/elinux/arm64/release/bundle -cf /tmp/andromeda_pos_bundle.tar .
ls -lh /tmp/andromeda_pos_bundle.tar

adb push /tmp/andromeda_pos_bundle.tar /tmp/andromeda_pos_bundle.tar
```

## 3. `/opt/andromeda_pos` ထဲကို app files အစားထိုးခြင်း

App ကို ရပ်ထားပြီး staging directory တစ်ခုထဲ extract လုပ်ကာ swap လုပ်ပါတယ်။
ရှိပြီးသား `/opt/andromeda_pos` ထဲက bundled `libstdc++` နဲ့ license ရှိရင်
staging ထဲကို ပြန်ကူးထားတာမို့ အရင် data/files မပျက်ပါဘူး။

```bash
adb shell 'systemctl stop andromeda-pos.service 2>/dev/null || true'
```

```bash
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

Push ဖြစ်တာ မှန်မမှန် hash နဲ့ စစ်ပါ:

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

နှစ်ဖက်က hash တွေ တူရပါမယ်။

## 4. Data directory ပြင်ဆင်ခြင်း

App က `linaro` user အနေနဲ့ run မှာမို့ `/userdata/andromeda_pos` ကို
`linaro:linaro` ownership ပေးပါ။

```bash
adb shell 'set -e
  mkdir -p /userdata/andromeda_pos
  chown -R linaro:linaro /userdata/andromeda_pos
  chmod 0755 /userdata/andromeda_pos
'

adb shell 'df -h /userdata; ls -la /userdata/andromeda_pos'
```

- `/userdata/andromeda_pos/pos_data.json` — POS database
- `/userdata/andromeda_pos/keyboard_prefs.json` — keyboard on/off, language, position and size
- `/userdata/andromeda_pos/gallery/` — product photos
- `/userdata/andromeda_pos/backup_schedule.json` — daily backup schedule
- Data အဟောင်းကို မဖျက်ချင်ရင် ဒီအဆင့်မှာ `pos_data.json` ကို မဖျက်ပါနဲ့။
- လိုအပ်ရင် backup ကူးထားနိုင်ပါတယ်:

```bash
adb shell 'tar -C /userdata/andromeda_pos -cf /tmp/andromeda_pos_backup.tar . 2>/dev/null || true'
adb pull /tmp/andromeda_pos_backup.tar ./andromeda_pos_backup.tar
adb shell 'rm -f /tmp/andromeda_pos_backup.tar'
```

## 5. systemd service install လုပ်ခြင်း

Service file က `00_setup_dwin_lcd_device/andromeda-pos.service` ကို သုံးနိုင်ပါတယ်။
ဒါမှမဟုတ် အောက်က content အတိုင်း `/tmp/andromeda-pos.service` ကို
ဖန်တီးပါ။

```ini
[Unit]
Description=Andromeda POS Flutter eLinux application (GBM)
After=systemd-user-sessions.service systemd-udev-trigger.service
RequiresMountsFor=/userdata

[Service]
Type=simple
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

အရေးကြီးတဲ့အချက်များ:

- `ExecStart=/opt/andromeda_pos/andromeda_pos --bundle=/opt/andromeda_pos` —
  `--bundle` argument မပါရင် runner က ချက်ချင်း exit ဖြစ်ပြီး screen ပေါ်မှာ
  kernel logo ပဲ ကျန်နေပါလိမ့်မယ်။
- `WantedBy=multi-user.target` — desktop graphical target မလိုဘဲ boot နဲ့တင်
  app service စတင်ဖို့။
- `User=linaro` နဲ့ `SupplementaryGroups=video input render` — DRM/GBM display
  နဲ့ touch input ကို access ရဖို့။
- `LD_LIBRARY_PATH=/opt/andromeda_pos/lib` — bundled `libstdc++` ရှိရင်
  အဲဒါကို load ဖို့။
- `ExecStartPre=+...` — `/userdata/andromeda_pos` ကို root အနေနဲ့
  ဖန်တီးပြီး `linaro:linaro` ownership ပေးဖို့။

Service file ကို push ပြီး install/enable လုပ်ပါ:

```bash
adb push 00_setup_dwin_lcd_device/andromeda-pos.service /tmp/andromeda-pos.service
```

```bash
adb shell 'set -e
  install -o root -g root -m 0644 /tmp/andromeda-pos.service /etc/systemd/system/andromeda-pos.service
  rm -f /tmp/andromeda-pos.service
  systemctl daemon-reload
  systemctl enable andromeda-pos.service
'
```

## 6. Desktop environment မတက်အောင် ပိတ်ပြီး multi-user target ကို default လုပ်ခြင်း

LightDM/Xorg ကို ပိတ်ပြီး boot default ကို `multi-user.target` ပြောင်းပါတယ်။
ဒါဆိုရင် desktop environment မတက်ဘဲ systemd service ကနေ Flutter POS app
ကိုပဲ DRM/GBM နဲ့ တန်းတက်စေမှာပါ။

```bash
adb shell 'set -e
  systemctl stop display-manager.service 2>/dev/null || true
  systemctl stop lightdm.service 2>/dev/null || true
  systemctl disable display-manager.service 2>/dev/null || true
  systemctl disable lightdm.service 2>/dev/null || true
  systemctl mask lightdm.service 2>/dev/null || true
  rm -f /etc/systemd/system/display-manager.service
  systemctl daemon-reload
  systemctl set-default multi-user.target
'
```

စစ်ဆေးပါ:

```bash
adb shell 'systemctl get-default'
adb shell 'systemctl is-enabled lightdm.service || true'
adb shell 'systemctl is-active lightdm.service || true'
adb shell 'ls -l /etc/systemd/system/display-manager.service 2>&1 || true'
adb shell 'pgrep -a Xorg || true'
```

မျှော်မှန်းရလဒ်:

- `systemctl get-default` → `multi-user.target`
- `is-enabled lightdm.service` → `masked`
- `is-active lightdm.service` → `inactive`
- `display-manager.service` file မရှိ
- `pgrep -a Xorg` → output မရှိ

## 7. App ကို ချက်ချင်း စမ်းသပ်ခြင်း

```bash
adb shell 'set -e
  systemctl start andromeda-pos.service
  systemctl is-active andromeda-pos.service
'

adb shell 'systemctl status andromeda-pos.service --no-pager -l'
adb shell 'journalctl -u andromeda-pos.service -b --no-pager -n 80'
adb shell 'pgrep -a andromeda_pos || true'
```

App process ရှိရမယ်။ Screen ပေါ်မှာ kernel logo မဟုတ်ဘဲ Flutter POS ရဲ့
first-run setup / sign-in/page UI ပေါ်ရမယ်။
Keyboard က text field ကို tap လုပ်ရင် အလိုအလျောက် ပေါ်လာရမယ်။

## 8. Reboot ပြီး autostart စစ်ဆေးခြင်း

```bash
adb reboot
```

Device reboot ပြီး network ADB ပြန်ရနိုင်ဖို့ ခဏစောင့်ပြီး:

```bash
adb connect "$ANDROID_SERIAL"
adb devices -l
adb wait-for-device

adb shell 'systemctl get-default'
adb shell 'systemctl is-active lightdm.service || true'
adb shell 'systemctl is-active andromeda-pos.service'
adb shell 'systemctl status andromeda-pos.service --no-pager -l'
adb shell 'journalctl -u andromeda-pos.service -b --no-pager -n 60'
```

မျှော်မှန်းရလဒ်:

- `multi-user.target`
- `lightdm.service` → `inactive`
- `andromeda-pos.service` → `active`
- Desktop/Xorg မတက်ဘဲ POS app က boot နဲ့တင် screen ပေါ်နေရမယ်။

`adb connect` ကို device network ပြန်မရသေးခင် run မိရင် ခဏစောင့်ပြီး
ထပ်လုပ်ပါ။

## 9. နောက်ပိုင်း app version အသစ် deploy လုပ်ခြင်း

Data မပျက်စေဘဲ app update လုပ်ချင်ရင်:

1. Bundle အသစ် build ပါ (section 1)
2. `tar` နဲ့ push ပါ (section 2)
3. Section 3 ရဲ့ staging swap script ကို run ပါ
4. Service ကို restart ပါ:

```bash
adb shell 'systemctl restart andromeda-pos.service'
adb shell 'systemctl status andromeda-pos.service --no-pager -l'
```

`/userdata/andromeda_pos` ထဲက `pos_data.json` နဲ့ `keyboard_prefs.json` ကို
ဒီ steps တွေက မထိပါဘူး။

## 10. မူလ desktop environment ပြန်လိုချင်ရင်

```bash
adb shell 'set -e
  systemctl stop andromeda-pos.service 2>/dev/null || true
  systemctl disable andromeda-pos.service 2>/dev/null || true
  systemctl unmask lightdm.service 2>/dev/null || true
  systemctl daemon-reload
  systemctl set-default graphical.target
  systemctl enable lightdm.service
  systemctl restart lightdm.service
'
```

## 11. အခြား Linux devices များအတွက် (Desktop ပါပြီး/မပါ device များ)

ဒီ section က DWIN/RK3568 တစ်ခုတည်းအတွက် မဟုတ်ဘဲ flutter-elinux GBM
bundle ကို အခြား Linux device တွေမှာ deploy လုပ်တဲ့အခါ လိုအပ်တာတွေကို
ရှင်းပြထားပါတယ်။ Desktop environment မတူတဲ့ devices (GNOME, KDE Plasma,
XFCE, LXDE/LXQt, MATE, Cinnamon, X11/Wayland) နဲ့ kernel version မတူတဲ့
devices တွေကို စဉ်းစားထားပါတယ်။

### 11.1 flutter-elinux GBM bundle ရဲ့ အားသာချက်

- Desktop environment ပါပြီးသား Linux device ဆိုရင် Flutter SDK, Android
  runtime, GBoard/IBus/Fcitx IME, GTK/Qt dependency စတဲ့ additional package
  တွေ ထပ်မတင်ရပါဘူး။ Build ထားတဲ့ bundle ကို push ပြီး run နိုင်ပါတယ်။
- App က X11/Wayland/LightDM ကို မမှီခိုဘဲ DRM/KMS + GBM + EGL နဲ့
  တိုက်ရိုက် render လုပ်ပြီး keyboard ကလည်း app ထဲမှာပဲ ပါထားပါတယ်။
- ဒါပေမယ့် GBM app က display output ကို DRM master အနေနဲ့ ကိုင်တာမို့
  desktop/compositor တစ်ချိန်တည်း run နေရင် display ကို မရနိုင်ပါဘူး။
  Desktop device မှာ app ကို စမ်းဖို့ desktop session/display manager ကို
  ခဏ stop လုပ်ပြီး run ပါ။ Boot နဲ့တင် app ပဲပေါ်စေချင်ရင် section 11.2
  အတိုင်း display manager ကို disable/mask လုပ်ပြီး `multi-user.target`
  ကို သုံးပါ။ Desktop environment ကို uninstall လုပ်ရန် မလိုပါဘူး။
- လက်ရှိ ARM64 bundle က:
  - `aarch64` ELF64 executable
  - glibc `>= 2.18`
  - libstdc++ `GLIBCXX_3.4.26` (system မှာ မရှိရင် bundled
    `libstdc++.so.6.0.28` သုံး)
  - DRM/KMS, GBM, EGL/GLES, libinput, udev, xkbcommon, fontconfig, libsystemd
    စတဲ့ runtime libraries
  ကို မှီခိုပါတယ်။ Kernel version ထက် DRM/KMS driver, GPU userspace
  (EGL/GLES/GBM) နဲ့ panel/device-tree display configuration အလုပ်လုပ်
  မလုပ်က ပိုအရေးကြီးပါတယ်။

### 11.2 Desktop environment ပါပြီးသား Linux device များ

#### 1) Device/desktop environment ကို စစ်ဆေးခြင်း

```bash
adb shell 'cat /etc/os-release; uname -m; ps -p 1 -o comm='
adb shell 'systemctl --version 2>/dev/null | head -1'
adb shell 'systemctl list-unit-files 2>/dev/null | grep -Ei "lightdm|gdm|sddm|xdm|lxdm|ly|greetd|display-manager" || true'
adb shell 'pgrep -a -f "Xorg|Xwayland|wayland|weston|sway|labwc|gnome-shell|kwin|xfwm|openbox" || true'
```

ဒီ output ကနေ device က systemd သုံးလား၊ ဘယ် display manager
(LightDM/GDM/SDDM/XDM/LXDM/LY/Greetd) သုံးလား၊ X11 သို့မဟုတ် Wayland
သုံးလား သိရပါမယ်။

#### 2) Bundle deploy လုပ်ခြင်း

Section 1–4 အတိုင်း bundle ကို `/opt/andromeda_pos` ဆီ push လုပ်ပါ။
Desktop device တွေမှာ DRM/GBM/EGL/input libraries အများအားဖြင့်
ရှိပြီးသားဖြစ်လို့ additional package ထပ်မလိုအပ်ပါဘူး။ ဒါပေမယ့်
လိုအပ်တဲ့ library ရှိမရှိ `ldd` နဲ့ စစ်ပါ:

```bash
adb shell 'for f in \
  /opt/andromeda_pos/andromeda_pos \
  /opt/andromeda_pos/lib/libflutter_elinux_gbm.so \
  /opt/andromeda_pos/lib/libflutter_engine.so; do
    echo "== $f"
    ldd "$f" 2>&1 | grep "not found" || echo "all found"
  done'
```

`not found` ရှိရင် distro ရဲ့ package manager နဲ့ သက်ဆိုင်ရာ library
(ဥပမာ Debian/Ubuntu: `libgbm1`, `libegl1`, `libgles2`, `libdrm2`,
`libxkbcommon0`, `libinput10`, `libudev1`, `libsystemd0`, `libfontconfig1`,
`libstdc++6`) ကို install လုပ်ပါ သို့မဟုတ် matching vendor/Mesa GPU
library ကို သုံးပါ။ Distro တစ်ခုနဲ့တစ်ခု package name မတူနိုင်ပါ။

#### 3) Service user နဲ့ permission စစ်ဆေးခြင်း

App ကို `root` မဟုတ်ဘဲ service user နဲ့ run မယ်ဆိုရင် အဲဒီ user က
`video`, `input`, `render` groups ထဲ ပါရမယ်။

```bash
adb shell 'id linaro 2>/dev/null || true'
adb shell 'getent group video input render || true'
# linaro user မရှိရင် ကိုယ့် device ရဲ့ user အမည်ကို service ထဲမှာ ပြောင်းပါ
adb shell 'usermod -aG video,input,render linaro 2>/dev/null || true'
```

`linaro` user မရှိတဲ့ generic Linux device ဆိုရင် `andromeda-pos.service`
ထဲက `User=`, `Group=`, `HOME`, `XDG_DATA_HOME`, `chown` နေရာတွေကို
ကိုယ့် device ရဲ့ user နဲ့ လိုက်ပြောင်းပါ။

#### 4) Desktop/compositor ကို ခဏ stop လုပ်ပြီး စမ်းခြင်း

Section 5 အတိုင်း `andromeda-pos.service` ကို install/enable လုပ်ထားပြီး
service user/data path ကို device နဲ့ ကိုက်အောင် ပြောင်းထားရပါမယ်။

Systemd device မှာ detected display manager unit ကို stop လုပ်ပါ
(ဥပမာ `gdm.service`/`gdm3.service`/`sddm.service`/`lightdm.service`/
`display-manager.service`):

```bash
adb shell 'systemctl stop gdm.service'
# ဥပမာ: systemctl stop sddm.service / lightdm.service / display-manager.service

adb shell 'systemctl start andromeda-pos.service'
adb shell 'systemctl status andromeda-pos.service --no-pager -l'
```

Manual Wayland compositor (sway/Hyprland/weston) သို့မဟုတ် `startx` နဲ့
run ထားတဲ့ desktop ဖြစ်ရင် အဲဒီ session ကို logout/exit လုပ်ပြီး
TTY မှာ run ပါ။ Desktop compositor က DRM master ကို မလွှတ်သေးရင်
app က display မရနိုင်ပါဘူး။

#### 5) Boot နဲ့တင် desktop မတက်ဘဲ app ပဲပေါ်စေချင်ရင် (generic systemd)

`DM_UNIT` ကို အပေါ်က စစ်ထားတဲ့ unit နဲ့ အစားထိုးပါ:

```bash
DM_UNIT=lightdm.service   # ဥပမာ: gdm.service / gdm3.service / sddm.service / lightdm.service / xdm.service / ly.service / display-manager.service

adb shell "systemctl stop $DM_UNIT 2>/dev/null || true"
adb shell "systemctl disable $DM_UNIT 2>/dev/null || true"
adb shell "systemctl mask $DM_UNIT 2>/dev/null || true"
adb shell 'set -e
  rm -f /etc/systemd/system/display-manager.service
  systemctl daemon-reload
  systemctl set-default multi-user.target
'
adb shell 'systemctl reboot'
```

Reboot ပြီးနောက် desktop/LightDM/GDM/SDDM မတက်ဘဲ `andromeda-pos.service`
က `multi-user.target` ကနေ တန်းတက်လာရပါမယ်။

စစ်ဆေးရန်:

```bash
adb shell 'systemctl get-default; systemctl is-active '"$DM_UNIT"' 2>/dev/null || true; systemctl is-active andromeda-pos.service'
adb shell 'pgrep -a -f "Xorg|Xwayland|wayland|gnome-shell|kwin|sway" || true'
```

### 11.3 Kernel + shell ပဲပါပြီး Desktop environment မပါတဲ့ device များ

Minimal Linux device (desktop environment မပါ၊ package အလွန်နည်း၊
systemd မရှိတာလည်း ဖြစ်နိုင်) မှာ app မတက်အောင် အောက်ပါအချက်တွေကို
တစ်ခုချင်း စစ်ရပါမယ်။

#### A. Architecture နဲ့ libc/libstdc++ ကိုက်ညီမှု

```bash
adb shell 'uname -m; ldd --version 2>&1 | head -1; ls -l /lib/ld-linux* 2>/dev/null || true'
adb shell 'strings /usr/lib/aarch64-linux-gnu/libstdc++.so.6 2>/dev/null | grep -m1 GLIBCXX_3.4.26 || true'
```

- `uname -m` က `aarch64` ဖြစ်ရမယ်။ `armv7l`, `x86_64`, `riscv64` စသည်ဖြစ်ရင်
  ဒီ bundle ကို တိုက်ရိုက် run လို့မရပါ။ အဲဒီ architecture အတွက်
  flutter-elinux နဲ့ cross toolchain/sysroot ပြန်ပြီး rebuild ရပါမယ်။
- glibc `>= 2.18` လိုပါတယ်။
- `GLIBCXX_3.4.26` မရှိရင် (ဥပမာ Debian 10/Buster လို အဟောင်း image)
  bundled `libstdc++.so.6.0.28` ကို `/opt/andromeda_pos/lib/` ထဲ ထည့်ပြီး
  service မှာ `LD_LIBRARY_PATH=/opt/andromeda_pos/lib` ပေးပါ။
  DMG10600C101-40WTCZOS-1.img (Debian 11 Bullseye) မှာတော့
  `GLIBCXX_3.4.26` ပါပြီးသားဖြစ်ပါတယ်။
- glibc version နိမ့်လွန်းရင် သို့မဟုတ် musl-based minimal system ဖြစ်ရင်
  ဒီ glibc bundle မကိုက်ပါဘူး။ Target device ရဲ့ glibc/toolchain/sysroot
  နဲ့ ပြန် build ရပါမယ်။

#### B. Runtime shared libraries ဖြည့်စွက်ခြင်း

Prebuilt bundle က အောက်ပါ libraries တွေကို လိုအပ်ပါတယ်:

- `libEGL.so.1`, `libGLESv2.so.2`, `libgbm.so.1`, `libdrm.so.2`
- `libxkbcommon.so.0`, `libinput.so.10`, `libudev.so.1`
- `libsystemd.so.0` (prebuilt embedder က link ထားတယ်; non-systemd distro
  ဆိုရင် compatibility package လိုနိုင်တယ် သို့မဟုတ် embedder ကို
  target sysroot နဲ့ rebuild ရမယ်)
- `libfontconfig.so.1`, `libstdc++.so.6`, `libgcc_s.so.1`, `libc.so.6`
- ကိုယ့် SoC/GPU အတွက် vendor GPU userspace EGL/GLES libraries
  (ဥပမာ RK3568 Mali Bifrost/G52 vendor `libmali` သို့မဟုတ် Mesa
  Panfrost driver)

Missing library စစ်ရန်:

```bash
adb shell 'for f in \
  /opt/andromeda_pos/andromeda_pos \
  /opt/andromeda_pos/lib/libflutter_elinux_gbm.so \
  /opt/andromeda_pos/lib/libflutter_engine.so; do
    echo "== $f"
    ldd "$f" 2>&1
  done'
```

Debian/Ubuntu-minimal မှာ ဥပမာ:

```bash
apt-get update
apt-get install -y \
  libc6 libstdc++6 libegl1 libgles2 libgbm1 libdrm2 \
  libxkbcommon0 libinput10 libudev1 libsystemd0 libfontconfig1
# + ကိုယ့် SoC အတွက် vendor GPU/EGL/GLES package
```

- Package အမည်တွေက distro အလိုက် ကွဲပြားနိုင်ပါတယ်။
- Distro ရဲ့ SONAME က bundle လိုတဲ့ SONAME နဲ့ မတူရင် (ဥပမာ
  `libinput.so.10` မရှိဘဲ version အသစ်ပဲရှိရင်) symlink လုပ်ရုံနဲ့
  မလုံလောက်ဘဲ ABI mismatch ဖြစ်နိုင်ပါတယ်။ အဲဒီအခါ target device ရဲ့
  sysroot နဲ့ bundle ကို ပြန် rebuild ရပါမယ်။

#### C. Kernel / DRM / GBM / GPU / touch input စစ်ဆေးခြင်း

```bash
adb shell 'ls -l /dev/dri /dev/input 2>&1'
adb shell 'for c in /sys/class/drm/card*-*/status; do [ -e "$c" ] && echo -n "$c: " && cat "$c"; done'
adb shell 'cat /proc/modules | grep -Ei "drm|rockchip|mali|panfrost|gpu|adreno|etnaviv" || true'
adb shell 'dmesg | grep -Ei "drm|gpu|mali|panfrost|panel|backlight" | tail -60'
adb shell 'id linaro 2>/dev/null; ls -l /dev/dri/card0 /dev/dri/renderD128 2>&1'
```

လိုအပ်ချက်များ:

- `/dev/dri/card0` (display/DRM master) နဲ့ များသောအားဖြင့်
  `/dev/dri/renderD128` (GPU rendering) ရှိရမယ်။
- Kernel မှာ DRM/KMS driver နဲ့ device-tree panel/DSI/HDMI/backlight
  configuration ရှိရမယ်။ `/dev/fb0` ပဲရှိပြီး DRM/KMS မရှိရင်
  GBM backend မလုပ်ပါဘူး။
- GPU userspace EGL/GLES/GBM library က kernel GPU driver နဲ့ ကိုက်ညီရမယ်။
  RK3568 မှာ Mali Bifrost vendor userspace (သို့မဟုတ် Mesa Panfrost)
  လိုအပ်ပါတယ်။
- Touchscreen အတွက် `/dev/input/event*` ရှိရမယ်။
- Service user က `video`, `input`, `render` groups ထဲ ပါရမယ်။
  Permission စစ်ရန်:

```bash
adb shell 'id linaro; ls -l /dev/dri/card0 /dev/dri/renderD128 /dev/input/event* 2>&1'
```

- Display panel/GPU driver မရှိသေးရင် kernel config/module/device-tree နဲ့
  GPU userspace ကို အရင်ပြင်ရပါမယ်။ App ကို ဘယ်လောက်ပြင်ပြင်
  hardware/kernel အဆင့်မှာ DRM/GBM/EGL မရှိရင် screen မပေါ်နိုင်ပါဘူး။

#### D. Data directory နဲ့ service user (generic Linux)

DWIN image ရဲ့ `/userdata/andromeda_pos` က DWIN partition layout အတွက်ပါ။
Generic Linux device မှာ `/userdata` မရှိနိုင်ပါဘူး။ နည်းလမ်းနှစ်ခုရှိပါတယ်:

1. `/userdata/andromeda_pos` directory ကို ဖန်တီးပြီး service user ကို
   ownership ပေးခြင်း (bundle ကို ပြန် rebuild မလိုပါ):

```bash
adb shell 'mkdir -p /userdata/andromeda_pos && chown -R andromeda:andromeda /userdata/andromeda_pos'
# service file ထဲက User/Group/chown ကို ကိုယ့် device user နဲ့ လိုက်ပြောင်းပါ
```

2. ကိုယ့် distro ရဲ့ သင့်တော်တဲ့ path ကို သုံးချင်ရင် `POS_DATA_DIR` ကို
   compile-time define ပြောင်းပြီး bundle ပြန် build ပါ:

```bash
flutter-elinux build elinux \
  --release \
  --target-arch=arm64 \
  --target-backend-type=gbm \
  --target-compiler-triple=aarch64-linux-gnu \
  --target-sysroot=<target-sysroot> \
  --target-compiler-flags="<target-compiler-flags>" \
  --dart-define=POS_DATA_DIR=/var/lib/andromeda_pos
```

ပြီးရင် service ရဲ့ `ExecStartPre` / `chown` ကို အဲဒီ path အတိုင်း
ပြောင်းပါ။ Data files များ:

- `<POS_DATA_DIR>/pos_data.json` — POS local JSON database
- `<POS_DATA_DIR>/keyboard_prefs.json` — keyboard on/off, language, position and size
- `<POS_DATA_DIR>/gallery/` — product photos

Generic Linux device မှာ `linaro` user မရှိရင် service user အသစ်
ဖန်တီးနိုင်ပါတယ် (ဥပမာ Debian/Ubuntu):

```bash
adduser --system --group --home /opt/andromeda_pos andromeda 2>/dev/null || true
usermod -aG video,input,render andromeda 2>/dev/null || true
install -d -o andromeda -g andromeda -m 0755 /userdata/andromeda_pos
```

Systemd service ထဲမှာ `User=andromeda`, `Group=andromeda`,
`HOME=/home/andromeda` သို့မဟုတ် `/opt/andromeda_pos` စသည်ဖြင့်
လိုက်ပြောင်းပါ။

#### E. Init system မတူတဲ့ device တွေမှာ autostart လုပ်ခြင်း

**Systemd ရှိရင်:** Section 5 အတိုင်း `andromeda-pos.service` ကို
install/enable လုပ်ပါ။ Service user/data path ကို generic device နဲ့
ကိုက်အောင် ပြောင်းဖို့ မမေ့ပါနဲ့။

**OpenRC (Alpine/Gentoo စသည်) ရှိရင်:** `/etc/init.d/andromeda-pos` ကို
အောက်က template အတိုင်း ဖန်တီးပါ (user/data path ကို လိုက်ပြောင်းပါ):

```sh
#!/sbin/openrc-run
description="Andromeda POS Flutter eLinux app"
command="/opt/andromeda_pos/andromeda_pos"
command_args="--bundle=/opt/andromeda_pos"
command_user="linaro:linaro"
directory="/opt/andromeda_pos"
command_background="yes"
pidfile="/run/andromeda-pos.pid"
export LD_LIBRARY_PATH="/opt/andromeda_pos/lib"

depend() {
  need localmount
  after bootmisc
}

start_pre() {
  mkdir -p /userdata/andromeda_pos
  chown linaro:linaro /userdata/andromeda_pos
}
```

```bash
chmod 0755 /etc/init.d/andromeda-pos
rc-update add andromeda-pos default
rc-service andromeda-pos start
```

**SysVinit / BusyBox init ရှိရင်:** `/etc/init.d/andromeda-pos` ကို
အောက်က template အတိုင်း ဖန်တီးပါ (system မှာ `start-stop-daemon`
မရှိရင် `su`/`nohup` branch ကို သုံးပါ):

```sh
#!/bin/sh
APP_DIR=/opt/andromeda_pos
APP_USER=linaro
DATA_DIR=/userdata/andromeda_pos
LOG=/var/log/andromeda_pos.log

start() {
  mkdir -p "$DATA_DIR"
  chown "$APP_USER:$APP_USER" "$DATA_DIR"
  cd "$APP_DIR" || exit 1
  if command -v start-stop-daemon >/dev/null 2>&1; then
    start-stop-daemon --start --background --chuid "$APP_USER" \
      --chdir "$APP_DIR" --startas /bin/sh -- -c \
      "LD_LIBRARY_PATH=$APP_DIR/lib exec $APP_DIR/andromeda_pos --bundle=$APP_DIR >>$LOG 2>&1"
  else
    su -s /bin/sh "$APP_USER" -c \
      "cd $APP_DIR && LD_LIBRARY_PATH=$APP_DIR/lib nohup $APP_DIR/andromeda_pos --bundle=$APP_DIR >>$LOG 2>&1 &"
  fi
}

stop() {
  pkill -f "$APP_DIR/andromeda_pos --bundle=$APP_DIR" 2>/dev/null || true
}

case "$1" in
  start) start ;;
  stop) stop ;;
  restart) stop; sleep 1; start ;;
  *) echo "Usage: $0 {start|stop|restart}"; exit 2 ;;
esac
exit 0
```

```bash
chmod 0755 /etc/init.d/andromeda-pos
# Debian/Ubuntu SysV:
update-rc.d andromeda-pos defaults 2>/dev/null || true
# BusyBox style: runlevel rcS/rc3.d ထဲမှာ symlink ထည့်ပါ
# ဥပမာ: ln -s /etc/init.d/andromeda-pos /etc/rc.d/S99andromeda-pos
# ပြီးရင်: /etc/init.d/andromeda-pos start
```

**Service manager လုံးဝမရှိရင်** `/etc/rc.local` သို့မဟုတ် boot script
တစ်ခုမှာ `/dev/dri/card0` ပေါ်တဲ့အထိ စောင့်ပြီး run ပါ:

```sh
[ -e /dev/dri/card0 ] || sleep 5
LD_LIBRARY_PATH=/opt/andromeda_pos/lib \
  /opt/andromeda_pos/andromeda_pos \
  --bundle=/opt/andromeda_pos >/var/log/andromeda_pos.log 2>&1 &
```

> Kernel + shell ပဲရှိတဲ့ device မှာ `adb`/`adbd` မရှိလည်း ဖြစ်နိုင်ပါတယ်။
> အဲဒီအခါ bundle ကို `scp`/SSH, USB drive, `wget`/`nc` သို့မဟုတ် serial
> console/network share ကနေ transfer လုပ်နိုင်ပါတယ်။ `adb` မရှိရုံနဲ့
> app မလုပ်တာမဟုတ်ပါဘူး။

#### F. Desktop မပါတဲ့ device မှာ လိုအပ်ချက် အကျဉ်းချုပ်

- [ ] Architecture ကိုက်ညီမှု (`aarch64` for this bundle; မဟုတ်ရင် rebuild)
- [ ] glibc/libstdc++ compatibility (သို့မဟုတ် bundled `libstdc++`)
- [ ] Runtime libs အားလုံးရှိမှု (`ldd` နဲ့ စစ်)
- [ ] Kernel DRM/KMS + panel/device tree + GPU EGL/GLES/GBM userspace
- [ ] `/dev/dri/card0` နဲ့ `/dev/input/event*` ရှိမှု
- [ ] Service user က `video,input,render` group/permission ရှိမှု
- [ ] Writable data directory (`POS_DATA_DIR`, ဥပမာ `/userdata/andromeda_pos`)
- [ ] Init/autostart (systemd/OpenRC/SysV/BusyBox/rc.local)
- [ ] Desktop environment, X11/Wayland, GBoard/IME, GTK/Qt, Flutter SDK —
  device ပေါ်မှာ မလိုအပ်ပါ

> ဒီ generic Linux အပိုင်းကို repo configuration နဲ့ runtime requirements
> အပေါ် အခြေခံပြီး ရေးထားတာဖြစ်ပြီး DWIN မဟုတ်တဲ့ device များပေါ်မှာ
> hardware အလိုက် စမ်းသပ်ထားခြင်း မရှိသေးပါ။ Device တစ်ခုချင်းစီရဲ့
> DRM/GPU/userspace library အခြေအနေကို section 11.3 အတိုင်း စစ်ပါ။

## Troubleshooting

- **`adb devices` မှာ device မပေါ် / `offline`**
  - `adb kill-server && adb start-server` ပြီး `adb connect 192.168.1.10:5555`
    ထပ်စမ်းပါ။ Host နဲ့ device တစ်ခုတည်းသော network ပေါ်ရှိရမယ်။
- **`Permission denied` (apt/systemd/files)**
  - `adb shell id` က root မဟုတ်လို့ပါ။ `adb root` သို့မဟုတ် root console
    ရှိမှ ဆက်လုပ်ပါ။
- **Boot မှာ kernel logo ပဲ ကျန်နေတယ် / app မပေါ်ဘူး**
  - `adb shell systemctl status andromeda-pos.service --no-pager -l`
    နဲ့ `journalctl -u andromeda-pos.service -b --no-pager -n 100` ကို ကြည့်ပါ။
  - Service ထဲမှာ `--bundle=/opt/andromeda_pos` ပါမပါ စစ်ပါ။
  - `systemctl is-active lightdm.service` နဲ့ `pgrep -a Xorg` ကို စစ်ပါ။
    Xorg/LightDM က DRM device ကို ကိုင်ထားရင် app မပေါ်နိုင်ပါ။
  - `/opt/andromeda_pos/data/flutter_assets` နဲ့
    `/opt/andromeda_pos/lib/libapp.so` ရှိမရှိ စစ်ပါ။
- **Myanmar font မပေါ် / tofu ဖြစ်နေတယ်**
  - Bundle ထဲက `data/flutter_assets/assets/fonts/NotoSansMyanmarUI-*.otf` နဲ့
    `FontManifest.json` ကို စစ်ပြီး bundle တစ်ခုလုံး ပြန် push ပါ။
  - Device မှာ Myanmar system font မရှိလည်း bundle font နဲ့ render ဖို့
    ပြင်ထားပါတယ်။
- **Data မသိမ်းနိုင်ဘူး / permission denied**
  - `adb shell 'chown -R linaro:linaro /userdata/andromeda_pos'`
  - Service မှာ `User=linaro` ဖြစ်မဖြစ် စစ်ပါ။
- **`GLIBCXX_3.4.26 not found` (Debian 10 Buster စတဲ့ အဟောင်း image)**
  - DMG10600C101-40WTCZOS-1.img (Debian 11 Bullseye) ရဲ့ system
    `libstdc++.so.6` မှာ `GLIBCXX_3.4.26` ရှိပြီးသားဖြစ်လို့ ဒီ error
    မတက်သင့်ပါဘူး။
  - Debian 10 လို အဟောင်း image ဆိုရင် system `libstdc++` နဲ့ Flutter
    engine မကိုက်လို့ `/opt/andromeda_pos/lib/libstdc++.so.6.0.28`
    လိုအပ်ပါတယ်။
  - Existing `/opt/andromeda_pos/lib/libstdc++*` ကို staging script က
    ပြန်ကူးထားပါတယ်။ မရှိရင် image ထဲက bundled `libstdc++` ကို
    ပြန်ထည့်ပါ။
- **ADB ကနေ APK install လုပ်တာ မဟုတ်ပါ**
  - ဒီ app က Android APK မဟုတ်ဘဲ RK3568 Debian အတွက် ARM64 GBM eLinux
    executable ဖြစ်ပါတယ်။ `adb install` မသုံးပါနဲ့။
