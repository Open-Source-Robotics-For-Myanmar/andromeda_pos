# Andromeda POS Flutter app

This is the local-first Flutter POS app being refactored from
`Andromeda_POS_Web` and `Andromeda_POS_API`. It is separate from the Employee
Tasks sample app in `android_app_builder/flutter_app`.

## Current scope

- Responsive, touch-friendly Material UI for phone, tablet, and desktop widths.
- Local-first POS workflows backed entirely by the on-device JSON database:
  - Cashier search, category filter, cart, payment method, checkout, and receipt.
  - Products with cost/sale price, unit, brand, categories, suppliers, opening
    stock, stock adjustments, stock movement history and reusable Gallery photos.
    Price and quantity fields accept both Myanmar and Western digits.
  - Categories, brands, and suppliers CRUD with reference protection.
  - Sales & vouchers with daily/monthly/yearly filtering, totals, profit, and
    receipt review.
  - Expenses with monthly filtering and totals.
  - Store settings and owner/staff user management.
- First launch creates an owner account locally; subsequent sign-in works
  offline. Passwords are stored as salted PBKDF2 hashes, not plaintext.
- Checkout is written atomically: sale, sale items, product stock decrements,
  and stock-out movements are committed in one durable database write.
- In-app floating on-screen keyboard (Gboard-style) with movable panel,
  English QWERTY, Myanmar Unicode tap layout (consonants, medials, vowels,
  tones, asat, digits and punctuation), symbols page, shift, backspace, Enter,
  space, period, minimize/restore, and saved language, size and position.

## Floating Myanmar Unicode + English keyboard

`lib/widgets/floating_keyboard.dart` provides `FloatingKeyboardHost`, wired
through `MaterialApp.builder` in `lib/app.dart`. It has no platform IME, X11,
Wayland, or LightDM dependency, so it works with the flutter-elinux GBM
runtime used on the RK3568 Debian device:

- Appears automatically when an editable text field gets focus and hides when
  focus leaves the field.
- Toggle between **English** (QWERTY) and **မြန်မာ** in the toolbar. The
  Myanmar layout uses a compact four-row arrangement based on the
  [Unicode CLDR Myanmar keyboard](https://www.unicode.org/cldr/charts/43/keyboards/layouts/my.html).
  Tap Shift or hold a key for alternate characters. The keyboard accepts a
  leading ေ at the start of a syllable, including sequences like ေ + က + ျ
  which produce ကျေ. Use `?123` for symbols and both digit sets. Numeric
  fields open on that page automatically.
- Drag the toolbar to move the panel. Drag the upper-right diagonal arrows
  right and up to enlarge it, left and down to shrink it. Default sizes on
  a 1024×600 display are 416×224 for English and 416×264 for Myanmar.
  Resizing sets a common size for both languages. Focusing a covered field
  moves or temporarily shortens the panel without changing the saved size.
- The panel stores language, manual position and size in `keyboard_prefs.json`
  beside the database on Linux and Android, or in browser preferences on web.
  Minimize to reach other controls. Tap the keyboard pill to restore it.
- Insertion replaces the current selection and inserts at the cursor using
  `EditableTextState.userUpdateTextEditingValue`, so all existing POS fields
  (login, products, customers/suppliers, settings, dialogs, etc.) receive
  typed text without per-field wiring.
- `NotoSansMyanmarUI-Regular.otf` and `NotoSansMyanmarUI-Bold.otf` (Noto Sans
  Myanmar UI, SIL Open Font License) are bundled under `assets/fonts` and set
  as the theme fallback so Myanmar Unicode renders even though the Debian
  device image has no Myanmar system font installed.

The keyboard is covered by `test/floating_keyboard_test.dart` (English and
Myanmar typing, Unicode insertion, selection replacement, backspace, symbols,
Enter, drag/clamp, minimize/restore, focus retention, and 1024x600 layout).

## Product Gallery and USB webcam

- Open **Gallery → Camera → Take photo** to save a picture. Tap a thumbnail
  to view it at full size. In **Add product** or **Edit product**, choose
  **Gallery** to reuse a picture or **Camera** to take and attach one directly.
  Removing the attachment leaves the photo in Gallery. Photos are optional.
- Captures are JPEG files under `gallery/` next to `pos_data.json`. Back up
  the entire directory including the photos. The product stores a relative
  reference. Existing URL or path values are preserved on edit but do not
  render as Gallery photos.
- Camera capture targets Linux / flutter-elinux. Use a V4L2 USB webcam with
  access to `/dev/video*` for the app user. GStreamer supplies the live preview
  and JPEG encoder. On Debian the packages are `gstreamer1.0-tools`,
  `gstreamer1.0-plugins-base` and `gstreamer1.0-plugins-good`. Use the camera
  selector if multiple video nodes appear. After connecting a webcam, press
  **Retry** or refresh the device list.

## Device settings and database backups

The owner can turn **Settings → On-screen keyboard** off when using a
physical keyboard. This also affects sign-in and persists across restarts.
The saved keyboard language, size and position stay intact.

Linux and flutter-elinux include **Settings → Database backups**.

- **Back up now** writes the full POS JSON database to `/tmp/json_backup/`.
  A filename such as `pos_2026-12-19_18-00-00.000-a41f32dd.json` uses
  device-local time. Each file includes accounts and their password hashes.
  Only the app's OS user has read/write access to newly created backups.
- Enable **Daily backup** and select a local time. To reschedule, choose
  **Change time**. The scheduler runs while the app is open, including the
  sign-in screen. One overdue backup runs at the next launch. The schedule
  lives in `backup_schedule.json` beside the live database.
- **Restore database** lists JSON files directly under `/tmp/json_backup/`.
  Select a trusted file and confirm replacement. The app checks the database
  structure and owner account and saves a separate copy of the current
  database before replacing it. Sign in with credentials from the restored
  database. Device preferences and the schedule are unchanged.
- **Temporary storage can be cleared on reboot.** Copy important backups to
  persistent storage. The database includes Gallery references only. Keep a
  separate copy of the `gallery/` directory for migration or disaster recovery.

## Local JSON database

- On Linux/flutter-elinux: `$XDG_DATA_HOME/andromeda_pos/pos_data.json`, or
  `~/.local/share/andromeda_pos/pos_data.json` when `XDG_DATA_HOME` is unset.
- On Android: the app's private support directory.
- On Web: browser-local storage, scoped to the current browser profile/origin.
- Override the Linux/Android data directory with
  `--dart-define=POS_DATA_DIR=/path/to/writable/directory`.

The database has a schema version and MongoDB-style document IDs (`_id`) grouped
by collection. File writes use a temporary file followed by an atomic rename.
Collections are `users`, `products`, `categories`, `brands`, `suppliers`,
`stock_movements`, `sales`, `sale_items`, `expenses`, `settings`, and `photos`.
Dates are stored as UTC ISO-8601 strings. To migrate to MongoDB later, map each
collection name directly to a MongoDB collection, keep `_id` as the document
key, and replace `PosRepository` with a Mongo-backed implementation; the UI and
`PosService` business rules stay unchanged.

## Local checks

```bash
/home/mr_robot/.flutter/bin/flutter pub get
/home/mr_robot/.flutter/bin/flutter analyze
/home/mr_robot/.flutter/bin/flutter test
```

## Debug in the Android app toolbox

Run the toolbox container from this directory so this POS project is mounted at
`/workspace` (rather than using the toolbox's unrelated sample app):

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter pub get
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter create --platforms=web --project-name=andromeda_pos .
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter pub get
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter run -d web-server
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter build apk --debug
```

For a connected USB device, pass its authorized ADB ID to Flutter:

```bash
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter run -d <device-id>
```

The Android platform files are for toolbox-based development. The Linux
flutter-elinux build and RK3568 image packaging workflow are described below;
they have not been validated on DWIN hardware yet.

## Deploy to RK3568 Debian device via ADB

See [02_DEPLOY_ADB.md](02_DEPLOY_ADB.md) for the step-by-step ADB deployment guide:
connecting to the device over ADB, pushing the ARM64 GBM release bundle,
installing the systemd service, disabling LightDM/Xorg and switching the boot
target to `multi-user.target` so the Flutter POS app starts directly on boot.
It also covers other Linux devices with different desktop environments and
kernels, plus minimal kernel + shell devices without a desktop environment
(architecture/libc checks, runtime libraries, kernel DRM/GBM/GPU requirements,
data directory, permissions, and OpenRC/SysV/BusyBox autostart).

## flutter-elinux setup (Linux / ARM64)

For a complete step-by-step host setup guide (installing host packages,
cloning `flutter-elinux` and Flutter, downloading engine artifacts, creating
the eLinux project, preparing the ARM64 sysroot, cross-building, and common
errors), see
[01_HOWTOSETUP_flutter_for_embedded.md](01_HOWTOSETUP_flutter_for_embedded.md).

The RK3568 Debian target uses `flutter-elinux` with the **GBM** backend (direct
DRM/GBM rendering, no desktop environment, Wayland, or X11).

1. Fetch the flutter-elinux SDK and put its `bin` on `PATH`:

   ```bash
   git clone https://github.com/flutter-elinux/flutter-elinux.git \
     /tmp/opencode/flutter-elinux-src
   export PATH=/tmp/opencode/flutter-elinux-src/bin:$PATH
   flutter-elinux --version
   ```

2. Generate the Linux project files if they are missing (`flutter_app/elinux/`
   is already checked in):

   ```bash
   cd flutter_app
   flutter-elinux create --platforms=elinux .
   ```

3. Cross-compile for `aarch64-linux-gnu` against the RK3568 Debian rootfs.
   Because Debian Buster lacks the C++ dev headers/libs for Flutter, extract
   the ARM64 `libstdc++-8-dev`/`libgcc-8-dev` files into
   `/tmp/opencode/cross-sysroot/usr` and link with `lld`. The `.deb` symlinks
   `libgcc_s.so`/`libstdc++.so` are broken on the host, so copy the runtime
   libraries from the mounted rootfs and fix the `libgcc_s.so` symlink:

   ```bash
   mkdir -p /tmp/opencode/cross-sysroot/usr/lib/aarch64-linux-gnu
   cp -L /tmp/opencode/rootfs-work/mnt/lib/aarch64-linux-gnu/libgcc_s.so.1 \
     /tmp/opencode/cross-sysroot/usr/lib/aarch64-linux-gnu/
   cp -L /tmp/opencode/rootfs-work/mnt/usr/lib/aarch64-linux-gnu/libstdc++.so.6 \
     /tmp/opencode/cross-sysroot/usr/lib/aarch64-linux-gnu/
   ln -sfn ../../../aarch64-linux-gnu/libgcc_s.so.1 \
     /tmp/opencode/cross-sysroot/usr/lib/gcc/aarch64-linux-gnu/8/libgcc_s.so
   ```

   ```bash
   PATH=/tmp/opencode/flutter-elinux-src/bin:$PATH flutter-elinux build elinux \
     --release \
     --target-arch=arm64 \
     --target-backend-type=gbm \
     --target-compiler-triple=aarch64-linux-gnu \
     --target-sysroot=/tmp/opencode/rootfs-work/mnt \
     --target-compiler-flags="--gcc-toolchain=/tmp/opencode/cross-sysroot/usr -fuse-ld=lld -L/tmp/opencode/cross-sysroot/usr/lib/gcc/aarch64-linux-gnu/8 -L/tmp/opencode/cross-sysroot/usr/lib/aarch64-linux-gnu -L/tmp/opencode/rootfs-work/mnt/usr/lib/aarch64-linux-gnu -Wno-unused-command-line-argument" \
     --dart-define=POS_DATA_DIR=/userdata/andromeda_pos
   ```

   `--target-sysroot` points at the rootfs mounted read-only with `fuse2fs`.
   The bundle is written to
   `flutter_app/build/elinux/arm64/release/bundle/` and contains the
   `andromeda_pos` executable, `lib/libapp.so`,
   `lib/libflutter_elinux_gbm.so`, `lib/libflutter_engine.so`, and `data/`.

## Runtime integration into the Debian image

The POS app is installed at `/opt/andromeda_pos` in the RK3568 rootfs
(`build_debian_os/update_flutterelinux.img`), built from
`build_debian_os/update.img` without modifying the original. The desktop
environment/display-manager is removed and the default target is
`multi-user.target`. `/opt/andromeda_pos/lib/libstdc++.so.6.0.28` (with
`libstdc++.so.6` symlink) is bundled because Debian Buster's system
`libstdc++` is too old for the Flutter engine. `build_debian_os/andromeda-pos.service`
runs the app as `linaro` with `LD_LIBRARY_PATH=/opt/andromeda_pos/lib`,
`POS_DATA_DIR=/userdata/andromeda_pos`, and
`--bundle=/opt/andromeda_pos` (the runner requires the `--bundle` argument),
and
`build_debian_os/andromeda-userdata-resize.service` expands `/userdata` on
first boot. The JSON database is stored at
`/userdata/andromeda_pos/pos_data.json`.

## Rebuilding the image

1. Mount the working rootfs read-only as the build sysroot.
2. Build the ARM64 GBM bundle as above.
3. Unmount the rootfs and write the bundle into `/opt/andromeda_pos`, install
   the two systemd unit files and symlinks, then run `e2fsck -fn` on the
   rootfs image.
4. Repack the modified rootfs into RKAF with `afptool-rs pack-rkaf`, then into
   the final RKFW image with `afptool-rs pack-rkfw`.
5. Verify partition count and MD5 with `rk_image_tool info`; copy the result to
   `build_debian_os/update_flutterelinux.img` and update
   `build_debian_os/update_flutterelinux.img.sha256`.

The full step-by-step commands, service definitions, and verification checklist
are in `build_debian_os/README.md`, including Linux flashing with Rockchip's
`upgrade_tool` (`build_debian_os/tools/Linux_Upgrade_Tool/upgrade_tool uf
update_flutterelinux.img`). The Windows-only RKDevTool is not required. The
original `build_debian_os/update.img` must remain unchanged (SHA-256
`f58aa5204977ed3e83413952265348af50d79566d9cd46893530f1d48644a84f`).
No device has been flashed and DWIN display/touch/GPU runtime is still
unverified.
