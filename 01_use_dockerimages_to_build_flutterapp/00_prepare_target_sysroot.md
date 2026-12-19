# ARM64 Target Sysroot ပြင်ဆင်ခြင်း (DMG10600C101-40WTCZOS-1.img)

ဒီလမ်းညွှန်က `00_setup_dwin_lcd_device/DMG10600C101-40WTCZOS-1.img` ထဲက target
rootfs ကို ထုတ်ပြီး ARM64 Flutter eLinux build အတွက်
`00_setup_dwin_lcd_device/.sysroot/target/` မှာ ပြင်ဆင်နည်းဖြစ်ပါတယ်။
`update.img` ကို မသုံးပါဘူး။

အောက်က command များကို `flutter_app/` directory မှာ run ပါ။

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
```

## 1. Firmware Image အကြောင်း

`DMG10600C101-40WTCZOS-1.img` က Rockchip `RKFW` firmware container ဖြစ်ပြီး
အတွင်းမှာ `RKAF` partition table ပါပါတယ်။

- Model / Chip: RK3568 (`aarch64`)
- OS: Debian GNU/Linux 11 (bullseye)
- SHA-256:
  `94e27d03919489c6f09acdb5b81a1818619af7d1563ba07154d0f4114dba8932`
- Image အထဲမှာ ပါတဲ့ partition များ:
  `package-file`, `parameter.txt`, `MiniLoaderAll.bin`, `uboot.img`,
  `misc.img`, `boot.img`, `recovery.img`, **`rootfs.img`**, `oem.img`,
  `userdata.img`

ARM64 build အတွက် **`rootfs.img` တစ်ခုတည်းကိုပဲ** ယူရပါတယ်။
`rootfs.img` က ext4 filesystem ဖြစ်ပြီး 3,593,469,952 bytes (3.6 GB)
အရွယ်အစားရှိပါတယ်။

Image ကို မပြင်ဘဲ စစ်ဆေးရန်:

```bash
file 00_setup_dwin_lcd_device/DMG10600C101-40WTCZOS-1.img
sha256sum 00_setup_dwin_lcd_device/DMG10600C101-40WTCZOS-1.img
```

## 2. ဘာတွေယူမလဲ

`rootfs.img` ကို `00_setup_dwin_lcd_device/.sysroot/target/` ထဲ extract လုပ်ပြီး
အောက်ပါအပိုင်းတွေကို target sysroot အဖြစ် သုံးပါတယ်:

- `usr/include` — C/C++ system headers, `EGL/`, `GLES2/`, `libdrm/` စသည်
- `usr/include/c++/10` နဲ့ `usr/include/aarch64-linux-gnu/c++/10` —
  GCC 10 C++ headers (`bits/c++config.h` အပါအဝင်)
- `usr/lib/gcc/aarch64-linux-gnu/10` — `crt*.o`, `libgcc`, `libstdc++`
  linker script နဲ့ static libs
- `usr/lib/aarch64-linux-gnu` — ARM64 runtime/dev libraries နဲ့ linker
  symlinks (`libstdc++.so.6`, `libEGL.so`, `libGLESv2.so`, `libgbm.so.1`,
  `libdrm.so.2` စသည်)
- `usr/lib/aarch64-linux-gnu/pkgconfig` နဲ့ `usr/share/pkgconfig` —
  pkg-config metadata

`boot.img`, `recovery.img`, `oem.img`, `userdata.img`, `MiniLoaderAll.bin`
စတဲ့ အခြား partition များကို build အတွက် မလိုတဲ့အတွက်
`.sysroot/target/` ထဲ မထည့်ပါဘူး။

ဒီ image ရဲ့ rootfs က Debian 11 Bullseye ဖြစ်ပြီး `g++-10`,
`libstdc++-10-dev`, `libgcc-10-dev`, `libc6-dev`, `libdrm-dev`,
`libegl1-mesa-dev`, `libgles2-mesa-dev` တွေ rootfs ထဲမှာ install
လုပ်ပြီးသား ပါပါတယ်။ ဒါကြောင့် သီးခြား `cross-sysroot` မလိုတော့ဘဲ
`.sysroot/target` တစ်ခုတည်းနဲ့ C++ headers၊ crt နဲ့ libraries အားလုံးကို
ရနိုင်ပါတယ်။

## 3. Image ထဲက `rootfs.img` ကို ထုတ်ခြင်း

အောက်က Python snippet က `RKFW` header နဲ့ `RKAF` partition table ကို
ဖတ်ပြီး `rootfs` partition ကို `/tmp/opencode/dmg-extract/rootfs.img`
ဆီ ထုတ်ပေးပါတယ်။ Source image ကို ဘယ်တော့မှ မပြင်ပါဘူး။

```bash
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

## 4. Rootfs ကို `.sysroot/target/` ထဲ Extract လုပ်ခြင်း

`debugfs` ကို သုံးပြီး ext4 rootfs ကို mount မလုပ်ဘဲ files အားလုံးကို
`.sysroot/target/` ထဲ ထုတ်ပါတယ်။

```bash
SYSROOT="$PWD/00_setup_dwin_lcd_device/.sysroot"
mkdir -p "$SYSROOT"
rm -rf "$SYSROOT/target"
mkdir -p "$SYSROOT/target"

debugfs -R "rdump / $SYSROOT/target" \
  /tmp/opencode/dmg-extract/rootfs.img \
  > /tmp/opencode/dmg-extract/rdump.log 2>&1

du -sh "$SYSROOT/target"
```

> `debugfs` ကို non-root user အနေနဲ့ run တဲ့အခါ log ထဲမှာ
> `Operation not permitted while changing ownership` warning များ
> ပါနိုင်ပါတယ်။ File content နဲ့ symlink များကို ဆက်ထုတ်ပေးပြီး
> build အတွက် အဆင်ပြေပါတယ်။

Extraction ပြီးရင် `rootfs.img` ကို ဖျက်နိုင်ပါတယ်။ လိုအပ်တာက
`.sysroot/target/` ထဲက files များပဲ ဖြစ်ပါတယ်။

## 5. ရလဒ်ကို စစ်ဆေးခြင်း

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

`00_setup_dwin_lcd_device/.sysroot/` က `flutter_app/.gitignore` ထဲမှာ
ignore လုပ်ထားပြီး `.gitkeep` တစ်ခုတည်းကိုပဲ track လုပ်ပါတယ်။
ထုတ်ထားတဲ့ files တွေကို git commit မလုပ်ပါဘူး။

## 6. Container ထဲ Mount လုပ်ပြီး သုံးခြင်း

Container ထဲကို target sysroot ကို read-only mount လုပ်ပါ:

```bash
TARGET_SYSROOT="$PWD/00_setup_dwin_lcd_device/.sysroot/target"

-v "$TARGET_SYSROOT:/opt/target-sysroot:ro"
```

ARM64 build အတွက် `--target-sysroot` ကို `/opt/target-sysroot` ပေးပြီး
GCC 10 headers/crt/libs ကို ထို sysroot ထဲကပဲ ညွှန်ပါ:

```text
--target-sysroot=/opt/target-sysroot
--target-compiler-triple=aarch64-linux-gnu
--target-compiler-flags="--gcc-toolchain=/opt/target-sysroot/usr -fuse-ld=lld -L/opt/target-sysroot/usr/lib/gcc/aarch64-linux-gnu/10 -L/opt/target-sysroot/usr/lib/aarch64-linux-gnu -Wno-unused-command-line-argument"
```

အပြည့်အစုံ build command ကို
[ARM64 build guide](02_build_flutter_arm64_project_using_dockerimage.md) မှာ
ကြည့်ပါ။
