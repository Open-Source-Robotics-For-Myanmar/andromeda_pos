# Docker image ဖြင့် Flutter eLinux Project အသစ် ဖန်တီးခြင်း

အောက်ပါ command များကို project အသစ်ထားလိုသော parent directory မှ run ပါ။
Docker image `romrobotics/flutter_elinux_builder:ubuntu22` ကို အရင် build လုပ်ထားရပါမယ်။

```bash
PROJECT_NAME=my_flutter_app

# Project အတွက် host ပေါ်မှာ folder အသစ်ဖန်တီးပါ။ Folder ရှိပြီးသားမဖြစ်ရပါ။
mkdir "$PROJECT_NAME"

# Container ထဲက flutter-elinux ကိုသုံးပြီး eLinux platform ပါသော project ဖန်တီးပါ။
docker run --rm -it \
  -v "$PWD/$PROJECT_NAME:/workspace" \
  -w /workspace \
  romrobotics/flutter_elinux_builder:ubuntu22 \
  flutter-elinux create --platforms=elinux --project-name "$PROJECT_NAME" .
```

ဖန်တီးပြီးနောက် project ထဲမှာ `pubspec.yaml` နဲ့ `elinux/` ရှိကြောင်း စစ်ပါ:

```bash
test -f "$PROJECT_NAME/pubspec.yaml" && test -d "$PROJECT_NAME/elinux" \
  && echo "Flutter eLinux project created: $PWD/$PROJECT_NAME"
```

Docker image ကို build လုပ်ရာတွင် host ရဲ့ UID/GID ကို
`--build-arg UID="$(id -u)"` နဲ့ `--build-arg GID="$(id -g)"` ဟု
သတ်မှတ်ထားပါက container က ဖန်တီးသည့် ဖိုင်များကို host user က ပြင်ဆင်နိုင်ပါမယ်။
Project ဖန်တီးချိန်တွင် pub packages များကို ရယူရန် Docker container မှ
အင်တာနက်ချိတ်ဆက်နိုင်ရပါမယ်။
