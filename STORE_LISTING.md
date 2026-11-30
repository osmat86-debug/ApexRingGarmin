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

### What's New (v1.0.0)
```text
Initial release:
- 6 curved outer bezel data fields + 2 center data fields (21 data sources each)
- 2 live inner ring gauges with directional arrows
- 7 independent color settings
- AMOLED burn-in safe Always-On Display
- Support for 60+ round Garmin watches (Fenix 6/7/8, Epix, Forerunner, Venu, Vivoactive, Enduro, MARQ, Descent, Approach)
```
