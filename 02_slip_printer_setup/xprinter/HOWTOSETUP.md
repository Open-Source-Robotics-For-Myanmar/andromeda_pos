# Xprinter Slip/Receipt Printer ကို DWIN POS Device ပေါ်မှာ Setup လုပ်ခြင်း

ဒီစာရွက်စာတမ်းက `02_slip_printer_setup/xprinter/` ထဲမှာ ပါတဲ့ ဖိုင်တွေကို
အခြေခံပြီး DWIN 10.1" LCD POS device (Debian 11, Rockchip arm64/aarch64) ပေါ်မှာ
Xprinter thermal receipt/slip printer ကို တပ်ဆင်အသုံးပြုနည်း ဖြစ်ပါတယ်။

## 1. Folder ထဲက ဘယ်ဖိုင်ကို သုံးရမလဲ

| ဖိုင် / folder | DWIN device မှာ သုံးနိုင်မလား | အသုံးပြုပုံ |
|---|---|---|
| `printer-driver-xprinter_3.13.3_all.deb` | ✅ သုံးပါ | **အဓိက install လုပ်ရမယ့် CUPS driver**။ arm64/aarch64 filter ဖိုင်တွေ ပါပြီး XP-58, XP-76, XP-80 အပါအဝင် Xprinter model များစွာအတွက် PPD တွေ ပါတယ်။ |
| `XP-58`, `XP-76`, `XP-80` | ❌ မသုံးပါနဲ့ | CUPS driver အတွက် self-extracting installer ဟောင်းတွေပါ။ အတွင်းမှာ x86/x86-64 binary တွေပဲ ပါပြီး aarch64 မရပါ။ |
| `xp_linux.zip` | ❌ မသုံးပါနဲ့ | အပေါ်က `XP-58`, `XP-76`, `XP-80` ဖိုင်တွေရဲ့ မိတ္တူပါ။ |
| `Linux_SDK_2.0.4/` | ⚠️ တိုက်ရိုက် မသုံးနိုင်ပါ | ESC, TSPL, CPCL, ZPL အတွက် manual, header နဲ့ sample source တွေ ပါတယ်။ ဒါပေမယ့် `libPrinterSDK.so` နဲ့ demo binary တွေက x86-64 ဖြစ်လို့ DWIN arm64 ပေါ်မှာ တိုက်ရိုက် run မရပါ။ Reference အတွက်ပဲ သုံးပါ။ |
| `xp-tools.zip` | Windows မှာပဲ | Windows utility `XPrinter.exe`, logo/text sample တွေ ပါတယ်။ Debian device အတွက် မလိုပါ။ |
| `xp_windows_driver.zip` | Windows မှာပဲ | Windows အတွက် `XPrinter Driver Setup V7.77.exe` ပါတယ်။ |
| `80mm_Printer_Manual/` | Reference | Single port, combo port, virtual COM, wireless နဲ့ OPOS manual တွေ ပါတယ်။ |
| `product_.pdf` | Reference | XP-T80Q 80mm USB thermal printer (auto cutter, 203DPI, 160mm/s, 576/512 dots/line) ရဲ့ product page capture ပါ။ |
| `sample_print.pdf` | Reference / test | OSPOS 3.3.9 receipt sample ပါ။ Print test အတွက် သုံးနိုင်ပါတယ်။ |

> **အရေးကြီး:** DWIN device ရဲ့ architecture က `aarch64` ဖြစ်ပါတယ်။
> `XP-58`, `XP-76`, `XP-80` ဖိုင်တွေထဲက filter နဲ့ `Linux_SDK_2.0.4` ထဲက
> binary တွေက x86/x86-64 ဖြစ်လို့ `Exec format error` ဖြစ်မှာပါ။
> ဒါကြောင့် `printer-driver-xprinter_3.13.3_all.deb` ကိုပဲ သုံးပါ။

## 2. လိုအပ်တာတွေ

- Xprinter printer (XP-58 / XP-76 / XP-80 သို့မဟုတ် အလားတူ model)၊ power နဲ့ စက္ကူ
- USB data cable (သို့မဟုတ် LAN ပါတဲ့ model ဆိုရင် Ethernet cable)
- DWIN Debian 11 arm64 device နဲ့ `linaro` user ရဲ့ `sudo` permission
- Device ပေါ်မှာ package install လုပ်ဖို့ network (Debian mirror ကို ရောက်ရမယ်)
- Host ကနေ device ဆီ ဖိုင်ပို့ဖို့ `adb` သို့မဟုတ် `ssh/scp`

လက်ရှိ device image ရဲ့ sysroot ကို စစ်ထားချက်အရ:

- `sudo`, `openssh-server`, `usbutils`, `libusb-1.0-0`, `libcups2` တို့ ရှိပြီးသားပါ။
- `cups`, `cups-client`, `libcupsimage2`, `cups-filters` တို့ **မပါသေးပါ**။
  ဒါကြောင့် အောက်မှာ CUPS ကို install လုပ်ရပါမယ်။
- `/etc/apt/sources.list` က `mirrors.ustc.edu.cn` ရဲ့ Debian bullseye mirror ကို
  ညွှန်ထားပါတယ်။ Device က ဒီ mirror ကို မရောက်နိုင်ရင် mirror ပြောင်းရင်
  သို့မဟုတ် လိုအပ်တဲ့ arm64 `.deb` တွေကို offline ပို့ပြီး install လုပ်ရပါမယ်။

## 3. Driver `.deb` ကို Device ဆီ ပို့ခြင်း

Host ရဲ့ project root (`/home/mr_robot/Desktop/Git2/andromeda_pos`) ကနေ:

```bash
adb push 02_slip_printer_setup/xprinter/printer-driver-xprinter_3.13.3_all.deb /tmp/
```

သို့မဟုတ် SSH သုံးနိုင်ရင်:

```bash
scp 02_slip_printer_setup/xprinter/printer-driver-xprinter_3.13.3_all.deb \
  linaro@<device-ip>:/tmp/
```

ပြီးရင် device ထဲ ဝင်ပါ:

```bash
adb shell
# သို့မဟုတ်
ssh linaro@<device-ip>
```

## 4. Device စစ်ဆေးပြီး CUPS + Driver Install လုပ်ခြင်း

### 4.1 Architecture နဲ့ User စစ်ခြင်း

```bash
uname -m          # aarch64 ဖြစ်ရမယ်
uname -r
id                # linaro က sudo group ထဲမှာ ရှိရမယ်
```

### 4.2 CUPS နဲ့ လိုအပ်တဲ့ Package တွေ Install လုပ်ခြင်း

```bash
sudo apt update
sudo apt install -y cups cups-client cups-filters libcupsimage2
```

`printer-driver-xprinter` က `cups (>= 1.2)` နဲ့ `libcupsimage2 (>= 2.0.0)` ကို
လိုအပ်ပါတယ်။ PDF/image ကနေ printer raster ပြောင်းဖို့ `cups-filters` ကိုလည်း
install ထားပါ။

### 4.3 Xprinter Driver Install လုပ်ခြင်း

```bash
cd /tmp
sudo apt install -y ./printer-driver-xprinter_3.13.3_all.deb
```

`apt` နဲ့ install လုပ်ရင် dependency တွေကို အလိုအလျောက် ဖြည့်ပေးပါတယ်။
`dpkg -i` ကိုပဲ သုံးမိရင် dependency error ဖြစ်နိုင်လို့ နောက်ဆုံးမှာ
`sudo apt -f install` ကို run ပါ။

### 4.4 Install ဖြစ်မဖြစ် စစ်ခြင်း

```bash
dpkg -l printer-driver-xprinter
ls -l /usr/lib/cups/filter/rastertosnailep-xprinter \
      /usr/lib/cups/filter/rastertosnailep2-xprinter \
      /usr/lib/cups/filter/rastertosnailtspl-xprinter
readlink -f /usr/lib/cups/filter/rastertosnailep-xprinter
ls -l /usr/share/cups/model/xprinter/XP-58.ppd \
      /usr/share/cups/model/xprinter/XP-76.ppd \
      /usr/share/cups/model/xprinter/XP-80.ppd
```

aarch64 device ပေါ်မှာ symlink တွေက အောက်ပါအတိုင်း ဖြစ်ရပါမယ်:

```text
/opt/xprinter/printer-driver-xprinter/bin/rastertosnailep-aarch64
/opt/xprinter/printer-driver-xprinter/bin/rastertosnailep2-aarch64
/opt/xprinter/printer-driver-xprinter/bin/rastertosnailtspl-aarch64
```

### 4.5 CUPS Service စတင်ခြင်း

```bash
sudo systemctl enable --now cups
systemctl is-active cups
```

`active` ပြရင် CUPS အဆင်သင့်ဖြစ်ပါပြီ။

## 5. Printer ချိတ်ပြီး CUPS Queue ဖန်တီးခြင်း

Printer ကို power on လုပ်ပြီး USB cable နဲ့ device ကို ချိတ်ပါ။
စက္ကူ ထည့်ထားပြီး cover ပိတ်ထားပါ။

### 5.1 USB Device နဲ့ Printer URI ရှာခြင်း

```bash
lsusb | grep -iE '2d37|2d84'
lpinfo -v | grep -Ei 'usb|xprinter|direct'
```

Xprinter ရဲ့ USB vendor ID က `2d37` ဖြစ်ပြီး vendor manual ထဲက ဥပမာက
`2d37:fe9e` ပါ။ Model အလိုက် product ID ကွာနိုင်လို့ `lsusb` output ကို
တကယ့် device နဲ့ စစ်ပါ။ Driver postinst က `0x2D37` နဲ့ `0x2D84` အတွက်
CUPS USB quirk ကိုလည်း ထည့်ပေးထားပါတယ်။

`lpinfo -v` မှာ ဥပမာ `direct usb://Xprinter/XP-80?serial=...` လို URI ပေါ်ပါမယ်။
URI ကို variable ထဲ ထည့်ပါ:

```bash
URI="$(lpinfo -v | awk '/direct usb:/{print $2; exit}')"
echo "$URI"
```

URI မထွက်ရင် USB cable/power/port ကို ပြန်စစ်ပါ။
LAN ပါတဲ့ printer ဆိုရင် URI နေရာမှာ အောက်ပါအတိုင်း သုံးပါ:

```bash
URI="socket://<printer-ip>:9100"
```

### 5.2 Model အလိုက် PPD ရွေးခြင်း

| Printer model / paper | သုံးရမယ့် PPD | Filter |
|---|---|---|
| XP-58 (58mm) | `/usr/share/cups/model/xprinter/XP-58.ppd` | `rastertosnailep-xprinter` |
| XP-76 (76mm) | `/usr/share/cups/model/xprinter/XP-76.ppd` | `rastertosnailep2-xprinter` |
| XP-80 (80mm) | `/usr/share/cups/model/xprinter/XP-80.ppd` | `rastertosnailep-xprinter` |
| XP-T80Q | Package ထဲမှာ သီးသန့် XP-T80Q PPD မပါပါ | `XP-80.ppd` နဲ့ စမ်းပြီး output ကို စစ်ပါ |

### 5.3 Queue ဖန်တီးခြင်း (XP-80 ဥပမာ)

```bash
PPD=/usr/share/cups/model/xprinter/XP-80.ppd
QUEUE=XPrinter80

sudo lpadmin -p "$QUEUE" -E -v "$URI" -P "$PPD"
sudo lpadmin -d "$QUEUE"
sudo cupsaccept "$QUEUE"
sudo cupsenable "$QUEUE"
```

Queue အဟောင်း ရှိပြီး အစားထိုးချင်ရင် အရင် ဖျက်ပါ:

```bash
sudo lpadmin -x "$QUEUE"
```

Queue status စစ်ပါ:

```bash
lpstat -p "$QUEUE" -v
```

`printer XPrinter80 is idle` နဲ့ `device for XPrinter80: usb://...` လို ပြရမယ်။

## 6. Test Print နဲ့ စစ်ဆေးခြင်း

### 6.1 စာသား test print

```bash
printf 'Xprinter test\nAndromeda POS\n\n\n' | lp -d "$QUEUE"
lpstat -o
```

### 6.2 Sample PDF test print

Host ကနေ `sample_print.pdf` ကို device ဆီ ပို့ပြီး test လုပ်နိုင်ပါတယ်:

```bash
adb push 02_slip_printer_setup/xprinter/sample_print.pdf /tmp/
```

Device ပေါ်မှာ:

```bash
lp -d "$QUEUE" /tmp/sample_print.pdf
```

> `sample_print.pdf` က Receipt sample ဖြစ်ပေမယ့် PDF page size က letter size
> ဖြစ်နေလို့ printer ရဲ့ 72mm/58mm width ပေါ်မှာ scale/ဖြတ်တမ်းပုံ ကွာနိုင်ပါတယ်။
> Raster pipeline အလုပ်လုပ်မလုပ် စစ်ဖို့ပဲ သုံးပါ။

### 6.3 CUPS error log ကြည့်ခြင်း

```bash
lpstat -p "$QUEUE" -o
sudo tail -n 50 /var/log/cups/error_log
```

## 7. CUPS Web UI ကို Host ကနေ ဝင်ချင်ရင်

CUPS web UI က device ပေါ်မှာ `http://127.0.0.1:631` နဲ့ ဖွင့်ထားပါတယ်။
Host browser ကနေ ဝင်ချင်ရင် SSH tunnel သုံးပါ:

```bash
ssh -L 631:127.0.0.1:631 linaro@<device-ip>
```

ပြီးရင် host browser မှာ `http://127.0.0.1:631` ကို ဖွင့်ပါ။
Web UI ကနေ manage လုပ်တဲ့အခါ `linaro` ကို `lpadmin` group ထဲ ထည့်ထားရင်
ပိုအဆင်ပြေပါတယ်:

```bash
sudo usermod -aG lpadmin linaro
```

ပြီးရင် SSH ပြန်ဝင်ပြီး browser မှာ ပြန်စမ်းပါ။

## 8. USB Permission နဲ့ Linux SDK အကြောင်း

### 8.1 Non-root user အတွက် USB permission

CUPS ကနေ ပုံမှန် print လုပ်တာမှာ သီးသန့် udev rule မလိုပါဘူး။
ဒါပေမယ့် `linaro` user က printer ကို တိုက်ရိုက် access လုပ်ပြီး
test code/SDK နဲ့ စမ်းချင်ရင် udev rule ထည့်ပါ။
Vendor manual ထဲက နည်းလမ်းက `TAG+="uaccess"` ဖြစ်ပါတယ်။

`/etc/udev/rules.d/50-xprinter.rules` ဖိုင်ကို ဖန်တီးပါ:

```bash
sudo tee /etc/udev/rules.d/50-xprinter.rules >/dev/null <<'EOF'
SUBSYSTEM=="usb", ATTRS{idVendor}=="2d37", TAG+="uaccess"
SUBSYSTEM=="usb", ATTRS{idVendor}=="2d84", TAG+="uaccess"
EOF

sudo udevadm control --reload-rules
sudo udevadm trigger
```

ပြီးရင် USB cable ကို ဖြုတ်ပြန်တပ်ပါ။
Manual ထဲမှာ product ID (`fe9e` စသည်) ပါ ထည့်ထားတဲ့ ဥပမာလည်း ရှိပါတယ်။
ကိုယ့် printer ရဲ့ `lsusb` output က product ID နဲ့ ကိုက်ညီရင် ထည့်နိုင်ပါတယ်။

Non-root SDK/USB test အတွက် လိုအပ်နိုင်တဲ့ package တွေ:

```bash
sudo apt install -y libusb-1.0-0 libudev1
```

Manual ထဲမှာ developer package (`libudev-dev`, `libusb-1.0-0-dev`) လည်း
ဖော်ပြထားပါတယ်။

### 8.2 Linux SDK 2.0.4 ကို DWIN ပေါ်မှာ တိုက်ရိုက် မသုံးနိုင်ပါ

`Linux_SDK_2.0.4/` ထဲမှာ:

- `ESC/` — receipt printer အတွက် text, barcode, QR, image, cut, cash drawer စတဲ့ ESC/POS command
- `TSPL/`, `CPCL/`, `ZPL/` — label printer command
- `sample/` — C++ demo source (`DemoESC.cpp`, `TestConnect.cpp` စသည်)
- `lib/libPrinterSDK.so` — prebuilt shared library

ဒါပေမယ့် folder ထဲက `.so` နဲ့ demo binary တွေက **x86-64** ပဲ ဖြစ်ပါတယ်။
DWIN device က **aarch64** ဖြစ်လို့ `libPrinterSDK.so` ကို load လုပ်လို့ မရပါ။
Folder ထဲမှာ SDK source code သို့မဟုတ် aarch64 `.so` မပါပါ။
ဒါကြောင့် လက်ရှိ device အတွက် **CUPS driver `.deb` လမ်းကြောင်းကိုပဲ သုံးပါ**။

SDK ရဲ့ manual အရ `OpenPort` က USB (`USB,/001/007`), Network
(`NET,192.168.1.10,9100`), Serial (`COM,path,rate`) တို့ကို ပံ့ပိုးပါတယ်။
နောက်ပိုင်း Xprinter ဆီက aarch64 SDK ရလာရင် ဒီ manual တွေကို
reference အနေနဲ့ သုံးနိုင်ပါတယ်။

### 8.3 Myanmar Unicode စာသား print လုပ်ခြင်း

CUPS ကနေ PDF/image (raster) အနေနဲ့ပို့ရင် printer က bitmap အတိုင်း
print လုပ်မှာဖြစ်လို့ Myanmar Unicode စာသားတွေ မှန်မှန်ထွက်ပါတယ်။
Raw ESC/POS text (`PrintTextS` စသည်) နဲ့ တိုက်ရိုက်ပို့ရင်တော့ printer
font/codepage ပေါ်မူတည်ပြီး Myanmar စာသား မထွက်နိုင်ပါ။
Andromeda POS ဘက်က receipt ကို PDF/image/render လုပ်ပြီး CUPS queue ဆီ
ပို့တာက ပိုစိတ်ချရပါတယ်။

## 9. ပြဿနာတွေ့ရင် စစ်ရမယ့်အချက်များ

### `Exec format error` သို့မဟုတ် print မထွက်

- `XP-58`, `XP-76`, `XP-80` installer ဟောင်းတွေကို run မိပြီး x86 binary
  install ဖြစ်သွားနိုင်ပါတယ်။
  `/usr/lib/cups/filter/rastertosnailep-xprinter` က aarch64 binary ကို
  ညွှန်နေမနေ `readlink -f` နဲ့ စစ်ပါ။
- `.deb` ကို ပြန် install လုပ်ပါ။
- Installer ဟောင်းတွေက ထားခဲ့တဲ့ ဖိုင်တွေ ရှိရင် (မလိုအပ်တော့ရင်) ဖျက်ပါ:

```bash
sudo rm -f /usr/lib/cups/filter/xp /usr/lib/cups/filter/xp76
sudo rm -rf /usr/share/cups/model/XP
sudo systemctl restart cups
```

### `lsusb` မှာ printer မပေါ်

- Printer power on ဖြစ်ရဲ့လား၊ USB data cable သုံးထားလား စစ်ပါ။
  Charge-only cable နဲ့ မရပါ။
- တခြား USB port နဲ့ စမ်းပါ။
- `dmesg | tail -n 30` နဲ့ USB detect error ရှိမရှိ စစ်ပါ။

### Queue ကို ရပ်နေတယ် / job မထွက်

```bash
lpstat -p "$QUEUE" -o
sudo lpstat -p "$QUEUE"
sudo tail -n 100 /var/log/cups/error_log
```

- စက္ကူကုန်၊ cover ဖွင့်ထား၊ paper jam မရှိအောင် စစ်ပါ။
- ရပ်နေတဲ့ job တွေကို ရှင်းပါ:

```bash
cancel -a "$QUEUE"
sudo cupsenable "$QUEUE"
sudo cupsaccept "$QUEUE"
```

### စာလုံးပျက်နေတယ် / width မမှန်

- Printer model နဲ့ PPD ကို ကိုက်အောင် ပြန်ရွေးပါ။
  - 58mm အတွက် `XP-58.ppd`
  - 76mm အတွက် `XP-76.ppd`
  - 80mm အတွက် `XP-80.ppd`
- XP-T80Q အတွက် package ထဲမှာ သီးသန့် PPD မရှိလို့ `XP-80.ppd` နဲ့
  စမ်းပါ။ မမှန်ရင် CUPS queue ကို ဖျက်ပြီး `XP-58.ppd`/`XP-76.ppd` စမ်းပါ။
- `sample_print.pdf` ရဲ့ page size က letter size ဖြစ်လို့ printer width နဲ့
  မကိုက်နိုင်ပါ။ ကိုယ်ပိုင် 80mm/58mm receipt size PDF/image နဲ့ စမ်းပါ။

### `apt install` မရ

- `sudo apt update` မှာ mirror error ပြရင် `/etc/apt/sources.list` ထဲက
  `mirrors.ustc.edu.cn` ကို device ကနေ ရောက်နိုင်မရောက် စစ်ပါ။
- Network မရှိရင် လိုအပ်တဲ့ arm64 package တွေကို offline ယူပြီး
  `sudo dpkg -i ...` နဲ့ install လုပ်ပါ၊ ပြီးရင် `sudo apt -f install` run ပါ။

## 10. Setup အမြန်စစ်ဆေးရန် Checklist

- [ ] `uname -m` က `aarch64`
- [ ] `systemctl is-active cups` က `active`
- [ ] `/usr/lib/cups/filter/rastertosnailep-xprinter` က
      `.../bin/rastertosnailep-aarch64` ကို ညွှန်နေတယ်
- [ ] `lpstat -v` မှာ `XPrinter80` queue နဲ့ USB/LAN URI ပေါ်နေတယ်
- [ ] `lpstat -p XPrinter80` က `idle`
- [ ] test print ထွက်တယ်
