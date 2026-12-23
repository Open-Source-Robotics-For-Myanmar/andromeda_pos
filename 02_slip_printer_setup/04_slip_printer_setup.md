## slip printer setup လုပ်ခြင်း

## Device ဆီ cups printer server ပို့ခြင်း

Host ရဲ့ project root ကနေ:

```bash
adb connect 192.168.1.16
```

```bash
adb push 02_slip_printer_setup/cups_installer_arm64 /tmp/
```


## Cups server Offline Install လုပ်ခြင်း


Device ထဲဝင်ပါ:

```bash
adb shell
```

Device ပေါ်မှာ:

```bash
cd /tmp/cups_installer_arm64
chmod +x install_offline.sh
sudo ./install_offline.sh
```

## Xprinter Driver install လုပ်ခြင်း

Device ကိုပို့မယ် : 

```bash
adb push 02_slip_printer_setup/xprinter/printer-driver-xprinter_3.13.3_all.deb /tmp/
```

Device ထဲဝင်ပြီး install လုပ်မယ် :

```bash
cd /tmp
sudo apt install -y ./printer-driver-xprinter_3.13.3_all.deb
```

cups service active ပြရင် အဆင်သင့် ဖြစ်ပြီ။ 

```bash
sudo systemctl enable --now cups
systemctl is-active cups
```


အရေးကြီးဆုံးအချက်က **App ထဲမှာ ထည့်ရမယ့် URL က printer IP (`192.168.123.100`) မဟုတ်ဘဲ CUPS queue URL ဖြစ်ပါတယ်။**

`192.168.123.100` ကို CUPS queue ရဲ့ backend ထဲမှာ ထည့်ပြီး၊ App ထဲမှာတော့ CUPS server ရဲ့ queue URL ကို ထည့်ရပါမယ်။

## ၁။ DWIN device ပေါ်မှာ CUPS queue ဖန်တီးပါ

Printer model နဲ့ ကိုက်တဲ့ PPD ကို အရင်စစ်ပါ:

```bash
ls /usr/share/cups/model/xprinter/
```

ဥပမာ XP-80 ဆိုရင်:

```bash
sudo lpadmin -p XPrinter80 \
  -E \
  -v socket://192.168.123.100:9100 \
  -P /usr/share/cups/model/xprinter/XP-80.ppd

sudo cupsaccept XPrinter80
sudo cupsenable XPrinter80
```

XP-58 ဆိုရင် `XP-58.ppd` ကိုသုံးပြီး queue အမည်ကို ကိုယ်ကြိုက်တာ ပြောင်းနိုင်ပါတယ်။

စစ်ပါ:

```bash
lpstat -p XPrinter80 -v
```

`device for XPrinter80: socket://192.168.123.100:9100` လို ပေါ်ရပါမယ်။

Printer ဆီ TCP 9100 ရောက်မရောက်လည်း စစ်ပါ:

```bash
ping -c 3 192.168.123.100
nc -vz -w 3 192.168.123.100 9100
```

DWIN device နဲ့ printer က တူတဲ့ subnet/reachable network ထဲ ရှိရပါမယ်။

## ၂။ App ထဲမှာ ထည့်ရမယ့် URL

App က DWIN device ပေါ်မှာပဲ run တယ်ဆိုရင်:

```text
ipp://127.0.0.1:631/printers/XPrinter80
```

သို့မဟုတ် DWIN device ရဲ့ IP ကို သုံးချင်ရင် (`192.168.123.50` ဥပမာ):

```text
ipp://192.168.123.50:631/printers/XPrinter80
```

အရေးကြီးတာက:

- `127.0.0.1` က **CUPS server (DWIN device)** ရဲ့ address ဖြစ်ပါတယ်။
- `192.168.123.100` က **printer** ရဲ့ IP ဖြစ်လို့ App URL ထဲ တိုက်ရိုက် မထည့်ပါနဲ့။
- URL ရဲ့အဆုံးမှာ `/printers/XPrinter80` ရှိရပါမယ်။
- `XPrinter80` နေရာမှာ အပေါ်က `lpadmin -p` မှာ သတ်မှတ်ထားတဲ့ queue အမည် အတိအကျ ဖြစ်ရပါမယ်။

App ထဲမှာ **Settings → Printer settings → CUPS printer URL** မှာ အပေါ်က URL ထည့်ပြီး:

1. XPrinter 80mm အတွက် Receipt paper width ကို `80 mm` ရွေးပါ
2. **Save printer** နှိပ်ပါ
3. **Print Test** နှိပ်ပြီး စမ်းပါ

XPrinter PPD မှာ 80mm roll ရဲ့ printable page width ကို `72mm`
(`XP-80.ppd` ရဲ့ `80(72mm)`) လို့ သတ်မှတ်ထားပါတယ်။ App က 80mm paper ရွေးထားရင်
ဒီ printable width ကိုလိုက်ပြီး voucher PDF ထုတ်ပေးပါတယ်။

## ၃။ CUPS service စစ်ခြင်း

```bash
systemctl is-active cups
ss -ltnp | grep 631
```

App က DWIN ပေါ်မှာပဲ run တယ်ဆိုရင် `ipp://127.0.0.1:631/printers/XPrinter80` က အလွယ်ဆုံးပါ။  
App က တခြား device ပေါ်ကနေ DWIN ရဲ့ CUPS ကို ခေါ်မယ်ဆိုရင်တော့ DWIN ရဲ့ LAN/WiFi IP ကို သုံးပြီး CUPS က TCP 631 ကို network ကနေ လက်ခံနိုင်ရပါမယ်။