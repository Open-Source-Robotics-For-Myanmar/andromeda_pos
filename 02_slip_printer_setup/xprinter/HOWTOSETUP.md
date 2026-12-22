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
  Network မရှိရင် `02_slip_printer_setup/cups_installer_arm64/` ထဲက
  offline installer ကို သုံးနိုင်ပါတယ်။
- `/etc/apt/sources.list` က `mirrors.ustc.edu.cn` ရဲ့ Debian bullseye mirror ကို
  ညွှန်ထားပါတယ်။ Device က ဒီ mirror ကို မရောက်နိုင်ရင်
  `cups_installer_arm64/` ထဲက offline installer ကို သုံးပါ။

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

### Offline Install လုပ်ခြင်း (Network မရှိရင်)

CUPS နဲ့ dependency `.deb` ၂၈ ဖိုင်ကို
`02_slip_printer_setup/cups_installer_arm64/` ထဲမှာ အသင့် စုထားပါတယ်။
အသေးစိတ်ကို `cups_installer_arm64/README.md` မှာ ကြည့်နိုင်ပါတယ်။

Host ကနေ folder ကို device ဆီ ပို့ပါ:

```bash
adb push 02_slip_printer_setup/cups_installer_arm64 /tmp/
```

သို့မဟုတ်:

```bash
scp -r 02_slip_printer_setup/cups_installer_arm64 linaro@<device-ip>:/tmp/
```

Device ပေါ်မှာ offline installer ကို run ပါ:

```bash
cd /tmp/cups_installer_arm64
chmod +x install_offline.sh
sudo ./install_offline.sh
```

Script က local APT repository ကို `/tmp` ထဲမှာ ခေတ္တဖန်တီးပြီး
`cups`, `cups-client`, `cups-filters`, `libcupsimage2` နဲ့ လိုအပ်တဲ့
dependency တွေကို install လုပ်ပါတယ်။ `/etc/apt/sources.list` ကို
မပြောင်းဘဲ Internet မလိုပါဘူး။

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

USB သုံးမယ်ဆို printer ကို power on လုပ်ပြီး USB cable နဲ့ device ကို ချိတ်ပါ။
Ethernet LAN သုံးမယ်ဆို အပိုင်း 5.4 ကို ဆက်ကြည့်ပါ။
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

### 5.4 Ethernet LAN နဲ့ Network IP သတ်မှတ်ခြင်း

ဒီနည်းလမ်းက Ethernet port ပါတဲ့ Xprinter အတွက် ဖြစ်ပါတယ်။ Printer ကို
Ethernet cable နဲ့ router သို့မဟုတ် switch ဆီ ချိတ်ပြီး power on လုပ်ပါ။
DWIN / CUPS server ကိုလည်း အဲဒီ LAN ကနေ printer ဆီ ရောက်နိုင်အောင် ချိတ်ပါ။
အောက်က IP တွေက ဥပမာဖြစ်လို့ ကိုယ့် network နဲ့ ကိုက်အောင် ပြောင်းသုံးပါ။

| Device | ဥပမာ IP | တာဝန် |
|---|---|---|
| Router / Gateway | `192.168.1.1` | LAN gateway |
| DWIN / Linux CUPS server | `192.168.1.20` | Flutter က ပို့တဲ့ PDF ကို လက်ခံပြီး printer ဆီ ပို့မယ့်စက် |
| Xprinter LAN printer | `192.168.1.50` | စက္ကူထုတ်မယ့် printer |
| Subnet mask | `255.255.255.0` သို့မဟုတ် `/24` | ဒီဥပမာမှာ device တွေရဲ့ network prefix |

```text
Flutter POS → CUPS server TCP 631 → Xprinter TCP 9100
              192.168.1.20           192.168.1.50
```

**Printer IP နဲ့ CUPS server IP ကို နေရာမှန်မှာ ထည့်ပေးရပါတယ်။**
Printer အတွက် `socket://192.168.1.50:9100` ကို CUPS queue မှာ သတ်မှတ်ပြီး
Flutter app ထဲမှာ CUPS queue URL ကို ထည့်ရပါတယ်။
CUPS ရဲ့ AppSocket backend က TCP 9100 ကို အသုံးပြုနိုင်ပါတယ်။
အသေးစိတ်ကို [OpenPrinting network printer လမ်းညွှန်](https://openprinting.github.io/cups/doc/network.html) မှာ ကြည့်နိုင်ပါတယ်။

#### 5.4.1 Printer ရဲ့ လက်ရှိ IP ရှာခြင်း

1. Printer ရဲ့ model အလိုက် configuration / self-test စာရွက် ထုတ်ပြီး
   IP address၊ subnet mask နဲ့ gateway ကို ကြည့်ပါ။ စာရွက်ထုတ်တဲ့
   ခလုတ်အစဉ်က model အလိုက် ကွာလို့ ကိုယ့် model ရဲ့ manual အတိုင်း လုပ်ပါ။
2. DHCP သုံးတဲ့ printer ဆိုရင် router ရဲ့ DHCP client list မှာလည်း
   printer ရဲ့ MAC address နဲ့ IP ကို တိုက်စစ်နိုင်ပါတယ်။
3. IP ရပြီဆိုရင် အောက်က `PRINTER_IP` မှာ ထည့်ပါ။ မသိသေးရင်
   `192.168.1.50` ကို ကိုယ့် printer ရဲ့ factory default လို့ မယူဆပါနဲ့။

#### 5.4.2 Printer IP ကို တည်ငြိမ်အောင် သတ်မှတ်ခြင်း

Printer က DHCP ပံ့ပိုးရင် router မှာ printer MAC address အတွက်
DHCP reservation သတ်မှတ်နိုင်ပါတယ်။ ဥပမာ printer အတွက် `192.168.1.50`
ကို reserve လုပ်ထားရင် queue ထဲမှာ အဲဒီ IP ကို ဆက်သုံးနိုင်ပါတယ်။

Static IP သတ်မှတ်မယ်ဆိုရင် printer ရဲ့ network configuration utility၊
control panel သို့မဟုတ် web configuration page ကို model က ပံ့ပိုးတဲ့အတိုင်း
သုံးပြီး အောက်ပါ ဥပမာအတိုင်း ထည့်ပါ။ Web configuration မပါတဲ့ model
အတွက် vendor ရဲ့ model-specific utility ကို သုံးရပါတယ်။

| Setting | ဥပမာတန်ဖိုး |
|---|---|
| IP address | `192.168.1.50` |
| Subnet mask | `255.255.255.0` |
| Gateway | `192.168.1.1` |
| DHCP | Static IP သုံးမယ်ဆို ပိတ်ပါ |

Static IP က တခြား device အသုံးမပြုတဲ့ IP ဖြစ်ရပြီး router ရဲ့ DHCP pool
နဲ့ မတိုက်အောင် သတ်မှတ်ပါ။ Save / Apply လုပ်ပြီး printer ကို model ရဲ့
ညွှန်ကြားချက်အတိုင်း ပြန်စတင်ပါ။ ပြီးရင် configuration စာရွက် ပြန်ထုတ်ပြီး
IP အသစ်ကို စစ်ပါ။ `xp-tools.zip` ထဲက `XPrinter.exe` က Windows program
ဖြစ်လို့ DWIN Debian ပေါ်မှာ တိုက်ရိုက် run လုပ်ဖို့ မသုံးပါနဲ့။

Printer ရဲ့ မူလ IP က လက်ရှိ LAN နဲ့ subnet မတူဘဲ configuration page ကို
မဝင်နိုင်ရင် configuration လုပ်မယ့် computer ကို printer နဲ့ တူတဲ့ subnet
မှာ ခဏချိတ်ပါ။ ဥပမာ configuration စာရွက်မှာ `192.168.123.100/24`
လို့ ပြထားပြီး Linux computer နဲ့ ချိန်မယ်ဆိုရင် အောက်ပါအတိုင်း လုပ်နိုင်ပါတယ်။
ဒီ IP တွေလည်း ဥပမာဖြစ်ပြီး printer ရဲ့ တကယ့် IP နဲ့ ကိုက်အောင် ပြောင်းပါ။

```bash
ip -br link

# enp3s0 ကို printer နဲ့ ချိတ်ထားတဲ့ တကယ့် Ethernet interface အမည်နဲ့ အစားထိုးပါ။
LAN_IF=enp3s0
sudo ip address add 192.168.123.10/24 dev "$LAN_IF"
```

Printer က web configuration ပံ့ပိုးရင် `http://192.168.123.100` ကို ဖွင့်ပြီး
LAN အသစ်ရဲ့ IP၊ mask၊ gateway ကို ပြောင်းပါ။ ပြီးသွားရင် ခဏထည့်ထားတဲ့
computer IP ကို ဖယ်ပါ။ မူလ IP နဲ့ default route တွေကို ဖျက်စရာ မလိုပါဘူး။

```bash
sudo ip address del 192.168.123.10/24 dev "$LAN_IF"
```

#### 5.4.3 Linux / DWIN ရဲ့ LAN IP စစ်ခြင်း

```bash
ip -br address
ip route
```

ဥပမာ printer က `192.168.1.50/24` ဆိုရင် Linux စက်ကလည်း
`192.168.1.20/24` လို တူညီတဲ့ subnet မှာ ရှိနိုင်ပါတယ်။ Subnet မတူရင်
နှစ်ဖက်ကြား routing ရှိရပါမယ်။ ချိတ်ဆက်မှု အဆင်ပြေပြီးသားဆို Linux ရဲ့
IP ကို ထပ်ပြောင်းစရာ မလိုပါဘူး။ CUPS ကို တခြားစက်ကလည်း သုံးမယ်ဆို
CUPS server ရဲ့ IP ကို DHCP reservation သို့မဟုတ် static IP နဲ့ ထိန်းထားပါ။

NetworkManager သုံးတဲ့ Linux စက်မှာ Ethernet connection ကို static IP
ပြောင်းချင်ရင် connection အမည်ကို အရင်ရှာပါ။ ဒီ command တွေက
Linux စက်ရဲ့ IP ကို ပြောင်းတာဖြစ်ပြီး printer ရဲ့ IP ကို ပြောင်းတာ မဟုတ်ပါဘူး။
Ethernet ကနေ SSH ဝင်ထားရင် connection ပြတ်နိုင်လို့ local console
သို့မဟုတ် USB ADB ကနေ ဆောင်ရွက်ပါ။

```bash
nmcli -t -f NAME,DEVICE connection show --active

# Wired connection 1 ကို အပေါ်ကပြတဲ့ တကယ့် Ethernet connection အမည်နဲ့ အစားထိုးပါ။
LAN_CONNECTION='Wired connection 1'
sudo nmcli connection modify "$LAN_CONNECTION" \
  ipv4.method manual \
  ipv4.addresses 192.168.1.20/24 \
  ipv4.gateway 192.168.1.1 \
  ipv4.dns 192.168.1.1
sudo nmcli connection up "$LAN_CONNECTION"
```

`nmcli` မရှိရင် စက်မှာ အသုံးပြုထားတဲ့ network manager နဲ့ IP ပြင်ပါ။
ဥပမာ IP၊ gateway နဲ့ connection အမည်တွေကို အတည်မပြုဘဲ မကူးသုံးပါနဲ့။

#### 5.4.4 Printer ဆီ ရောက်မရောက် စမ်းခြင်း

ဒီ command တွေကို **CUPS server ပေါ်မှာ** run ပါ။

```bash
PRINTER_IP=192.168.1.50
ping -c 4 "$PRINTER_IP"

# nc မရှိတဲ့ Debian စက်မှာ လိုအပ်ရင် ထည့်ပါ။
sudo apt install -y netcat-openbsd
nc -vz -w 3 "$PRINTER_IP" 9100
```

TCP 9100 connection အောင်မြင်ရင် CUPS က printer ဆီ ပို့မယ့် port ကို
ရောက်နိုင်ပါတယ်။ `ping` မပြန်ပေမယ့် TCP connection အောင်မြင်နိုင်တာကြောင့်
နှစ်မျိုးလုံး စစ်ပါ။ TCP port က model မှာ တခြားနံပါတ် သတ်မှတ်ထားရင်
အဲဒီနံပါတ်ကို နောက်အဆင့် queue URI မှာပါ တူညီအောင် ပြောင်းပါ။

#### 5.4.5 LAN အတွက် CUPS Queue ဖန်တီးခြင်း

အပိုင်း 4 က CUPS နဲ့ ARM64 Xprinter driver ကို install လုပ်ပြီးသား
ဖြစ်ရပါမယ်။ ဒီဥပမာက XP-80 အတွက် LAN queue အသစ် ဖန်တီးတာပါ။
XP-58 အတွက် PPD နေရာကို `/usr/share/cups/model/xprinter/XP-58.ppd`
နဲ့ ပြောင်းပြီး သီးခြား queue အမည် ရွေးပါ။

```bash
PRINTER_IP=192.168.1.50
QUEUE=XPrinter80_LAN
PPD=/usr/share/cups/model/xprinter/XP-80.ppd
URI="socket://${PRINTER_IP}:9100"

sudo lpadmin -p "$QUEUE" -E -v "$URI" -P "$PPD"
sudo cupsaccept "$QUEUE"
sudo cupsenable "$QUEUE"

lpstat -v "$QUEUE"
lpstat -p "$QUEUE"
lpoptions -p "$QUEUE" -l
```

`device for XPrinter80_LAN: socket://192.168.1.50:9100` လို ပြရပါမယ်။
CUPS queue ရဲ့ paper size ကို printer ရဲ့ 58mm / 80mm စက္ကူနဲ့ ကိုက်အောင်
ရွေးပါ။ ရနိုင်တဲ့ option အမည်တွေကို `lpoptions -p "$QUEUE" -l` မှာ ကြည့်ပါ။

Printer IP ပြောင်းသွားရင် queue ကို မဖျက်ဘဲ backend URI ကို ပြင်နိုင်ပါတယ်။

```bash
NEW_PRINTER_IP=192.168.1.51
sudo lpadmin -p "$QUEUE" -v "socket://${NEW_PRINTER_IP}:9100"
lpstat -v "$QUEUE"
```

ဒီ command ကို IP တကယ်ပြောင်းတဲ့အခါပဲ သုံးပါ။ Flutter app ထဲက URL မှာ
CUPS server IP နဲ့ queue အမည်ကို သုံးတာဖြစ်လို့ printer IP တစ်ခုတည်း
ပြောင်းသွားရင် app URL ကို ပြောင်းစရာ မလိုပါဘူး။

#### 5.4.6 Flutter App မှာ CUPS URL ထည့်ခြင်း

**Settings → Printer settings** မှာ အောက်ကနေ ကိုယ့်ပုံစံနဲ့ ကိုက်တဲ့ URL
ကို ထည့်ပါ။ Queue အမည်က CUPS မှာ ဖန်တီးထားတဲ့ အမည်နဲ့ တူရပါမယ်။

| CUPS တည်နေရာ | App ထဲမှာ ထည့်မယ့် CUPS printer URL |
|---|---|
| Flutter app နဲ့ CUPS က DWIN တစ်လုံးတည်းမှာ | `ipp://127.0.0.1:631/printers/XPrinter80_LAN` |
| CUPS က သီးခြား Linux server `192.168.1.20` ပေါ်မှာ | `ipp://192.168.1.20:631/printers/XPrinter80_LAN` |

ဒီနေရာမှာ `socket://192.168.1.50:9100` ကို ထည့်လို့ မရပါဘူး။
အဲဒီ URI က CUPS → printer ဆက်သွယ်မှုအတွက် ဖြစ်ပါတယ်။
App → CUPS ဆက်သွယ်မှုအတွက် queue ပါတဲ့ IPP URL ကို သုံးပါ။

Paper width ကို **58 mm** သို့မဟုတ် **80 mm** ရွေးပြီး **Save printer**
နှိပ်ပါ။ **Print Test** နဲ့ မြန်မာစာ၊ အင်္ဂလိပ်စာ၊ ဂဏန်းနဲ့ စက္ကူအကျယ်ကို
စမ်းပါ။ POS မှာ Checkout ပြီးနောက် **Print voucher** နှိပ်နိုင်ပြီး
**Sales & Vouchers** မှာ ပြေစာအဟောင်းကို ဖွင့်ပြီး ပြန်ထုတ်နိုင်ပါတယ်။

App က Myanmar / Latin font တွေနဲ့ စာသားကို ပုံဖော်ပြီး ပုံပါ PDF အဖြစ်
CUPS ဆီ ပို့ပါတယ်။ လက်ရှိ app က ထုတ်တဲ့ ပြေစာအတွက် CUPS server နဲ့
printer ထဲမှာ မြန်မာ font ထပ်တင်စရာ မလိုပါဘူး။ App ထဲက bundled font
ဖိုင်တွေကိုတော့ ဆက်ထားရပါမယ်။

#### 5.4.7 CUPS Server က သီးခြားစက်မှာ ရှိတဲ့အခါ

Flutter app က CUPS နဲ့ စက်တစ်လုံးတည်းမှာ run နေရင် ဒီ sharing အဆင့်
မလိုပါဘူး။ သီးခြား Linux server သုံးမယ်ဆို အဲဒီ **CUPS server ပေါ်မှာ**
queue ကို LAN client တွေအတွက် share လုပ်ပါ။

```bash
QUEUE=XPrinter80_LAN
sudo cupsctl --share-printers
sudo lpadmin -p "$QUEUE" -o printer-is-shared=true
```

ဒီ CUPS sharing setting က ပုံမှန်အားဖြင့် server နဲ့ subnet တူတဲ့ client
တွေကို ခွင့်ပြုပေးပါတယ်။ အသေးစိတ်ကို
[OpenPrinting printer sharing လမ်းညွှန်](https://openprinting.github.io/cups/doc/sharing.html) မှာ ကြည့်နိုင်ပါတယ်။

Server ပေါ်မှာ UFW သုံးပြီး TCP 631 ကို ပိတ်ထားရင် ကိုယ့် POS subnet
အတွက် ခွင့်ပြုနိုင်ပါတယ်။ ဥပမာ subnet ကို ကိုယ့် LAN နဲ့ ကိုက်အောင် ပြောင်းပါ။

```bash
sudo ufw allow from 192.168.1.0/24 to any port 631 proto tcp
```

Subnet အလိုက် UFW rule ရေးနည်းကို
[Ubuntu firewall လမ်းညွှန်](https://ubuntu.com/os/docs/latest/how-to/security/firewalls/) မှာ ကြည့်နိုင်ပါတယ်။

Flutter run နေတဲ့စက်ကနေ CUPS server ဆီ စမ်းပါ။

```bash
CUPS_IP=192.168.1.20
nc -vz -w 3 "$CUPS_IP" 631
lpstat -h "${CUPS_IP}:631" -p XPrinter80_LAN
```

`lpstat` မရှိတဲ့ Linux client မှာ စမ်းချင်ရင် `cups-client` package ကို
ထည့်နိုင်ပါတယ်။ Flutter app က IPP နဲ့ တိုက်ရိုက်ပို့တာဖြစ်လို့ app run တဲ့
စက်မှာ `lp` command ရှိမှသာ print လုပ်လို့ရမယ်ဆိုတာမျိုး မဟုတ်ပါဘူး။
လက်ရှိ app ရဲ့ setting form မှာ CUPS username/password ထည့်တဲ့နေရာ
မပါလို့ username/password လိုအပ်တဲ့ queue policy နဲ့တော့ ချိတ်မရသေးပါဘူး။

#### 5.4.8 LAN နဲ့ Print မထွက်တဲ့အခါ

| ဖြစ်နေတဲ့အခြေအနေ | စစ်ဆေးရမယ့်အချက် |
|---|---|
| Printer TCP 9100 မရောက် | Printer IP၊ mask၊ cable link၊ raw printing port နဲ့ LAN routing ကို CUPS server ကနေ စစ်ပါ |
| CUPS TCP 631 မရောက် | CUPS service၊ sharing setting၊ server IP နဲ့ firewall ကို Flutter စက်ကနေ စစ်ပါ |
| HTTP 404 / Queue မတွေ့ | App URL ထဲက `/printers/XPrinter80_LAN` နဲ့ တကယ့် queue အမည်ကို တိုက်စစ်ပါ |
| HTTP 401 / 403 | CUPS client access နဲ့ queue policy ကို စစ်ပါ |
| Job လက်ခံပြီး စာရွက်မထွက် | `lpstat -p XPrinter80_LAN -o`၊ printer power၊ စက္ကူနဲ့ `/var/log/cups/error_log` ကို စစ်ပါ |
| မြန်မာစာ / width မမှန် | App ထဲက Print Test နဲ့စမ်းပြီး bundled fonts၊ 58mm/80mm setting၊ PPD နဲ့ CUPS paper size ကို စစ်ပါ |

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
- Network မရှိရင် `02_slip_printer_setup/cups_installer_arm64/` ထဲက
  `install_offline.sh` ကို သုံးပါ။ ဒီ folder ထဲမှာ လိုအပ်တဲ့ arm64/all
  `.deb` အားလုံး ပါပြီးသားပါ။
- `sudo dpkg -i` ကိုပဲ သုံးမိရင် dependency error တက်နိုင်လို့
  `sudo apt install ./*.deb` သို့မဟုတ် offline script ကို သုံးပါ။

## 10. Setup အမြန်စစ်ဆေးရန် Checklist

- [ ] `uname -m` က `aarch64`
- [ ] `systemctl is-active cups` က `active`
- [ ] `/usr/lib/cups/filter/rastertosnailep-xprinter` က
      `.../bin/rastertosnailep-aarch64` ကို ညွှန်နေတယ်
- [ ] `lpstat -v` မှာ `XPrinter80` queue နဲ့ USB/LAN URI ပေါ်နေတယ်
- [ ] `lpstat -p XPrinter80` က `idle`
- [ ] test print ထွက်တယ်
