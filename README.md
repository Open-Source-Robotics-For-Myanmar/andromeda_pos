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
## Categories, brands and photos

Create a category before adding a brand. Each brand belongs to one category.
Product forms require a category and a brand from that category. Existing brands
without a category can be assigned one through Edit brand. Moving a brand to a
new category updates its products in the same database write. Products can be
filtered by category and brand and are grouped by category then brand.

Camera JPEGs keep the negotiated capture dimensions with square pixels.
Thumbnails show the whole picture within their bounds. Gallery delete buttons
permanently remove photos after confirmation. A product using a deleted picture
shows a missing image until another photo is chosen.

## POS quantity number pad

On POS panels at least 900 logical pixels wide, the available width is split
into Products (50%), Current order (30%) and Quantity (20%). Each column has
its own internal padding. Smaller panels use Products, Quantity and Current
order tabs.

Adding a product selects its order row. Tap another order row to change the
selection. The first number key replaces the selected quantity. Enter digits
and press Set quantity to apply them. C clears the entry, backspace removes a
digit and Cancel keeps the previous quantity. Setting zero removes the item.
The + and − buttons still change quantities directly. Entries above available
stock are rejected. Apply or cancel a pending entry before checkout.

## CUPS receipt printing

An owner can configure Settings → Printer settings with the full CUPS printer
queue URL, for example `ipp://192.168.1.10:631/printers/XP80`. The supported
schemes are `ipp`, `ipps`, `http` and `https`. Use the queue name configured
on the CUPS server, including `/printers/QUEUE` or `/classes/CLASS`. A server
root URL alone does not identify a printer.

Choose 58mm or 80mm paper to match the queue and printer. Print Test submits
the values currently displayed. Save printer persists them for voucher printing
in `printer_settings.json` beside the database. The Linux server must permit
IPP Print-Job requests from this device and have a PDF-capable filter/driver
configured for the receipt printer. Login-protected queues are not supported
by this settings form. TLS uses normal system certificate validation.

After POS checkout, choose Print voucher in the receipt dialog. To reprint an
earlier sale, open Sales & Vouchers, select its voucher and choose Print voucher.
Reprinting uses saved sale items, prices, totals and payment details, with the
current store profile. It does not create another sale or change stock.

Receipts are rendered to PDF with bundled Myanmar and Latin fonts. Long
receipts are paginated. The printable content widths are 48mm on 58mm paper
and 72mm on 80mm paper. Successful submission displays the CUPS job ID when
provided. Check the CUPS queue and physical printer for completion. A connection
timeout can occur after a job was accepted, so check the queue before retrying.

See [CUPS IPP implementation](https://openprinting.github.io/cups/doc/spec-ipp.html)
for queue URL conventions and Print-Job operation details.

## Back navigation

The top bar includes a Back button that follows the pages visited during the
current signed-in session. Drawer selections, desktop menu selections, dashboard
shortcuts and the Settings shortcut share the same history. The tooltip names
the previous page. Selecting the same destination again does not add an extra
entry. Dashboard product shortcuts retain their initial stock filter when
returning through Back. The button is disabled when history is empty.
