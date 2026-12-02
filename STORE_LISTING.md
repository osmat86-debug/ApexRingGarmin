# Garmin Connect IQ Store Submission Kit — ApexRing

Everything below is ready to upload to the [Garmin Connect IQ Developer Dashboard](https://apps.garmin.com/developer/dashboard).

---

## 1. Files to Upload

| Field in Connect IQ Portal | File in Repository |
|---|---|
| **App Package (`.iq`)** | `ApexRing.iq` (from GitHub Actions artifact `ApexRing-ConnectIQ-iq` or GitHub Release) |
| **App Icon** | `store_assets/icon_512x512.png` (512×512 PNG) |
| **Hero / Cover Image** | `store_assets/hero_1440x720.png` (1440×720 PNG) |
| **Screenshot 1 (Default Red)** | `store_assets/screenshot_default.png` (454×454 PNG) |
| **Screenshot 2 (Tactical Green)** | `store_assets/screenshot_tactical_green.png` (454×454 PNG) |
| **Screenshot 3 (Ocean Cyan)** | `store_assets/screenshot_ocean_cyan.png` (454×454 PNG) |

> **Important (Developer Signing Key):**
> Garmin Connect IQ Store requires `.iq` packages to be signed with your permanent RSA-4096 DER developer key.
> 1. If you don't have one yet, generate it once and keep it safe:
>    ```bash
>    openssl genrsa -out developer_key.pem 4096
>    openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
>    base64 -w 0 developer_key.der
>    ```
> 2. Add the base64 output as a GitHub repository secret named `GARMIN_DEVELOPER_KEY_B64` in **Settings → Secrets and variables → Actions**.
> 3. Re-run the **Build Garmin Watchface** workflow (or push a tag like `v1.0.0`) and download the signed `ApexRing.iq` artifact.

---

## 2. Store Listing Texts (Copy-Paste Ready)

### App Name
`ApexRing`

### Category
`Watch Faces`

### Short Description (1-line summary)
`Bold radial bezel watchface with 8 customizable data fields, dual live ring gauges, solid/outlined digital time, and full color themes.`

### Full Description
```text
ApexRing is a crisp, high-contrast tactical watchface designed for round Garmin MIP and AMOLED watches.

KEY FEATURES:
• Bold Two-Tone Digital Time — solid hours paired with outlined minutes for instant readability
• 6 Curved Outer Bezel Data Fields — cleanly arranged around the perimeter with 6 radial accent ticks
• 2 Center Data Fields — above and below the clock (e.g. Activity Status & VO2 Max)
• 2 Live Ring Gauges — top-right and bottom-right colored arcs with inward-pointing indicators (Solar/Battery, Heart Rate, Steps Goal, Body Battery, Stress, or Off)
• 21 Data Sources for EVERY Field — Date, Weather Hi/Lo, Current Temp, Solar %, Heart Rate, Altitude, Steps, VO2 Max, Activity Status, Battery %, Battery Days, Calories, Distance, Body Battery, Stress, SpO2, Floors, Barometric Pressure (hPa/mmHg), Sunrise/Sunset, Resting HR, Notifications, or Off
• Full Color Customization — independently customize Background, Hours, Minutes & Ticks, Bezel Text, Center Text, Top Gauge, and Bottom Gauge colors
• AMOLED Burn-In Protection — compliant low-pixel-ratio shifted Always-On Display (AOD)
• Native Vector Radial Text on API 4.2+ watches + custom crisp stroke curved font fallback on Fenix 6 / MIP devices

HOW TO CUSTOMIZE:
Open Garmin Connect IQ app on your phone → My Device → My Watch Faces → ApexRing → Settings.
```

### What's New (v1.4.0)
```text
v1.4.0:
- Fixed equal font height for labels & values across all MIP and AMOLED watches
- Progress bar arrows now sit strictly centered on the active segment pointing outward toward the arc
- Added 4 conditional gradient modes for progress bars (Red→Purple→Green, Red→Green, Green→Red, Rainbow)
- Added separate colors for descriptions (labels) and metric values (outer ring & center fields)
- Added label font weight toggle (Thin / Normal)
- Structured settings into clear sections ([General], [Clock], [Text], [Top Bar], [Bottom Bar], [Fields])

v1.3.0:
- Fully decoupled colors for Hours, Minutes, Bezel Ticks, Center Top, Center Bottom, and Inactive Segments
- Independent styles & segment counts (3–12) for Top and Bottom progress bars
- Full Ukrainian & English localization
```

---

## 3. Опис для Connect IQ Store українською (Українська)

### Короткий опис
`Чіткий циферблат із 8 налаштовуваними полями по колу й у центрі, 2 живими шкалами, вибором кольорів та українською мовою.`

### Повний опис
```text
ApexRing — контрастний тактичний циферблат для круглих годинників Garmin (MIP та AMOLED) з повною підтримкою української мови.

ОСНОВНІ МОЖЛИВОСТІ:
• Великий двоколірний час — залиті години та контурні хвилини для миттєвої читабельності
• 6 вигнутих полів по зовнішньому безелю + 6 радіальних поділок
• 2 центральні поля над і під часом (наприклад, Статус активності та VO2 МАКС)
• 2 живі кольорові шкали зі стрілками (Сонце/Батарея, Пульс, Ціль кроків, Body Battery, Стрес або Вимкнено)
• 21 показник для КОЖНОГО поля — Дата, Погода (Макс/Мін), Поточна температура, Сонце %, Пульс, Висота, Кроки, VO2 Max, Статус активності, Заряд %, Дні батареї, Калорії, Дистанція, Body Battery, Стрес, SpO2, Поверхи, Тиск (гПа/мм рт. ст.), Схід/Захід сонця, Пульс у спокої, Сповіщення або Вимкнено
• 7 незалежних налаштувань кольору
• Українська та англійська мови (Авто за мовою годинника або ручний вибір у налаштуваннях)
• Захист від вигоряння AMOLED (Always-On Display зі зміщенням)

ЯК НАЛАШТУВАТИ:
Відкрийте додаток Garmin Connect IQ на смартфоні → Мій пристрій → Мої циферблати → ApexRing → Налаштування.
```

