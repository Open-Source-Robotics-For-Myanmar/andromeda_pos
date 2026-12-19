# ARM64 Target Sysroot ပြင်ဆင်ခြင်း

ဒီလမ်းညွှန်မှာ Rockchip firmware `DMG10600C101-40WTCZOS-1.img` ထဲက
`rootfs.img` ကိုထုတ်ပြီး ARM64 build အတွက်လိုတဲ့ဖိုင်တွေကို
`00_setup_DWIN_LCD/.sysroot/` ထဲမှာ ပြင်ဆင်ပါတယ်။ Command များကို
workspace root မှာ run ပါ။



## လိုအပ်သောဖိုင်များ


Firmware ရဲ့ `boot.img`, `userdata.img` စတဲ့ partition အားလုံးကို build အတွက်
မလိုပေမယ့် 
`rootfs.img` နဲ့လိုအပ်တဲ့ဖိုင်တွေကိုလည်း `.sysroot/` ထဲမှာထားပါတယ်။
