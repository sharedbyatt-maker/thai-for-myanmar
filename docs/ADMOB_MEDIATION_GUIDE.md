# Chang Thai — AdMob Mediation & `app-ads.txt` Setup Guide

This guide covers the Phase 2 console steps required to lift Thailand & Myanmar eCPM after shipping the updated Android AAB.

## 1. `app-ads.txt` Status (Already Live)

- **Developer Website in Play Store:** `https://thai-for-myanmar-web-preview.onrender.com/`
- **Live URL:** `https://thai-for-myanmar-web-preview.onrender.com/app-ads.txt`
- **Source file in repo:** `web/app-ads.txt`
- **Current verified content (`HTTP 200`):**

```text
google.com, pub-7351657203026829, DIRECT, f08c47fec0942fa0
```

**စစ်ဆေးရန်:** AdMob Console → **Apps → View all apps → app-ads.txt** ထဲမှာ **Verified (အစိမ်းရောင်)** ပြနေကြောင်း အတည်ပြုပါ (`onrender.com` သည် Public Suffix List တွင် ပါဝင်သောကြောင့် subdomain crawl ရပါသည်)။

---

## 2. Opt-In Android Mediation Adapters (`CHANG_THAI_ENABLE_MEDIATION=1`)

**Default build (Option 1 — pure Google AdMob only):** ပုံမှန်အတိုင်း build ထုတ်ရင် **Google AdMob တစ်ခုတည်း** သန့်သန့်ပဲ ပါဝင်ပါသည် (APK အသေးဆုံး၊ third-party ad SDK အပိုမပါ၊ Play Data Safety အသစ်ပြင်စရာမလို)။

Weekly traffic **`~15K–20K+` queries/week** ကျော်လာချိန်တွင် `CHANG_THAI_ENABLE_MEDIATION=1` environment variable သတ်မှတ်ပြီး `tool/configure_android.py` (သို့ `tool/build_release_aab.ps1`) ကို run လိုက်ပါက အောက်ပါ GMA **`24.9.0`**-compatible Bidding Mediation adapters ၂ ခုနှင့် ၎င်းတို့၏ R8 rules များကို အလိုအလျောက် ထည့်သွင်းပေးပါသည်:

```kotlin
dependencies {
    implementation("com.google.ads.mediation:facebook:6.21.0.1")
    implementation("com.google.ads.mediation:applovin:13.5.1.0")
}
```

- **Compatibility note:** အထက်ပါ versions ၂ ခုသည် `google_mobile_ads: ^7.0.0` (Google Mobile Ads Android SDK **`24.9.0`**) နှင့် ကိုက်ညီပြီးသား versions ဖြစ်ပါသည်။ `google_mobile_ads` ကို GMA 25+ သို့ upgrade မလုပ်မချင်း adapter များကို 25.x သို့ မတိုးပါနှင့်။
- AAB အသစ် Play Store ပေါ်တင်ပြီးတာနဲ့ AdMob Console ထဲမှာ Mediation Bidding ဖွင့်လိုက်ရုံဖြင့် နောက်ထပ် app update မလိုဘဲ eCPM အပြိုင်တင်ပြီး တက်လာပါမည်။

---

## 3. Meta Audience Network Bidding Setup (အမြင့်ဆုံး SEA eCPM Lift)

ထိုင်းနှင့် မြန်မာ ဈေးကွက်တွင် Meta ကြော်ငြာရှင် demand အများဆုံးဖြစ်သဖြင့် အရင်ဆုံး ချိတ်ဆက်သင့်ပါသည်။

1. **Meta Monetization Manager** (`business.facebook.com/monetization`) တွင် Business Account / Property ဖွင့်ပြီး Android app (`com.sharedbyatt.thaiformyanmar`) ထည့်ပါ။
2. **Placements** ၄ မျိုး ဖန်တီးပါ:
   - Banner
   - Native
   - Interstitial
   - Rewarded Video
3. **AdMob Console → Mediation → Create mediation group**
   - Platform: **Android**
   - Ad format: တစ်မျိုးချင်းစီ (Banner, Native, Interstitial, Rewarded)
   - Countries: **Thailand, Myanmar** (သို့မဟုတ် **All countries**)
   - **Bidding ad sources → Add ad source → Meta Audience Network**
   - Placement ID များ ထည့်ပြီး Save လုပ်ပါ။
4. Meta dashboard မှ ပေးသော seller line ကို `web/app-ads.txt` ထဲ ထပ်ပေါင်းပြီး Render သို့ deploy လုပ်ပါ:
   ```text
   facebook.com, <YOUR_META_APP_ID>, DIRECT, c3e20eee3f780d68
   ```

---

## 4. AppLovin Bidding Setup

1. **AppLovin Dashboard** (`dash.applovin.com`) တွင် account ဖွင့်ပြီး **SDK Key** ကို ကူးယူပါ။
2. **AdMob Console → Mediation → Mediation group** ထဲတွင် **Bidding ad sources → Add ad source → AppLovin** ရွေးပြီး SDK Key & Zone ID များ ထည့်ပါ။
3. AppLovin dashboard မှ ပေးသော `app-ads.txt` seller lines များကို `web/app-ads.txt` ထဲ ထပ်ပေါင်းပြီး Render သို့ deploy လုပ်ပါ။

---

## 5. Google Play Data Safety & Verification Reminder

- **Google Play Console → App content → Data safety**: Advertising ID / Device ID ကို **Advertising or marketing** အတွက် third-party ad mediation SDKs (Google AdMob, Meta Audience Network, AppLovin) ဖြင့် စုဆောင်း/မျှဝေကြောင်း ကိုက်ညီစွာ ကြေညာထားပြီးဖြစ်ကြောင်း ပြန်စစ်ပါ။
- Mediation ဖွင့်ပြီး ၂၄–၄၈ နာရီအကြာတွင် **AdMob Console → Mediation → Mediation reports** မှာ Ad source အလိုက် **Observed eCPM** နဲ့ **Match rate** ကို စစ်ဆေးပါ။
