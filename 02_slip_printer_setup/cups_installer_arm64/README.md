# CUPS Offline Installer (DWIN Debian 11 arm64)

ဒီ folder ထဲမှာ DWIN POS device (Debian 11 bullseye, **arm64/aarch64**) အတွက်
CUPS နဲ့ လိုအပ်တဲ့ dependency `.deb` ဖိုင်တွေ အားလုံး ထည့်ထားပါတယ်။
Internet မလိုဘဲ offline install လုပ်နိုင်ပါတယ်။

## ပါဝင်တာတွေ

- `cups_2.3.3op2-3+deb11u8_arm64.deb`
- `cups-client_2.3.3op2-3+deb11u8_arm64.deb`
- `cups-filters_1.28.7-1+deb11u2_arm64.deb`
- `libcupsimage2_2.3.3op2-3+deb11u8_arm64.deb`
- `libcups2_2.3.3op2-3+deb11u8_arm64.deb` (device ရဲ့ u6 ကနေ u8 ကို upgrade လုပ်ဖို့)
- အထက်ပါ package တွေအတွက် လိုအပ်တဲ့ dependency `.deb` အားလုံး
  (ghostscript, poppler-utils, fonts-urw-base35, cups-daemon စသည်)
- စုစုပေါင်း `.deb` **28 ဖိုင်**၊ အနီးစပ်ဆုံး **16 MB**
- `Packages`, `Packages.gz`, `Release` — offline local APT repository index
- `SHA256SUMS` — ဖိုင်တွေ မပျက်မယောင်စစ်ဖို့ checksum
- `install_offline.sh` — offline install script

Package တွေကို Debian 11.11 (bullseye) main repository ရဲ့
`arm64` နဲ့ `all` package တွေအဖြစ် ယူထားပါတယ်။ Device ရဲ့ လက်ရှိ
`/var/lib/dpkg/status` နဲ့ တိုက်စစ်ထားပြီး dependency အားလုံး ပါပါတယ်။

## Device ဆီ ပို့ခြင်း

Host ရဲ့ project root ကနေ:

```bash
adb push 02_slip_printer_setup/cups_installer_arm64 /tmp/
```

သို့မဟုတ် SSH သုံးရင်:

```bash
scp -r 02_slip_printer_setup/cups_installer_arm64 linaro@<device-ip>:/tmp/
```

## Offline Install လုပ်ခြင်း

Device ပေါ်မှာ:

```bash
cd /tmp/cups_installer_arm64
chmod +x install_offline.sh
sudo ./install_offline.sh
```

Script က:

- `.deb` တွေရဲ့ checksum ကို အရင်စစ်တယ်
- `/tmp` အောက်မှာ ခေတ္တ local APT repository ဖန်တီးတယ်
- Internet နဲ့ `/etc/apt/sources.list` ကို မထိတွေ့ဘဲ
  `cups`, `cups-client`, `cups-filters`, `libcupsimage2` နဲ့ dependency တွေကို
  install လုပ်တယ်
- CUPS service ကို enable/restart လုပ်တယ်

## Install ဖြစ်မဖြစ် စစ်ခြင်း

```bash
systemctl is-active cups
dpkg-query -W -f='${Package} ${Version} (${Architecture})\n' \
  cups cups-client cups-filters libcupsimage2 libcups2
```

`active` ပြပြီး package ၅ ခုလုံး ပေါ်ရင် အောင်မြင်ပါပြီ။

## ပြီးနောက် Xprinter Driver Install လုပ်ခြင်း

CUPS dependency တွေ install ပြီးရင် `../xprinter/` ထဲက driver `.deb` ကို
offline နဲ့ ဆက်တင်နိုင်ပါတယ်:

```bash
sudo apt install -y ./printer-driver-xprinter_3.13.3_all.deb
```

ပြီးရင် `../xprinter/HOWTOSETUP.md` ထဲက CUPS queue ဖန်တီးတဲ့အဆင့်တွေကို
ဆက်လုပ်ပါ။
