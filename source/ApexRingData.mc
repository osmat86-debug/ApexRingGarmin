import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Position;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.Weather;

// Provides formatted strings for all 25 configurable watchface fields
// (including OpenWeatherMap conditions, humidity, and wind) and 8 ring gauge providers.
module ApexRingData {

    const MONTHS_EN = ["JAN","FEB","MAR","APR","MAY","JUNE","JULY","AUG","SEPT","OCT","NOV","DEC"];
    const DAYS_EN = ["SUN","MON","TUE","WED","THU","FRI","SAT"];
    const MONTHS_UK = ["СІЧ","ЛЮТ","БЕР","КВІТ","ТРАВ","ЧЕРВ","ЛИП","СЕРП","ВЕР","ЖОВТ","ЛИСТ","ГРУД"];
    const DAYS_UK = ["НД","ПН","ВТ","СР","ЧТ","ПТ","СБ"];

    // RAM cache for Flash Storage values (eliminates repeated Storage.getValue() Flash reads on every frame)
    var _cacheLoaded as Boolean = false;
    var _owmCache as Dictionary? = null;
    var _uaCharCache as String? = null;
    var _uaTsCache as Number = 0;
    var _uaErrCache as Number = 0;
    var _lastLocCheckTs as Number = 0;

    function invalidateCache() as Void {
        _cacheLoaded = false;
    }

    function ensureStorageCache() as Void {
        if (_cacheLoaded) { return; }
        _cacheLoaded = true;
        _owmCache = null;
        _uaCharCache = null;
        _uaTsCache = 0;
        _uaErrCache = 0;
        try {
            var owm = Storage.getValue("OwmData");
            if (owm instanceof Dictionary) { _owmCache = owm; }
            var ch = Storage.getValue("UaAlertChar");
            if (ch instanceof String) { _uaCharCache = ch; }
            var ts = Storage.getValue("UaAlertTs");
            if (ts instanceof Number) { _uaTsCache = ts; }
            var err = Storage.getValue("UaAlertErr");
            if (err instanceof Number) { _uaErrCache = err; }
        } catch (e) {}
    }

    // Throttled (once per 15 min) GPS/weather coordinate save for background OpenWeatherMap service
    function updateSavedLocation(hasOwmKey as Boolean) as Void {
        if (!hasOwmKey) { return; }
        var nowTs = Time.now().value();
        if (_lastLocCheckTs != 0 && (nowTs - _lastLocCheckTs) < 900) {
            return;
        }
        _lastLocCheckTs = nowTs;

        var loc = null as Position.Location?;
        var ai = Activity.getActivityInfo();
        if (ai != null && ai.currentLocation != null) {
            loc = ai.currentLocation;
        }
        if (loc == null && Toybox has :Weather) {
            var cc = Weather.getCurrentConditions();
            if (cc != null && cc.observationLocationPosition != null) {
                loc = cc.observationLocationPosition;
            }
        }
        if (loc != null) {
            var deg = loc.toDegrees();
            if (deg != null && deg.size() >= 2) {
                var lat = deg[0].toFloat();
                var lon = deg[1].toFloat();
                if (lat != 0.0 || lon != 0.0) {
                    var oldLat = Storage.getValue("OwmLat");
                    var oldLon = Storage.getValue("OwmLon");
                    var needSave = !(oldLat instanceof Float) || !(oldLon instanceof Float);
                    if (!needSave) {
                        var dLat = lat - (oldLat as Float);
                        var dLon = lon - (oldLon as Float);
                        if (dLat < 0.0) { dLat = -dLat; }
                        if (dLon < 0.0) { dLon = -dLon; }
                        if (dLat > 0.02 || dLon > 0.02) { needSave = true; }
                    }
                    if (needSave) {
                        Storage.setValue("OwmLat", lat);
                        Storage.setValue("OwmLon", lon);
                    }
                }
            }
        }
    }

    function getFreshOwm() as Dictionary? {
        ensureStorageCache();
        if (_owmCache != null) {
            var ts = _owmCache["ts"];
            if (ts instanceof Number && (Time.now().value() - ts <= 10800)) {
                return _owmCache;
            }
        }
        return null;
    }

    // Returns [label, value] so center fields can style label & value distinctly,
    // while outer radial fields join them with a space.
    function getFieldPair(
        id as Number,
        act as ActivityMonitor.Info,
        stats as System.Stats,
        settings as System.DeviceSettings,
        pressureUnit as Number,
        isUk as Boolean,
        dateFormat as Number
    ) as Array<String> {
        if (id == 0) {
            var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
            var mNum = info.month as Number;
            var m = mNum - 1;
            var d = info.day as Number;
            var yr = (info.year as Number) % 100;
            var dow = (info.day_of_week as Number) - 1;
            var months = isUk ? MONTHS_UK : MONTHS_EN;
            var days = isUk ? DAYS_UK : DAYS_EN;
            var mStr = (m >= 0 && m < 12) ? (months[m] as String) : "";
            var dStr = (dow >= 0 && dow < 7) ? (days[dow] as String) : "";
            if (dateFormat == 1) {
                return [dStr, d.toString() + " " + mStr];
            } else if (dateFormat == 2) {
                return ["", d.format("%02d") + "." + mNum.format("%02d") + " " + dStr];
            } else if (dateFormat == 3) {
                return ["", d.format("%02d") + "/" + mNum.format("%02d") + " " + dStr];
            } else if (dateFormat == 4) {
                return ["", d.format("%02d") + "." + mNum.format("%02d") + "." + yr.format("%02d")];
            } else if (dateFormat == 5) {
                return ["", mNum.format("%02d") + "/" + d.format("%02d") + " " + dStr];
            }
            return [mStr + " " + dStr, d.toString()];
        } else if (id == 1) {
            return getWeatherHiLo(settings, isUk);
        } else if (id == 2) {
            return [isUk ? "ТЕМП" : "TEMP", getCurrentTemp(settings)];
        } else if (id == 22) {
            return getWeatherConditionPair(settings, isUk);
        } else if (id == 23) {
            return [isUk ? "ВОЛ" : "HUM", getHumidityText()];
        } else if (id == 24) {
            return [isUk ? "ВІТ" : "WIND", getWindText(isUk)];
        } else if (id == 3) {
            return [isUk ? "СОНЦЕ" : "SOLAR", getSolarText(stats)];
        } else if (id == 4) {
            return [isUk ? "ПУЛЬС" : "HR", getHeartRateText()];
        } else if (id == 5) {
            return [isUk ? "ВИС" : "ALT", getAltitudeText(settings)];
        } else if (id == 6) {
            var steps = (act.steps != null) ? (act.steps as Number) : 0;
            return [isUk ? "КРОКИ" : "STEPS", steps.toString()];
        } else if (id == 7) {
            return [isUk ? "VO2 МАКС" : "VO2 MAX", getVO2MaxText()];
        } else if (id == 8) {
            return [getActivityStatus(act, isUk), ""];
        } else if (id == 9) {
            var bat = (stats.battery + 0.5).toNumber();
            return [isUk ? "ЗАРЯД" : "BAT", bat.toString() + "%"];
        } else if (id == 10) {
            var unitD = isUk ? "Д" : "D";
            if (stats has :batteryInDays && stats.batteryInDays != null) {
                return [isUk ? "ЗАРЯД" : "BAT", (stats.batteryInDays as Float).format("%.0f") + unitD];
            }
            return [isUk ? "ЗАРЯД" : "BAT", "--" + unitD];
        } else if (id == 11) {
            var cal = (act.calories != null) ? (act.calories as Number) : 0;
            return [isUk ? "ККАЛ" : "CAL", cal.toString()];
        } else if (id == 12) {
            var metric = settings.distanceUnits == System.UNIT_METRIC;
            var dist = (act.distance != null) ? (act.distance as Number) : 0;
            var d = metric ? (dist / 100000.0) : (dist / 160934.4);
            var u = isUk ? (metric ? "К" : "М") : (metric ? "K" : "M");
            return [isUk ? "ДИСТ" : "DIST", d.format("%.1f") + u];
        } else if (id == 13) {
            return [isUk ? "ЕНЕРГ" : "BODY", getBodyBatteryText()];
        } else if (id == 14) {
            return [isUk ? "СТРЕС" : "STRESS", getStressText()];
        } else if (id == 15) {
            return ["SPO2", getSpO2Text()];
        } else if (id == 16) {
            var flrLbl = isUk ? "ПОВ" : "FLR";
            if (act has :floorsClimbed && act.floorsClimbed != null) {
                return [flrLbl, (act.floorsClimbed as Number).toString()];
            }
            return [flrLbl, "--"];
        } else if (id == 17) {
            return [isUk ? "ТИСК" : "BAR", getPressureText(pressureUnit)];
        } else if (id == 18) {
            return getNextSunPair(settings, isUk);
        } else if (id == 19) {
            return [isUk ? "СПОК" : "RHR", getRestingHRText()];
        } else if (id == 20) {
            return [isUk ? "ПОВІД" : "MSG", settings.notificationCount.toString()];
        } else if (id == 25) {
            return getUaAlertPair(getUaAlertState(0), isUk);
        }
        return ["", ""];
    }

    // Returns UA alert state: 0=Unknown, 1=Clear (Відбій), 2=Yellow (Жовтий), 3=Red (Червоний)
    function getUaAlertState(previewMode as Number) as Number {
        if (previewMode == 1) { return 3; }
        if (previewMode == 2) { return 2; }
        if (previewMode == 3) { return 1; }
        ensureStorageCache();
        var ch = _uaCharCache;
        if (ch != null && ch.length() >= 1) {
            var c0 = ch.substring(0, 1);
            if (c0 != null) {
                if (c0.equals("R") || c0.equals("A")) { return 3; }
                if (c0.equals("Y") || c0.equals("P")) { return 2; }
                if (c0.equals("N")) { return 1; }
            }
        }
        return 0;
    }

    // Maps UA alert state to MIP/AMOLED color (Red / Yellow / Green or theme fallback)
    function getUaAlertColor(state as Number, clearStyle as Number, fallbackColor as Number) as Number {
        if (state == 3) { return 0xFF0000; }
        if (state == 2) { return 0xFFFF00; }
        if (state == 1) { return (clearStyle == 0) ? 0x00FF00 : fallbackColor; }
        return fallbackColor;
    }

    function getUaAlertPair(state as Number, isUk as Boolean) as Array<String> {
        if (state == 3 || state == 2) { return ["", isUk ? "ТРИВОГА" : "ALERT"]; }
        if (state == 1) { return ["", isUk ? "ВІДБІЙ" : "CLEAR"]; }
        ensureStorageCache();
        if (_uaErrCache != 0) {
            return ["", "E" + _uaErrCache.toString()];
        }
        return ["", "--"];
    }

    function getFieldString(
        id as Number,
        act as ActivityMonitor.Info,
        stats as System.Stats,
        settings as System.DeviceSettings,
        pressureUnit as Number,
        isUk as Boolean,
        dateFormat as Number
    ) as String {
        if (id == 21) { return ""; }
        var pair = getFieldPair(id, act, stats, settings, pressureUnit, isUk, dateFormat);
        var a = pair[0] as String;
        var b = pair[1] as String;
        if (a.length() == 0) { return b; }
        if (b.length() == 0) { return a; }
        return a + " " + b;
    }

    // Returns 0.0..1.0 or -1.0 if gauge is Off
    function getGaugeRatio(
        gaugeId as Number,
        act as ActivityMonitor.Info,
        stats as System.Stats
    ) as Float {
        if (gaugeId == 7) { return -1.0; }
        var val = 0.5;
        if (gaugeId == 0) {
            // Solar if available & > 0, else Battery %
            if (stats has :solarIntensity && stats.solarIntensity != null) {
                var sol = (stats.solarIntensity as Numeric).toFloat();
                if (sol > 0.0) {
                    val = sol / 100.0;
                } else {
                    val = stats.battery / 100.0;
                }
            } else {
                val = stats.battery / 100.0;
            }
        } else if (gaugeId == 1) {
            // Heart Rate mapped 40..190 bpm
            var hr = getHeartRateNum();
            if (hr != null) {
                val = (hr - 40.0) / 150.0;
            } else {
                val = 0.25;
            }
        } else if (gaugeId == 2) {
            val = stats.battery / 100.0;
        } else if (gaugeId == 3) {
            var steps = (act.steps != null) ? (act.steps as Number) : 0;
            var goal = (act.stepGoal != null && (act.stepGoal as Number) > 0) ? (act.stepGoal as Number) : 10000;
            val = steps.toFloat() / goal.toFloat();
        } else if (gaugeId == 4) {
            var bb = getLatestSensorNum(:getBodyBatteryHistory);
            val = (bb != null) ? (bb / 100.0) : 0.5;
        } else if (gaugeId == 5) {
            var st = getLatestSensorNum(:getStressHistory);
            val = (st != null) ? (st / 100.0) : 0.25;
        } else if (gaugeId == 6) {
            var cal = (act.calories != null) ? (act.calories as Number) : 0;
            val = cal.toFloat() / 2500.0;
        }
        if (val < 0.0) { val = 0.0; }
        if (val > 1.0) { val = 1.0; }
        return val;
    }

    function getActivityStatus(act as ActivityMonitor.Info, isUk as Boolean) as String {
        var steps = (act.steps != null) ? (act.steps as Number) : 0;
        var goal = (act.stepGoal != null && (act.stepGoal as Number) > 0) ? (act.stepGoal as Number) : 10000;
        var ratio = steps.toFloat() / goal.toFloat();
        var weekMin = 0;
        if (act has :activeMinutesWeek && act.activeMinutesWeek != null) {
            var am = act.activeMinutesWeek;
            if (am != null) { weekMin = am.total; }
        }
        if (ratio >= 0.85 || weekMin >= 150) { return isUk ? "ПРОДУКТИВНО" : "PRODUCTIVE"; }
        if (ratio >= 0.45 || weekMin >= 75) { return isUk ? "ПІДТРИМКА" : "MAINTAINING"; }
        if (ratio >= 0.15 || weekMin >= 20) { return isUk ? "АКТИВНО" : "ACTIVE"; }
        return isUk ? "ВІДНОВЛЕННЯ" : "RECOVERY";
    }

    function convertTemp(c as Numeric, settings as System.DeviceSettings) as Number {
        var t = c.toFloat();
        if (settings.temperatureUnits == System.UNIT_STATUTE) {
            t = t * 9.0 / 5.0 + 32.0;
        }
        return (t >= 0) ? (t + 0.5).toNumber() : (t - 0.5).toNumber();
    }

    function isNum(v as Object?) as Boolean {
        return (v instanceof Number || v instanceof Float || v instanceof Double);
    }

    function getWeatherHiLo(settings as System.DeviceSettings, isUk as Boolean) as Array<String> {
        var hiLbl = isUk ? "В " : "H ";
        var loLbl = isUk ? "Н " : "L ";
        var owm = getFreshOwm();
        if (owm != null && isNum(owm["hi"]) && isNum(owm["lo"])) {
            return [
                hiLbl + convertTemp(owm["hi"] as Numeric, settings).toString(),
                loLbl + convertTemp(owm["lo"] as Numeric, settings).toString()
            ];
        }
        if (Toybox has :Weather) {
            var cc = Weather.getCurrentConditions();
            var hi = null as Numeric?;
            var lo = null as Numeric?;
            if (cc != null) {
                if (cc has :highTemperature && cc.highTemperature != null) { hi = cc.highTemperature; }
                if (cc has :lowTemperature && cc.lowTemperature != null) { lo = cc.lowTemperature; }
            }
            if ((hi == null || lo == null) && Weather has :getDailyForecast) {
                var df = Weather.getDailyForecast();
                if (df != null && df.size() > 0) {
                    var today = df[0];
                    if (hi == null && today.highTemperature != null) { hi = today.highTemperature; }
                    if (lo == null && today.lowTemperature != null) { lo = today.lowTemperature; }
                }
            }
            if (hi != null && lo != null) {
                return [hiLbl + convertTemp(hi, settings).toString(), loLbl + convertTemp(lo, settings).toString()];
            }
            if (cc != null && cc.temperature != null) {
                return [isUk ? "ТЕМП" : "TEMP", convertTemp(cc.temperature as Numeric, settings).toString() + "*"];
            }
        }
        return [hiLbl + "--", loLbl + "--"];
    }

    function getCurrentTemp(settings as System.DeviceSettings) as String {
        var owm = getFreshOwm();
        if (owm != null && isNum(owm["t"])) {
            return convertTemp(owm["t"] as Numeric, settings).toString() + "*";
        }
        if (Toybox has :Weather) {
            var cc = Weather.getCurrentConditions();
            if (cc != null && cc.temperature != null) {
                return convertTemp(cc.temperature as Numeric, settings).toString() + "*";
            }
        }
        return "--*";
    }

    function getWeatherConditionPair(settings as System.DeviceSettings, isUk as Boolean) as Array<String> {
        var owm = getFreshOwm();
        if (owm != null && owm["cid"] instanceof Number) {
            var condStr = owmCodeToText(owm["cid"] as Number, isUk);
            var tempStr = isNum(owm["t"])
                ? (convertTemp(owm["t"] as Numeric, settings).toString() + "*")
                : "--*";
            return [condStr, tempStr];
        }
        if (Toybox has :Weather) {
            var cc = Weather.getCurrentConditions();
            if (cc != null) {
                var cStr = (cc.condition != null) ? garminCondToText(cc.condition as Number, isUk) : (isUk ? "ПОГОДА" : "WEATHER");
                var tStr = (cc.temperature != null) ? (convertTemp(cc.temperature as Numeric, settings).toString() + "*") : "--*";
                return [cStr, tStr];
            }
        }
        return [isUk ? "ПОГОДА" : "WEATHER", "--*"];
    }

    function owmCodeToText(code as Number, isUk as Boolean) as String {
        if (code >= 200 && code < 300) { return isUk ? "ГРОЗА" : "STORM"; }
        if (code >= 300 && code < 400) { return isUk ? "МРЯКА" : "DRIZZLE"; }
        if (code >= 500 && code < 600) { return isUk ? "ДОЩ" : "RAIN"; }
        if (code >= 600 && code < 700) { return isUk ? "СНІГ" : "SNOW"; }
        if (code >= 700 && code < 800) { return isUk ? "ТУМАН" : "FOG"; }
        if (code == 800) { return isUk ? "ЯСНО" : "CLEAR"; }
        if (code == 801 || code == 802) { return isUk ? "ХМАРНО" : "CLOUDS"; }
        return isUk ? "ПОХМУРО" : "OVERCAST";
    }

    function garminCondToText(cond as Number, isUk as Boolean) as String {
        if (cond == 0 || cond == 23 || cond == 40) { return isUk ? "ЯСНО" : "CLEAR"; }
        if (cond == 1 || cond == 2 || cond == 22 || cond == 52) { return isUk ? "ХМАРНО" : "CLOUDS"; }
        if (cond == 20) { return isUk ? "ПОХМУРО" : "OVERCAST"; }
        if (cond == 3 || cond == 14 || cond == 15 || cond == 24 || cond == 25 || cond == 26 || cond == 27 || cond == 45) { return isUk ? "ДОЩ" : "RAIN"; }
        if (cond == 4 || cond == 16 || cond == 17 || cond == 43 || cond == 44 || cond == 46 || cond == 47 || cond == 48 || cond == 51) { return isUk ? "СНІГ" : "SNOW"; }
        if (cond == 6 || cond == 12 || cond == 28 || cond == 41 || cond == 42) { return isUk ? "ГРОЗА" : "STORM"; }
        if (cond == 8 || cond == 9 || cond == 29 || cond == 30 || cond == 31 || cond == 33 || cond == 39) { return isUk ? "ТУМАН" : "FOG"; }
        if (cond == 5) { return isUk ? "ВІТЕР" : "WINDY"; }
        return isUk ? "ХМАРНО" : "CLOUDS";
    }

    function getHumidityText() as String {
        var owm = getFreshOwm();
        if (owm != null && isNum(owm["hum"])) {
            return (owm["hum"] as Numeric).toNumber().toString() + "%";
        }
        if (Toybox has :Weather) {
            var cc = Weather.getCurrentConditions();
            if (cc != null && cc has :relativeHumidity && cc.relativeHumidity != null) {
                return (cc.relativeHumidity as Numeric).toNumber().toString() + "%";
            }
        }
        return "--%";
    }

    function getWindText(isUk as Boolean) as String {
        var unit = isUk ? "М/С" : "M/S";
        var owm = getFreshOwm();
        if (owm != null && isNum(owm["wnd"])) {
            return (owm["wnd"] as Numeric).toFloat().format("%.0f") + unit;
        }
        if (Toybox has :Weather) {
            var cc = Weather.getCurrentConditions();
            if (cc != null && cc has :windSpeed && cc.windSpeed != null) {
                return (cc.windSpeed as Numeric).toFloat().format("%.0f") + unit;
            }
        }
        return "--" + unit;
    }

    function getSolarText(stats as System.Stats) as String {
        if (stats has :solarIntensity && stats.solarIntensity != null) {
            var sol = (stats.solarIntensity as Numeric).toNumber();
            if (sol < 0) { sol = 0; }
            return sol.toString() + "%";
        }
        return "--%";
    }

    function getHeartRateNum() as Number? {
        var ai = Activity.getActivityInfo();
        if (ai != null && ai.currentHeartRate != null) {
            return ai.currentHeartRate as Number;
        }
        if (ActivityMonitor has :getHeartRateHistory) {
            var it = ActivityMonitor.getHeartRateHistory(1, true);
            var s = it.next();
            if (s != null && s.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                return s.heartRate as Number;
            }
        }
        return null;
    }

    function getHeartRateText() as String {
        var hr = getHeartRateNum();
        return (hr == null) ? "--" : hr.toString();
    }

    function getAltitudeText(settings as System.DeviceSettings) as String {
        var alt = null as Numeric?;
        var ai = Activity.getActivityInfo();
        if (ai != null && ai.altitude != null) {
            alt = ai.altitude as Numeric;
        }
        if (alt == null && Toybox has :SensorHistory && SensorHistory has :getElevationHistory) {
            var it = SensorHistory.getElevationHistory({:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST});
            var s = it.next();
            if (s != null && s.data != null) { alt = s.data as Numeric; }
        }
        if (alt == null) { return "---"; }
        var v = alt.toFloat();
        if (settings.elevationUnits == System.UNIT_STATUTE) {
            v = v * 3.28084;
        }
        return (v >= 0) ? (v + 0.5).toNumber().toString() : (v - 0.5).toNumber().toString();
    }

    function getVO2MaxText() as String {
        var prof = UserProfile.getProfile();
        if (prof != null) {
            if (prof has :vo2maxRunning && prof.vo2maxRunning != null) {
                return (prof.vo2maxRunning as Number).toString();
            }
            if (prof has :vo2maxCycling && prof.vo2maxCycling != null) {
                return (prof.vo2maxCycling as Number).toString();
            }
        }
        return "--";
    }

    function getLatestSensorNum(sym as Symbol) as Float? {
        if (Toybox has :SensorHistory) {
            if (sym == :getBodyBatteryHistory && SensorHistory has :getBodyBatteryHistory) {
                var it = SensorHistory.getBodyBatteryHistory({:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST});
                var s = it.next();
                if (s != null && s.data != null) { return (s.data as Numeric).toFloat(); }
            } else if (sym == :getStressHistory && SensorHistory has :getStressHistory) {
                var it = SensorHistory.getStressHistory({:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST});
                var s = it.next();
                if (s != null && s.data != null) { return (s.data as Numeric).toFloat(); }
            } else if (sym == :getOxygenSaturationHistory && SensorHistory has :getOxygenSaturationHistory) {
                var it = SensorHistory.getOxygenSaturationHistory({:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST});
                var s = it.next();
                if (s != null && s.data != null) { return (s.data as Numeric).toFloat(); }
            }
        }
        return null;
    }

    function getBodyBatteryText() as String {
        var v = getLatestSensorNum(:getBodyBatteryHistory);
        return (v == null) ? "--" : (v + 0.5).toNumber().toString();
    }

    function getStressText() as String {
        var v = getLatestSensorNum(:getStressHistory);
        return (v == null) ? "--" : (v + 0.5).toNumber().toString();
    }

    function getSpO2Text() as String {
        var v = getLatestSensorNum(:getOxygenSaturationHistory);
        return (v == null) ? "--%" : (v + 0.5).toNumber().toString() + "%";
    }

    function getPressureText(pressureUnit as Number) as String {
        var pa = null as Numeric?;
        if (Toybox has :SensorHistory && SensorHistory has :getPressureHistory) {
            var it = SensorHistory.getPressureHistory({:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST});
            var s = it.next();
            if (s != null && s.data != null) { pa = s.data as Numeric; }
        }
        if (pa == null) {
            var ai = Activity.getActivityInfo();
            if (ai != null && ai has :ambientPressure && ai.ambientPressure != null) {
                pa = ai.ambientPressure as Numeric;
            }
        }
        if (pa == null) { return "---"; }
        if (pressureUnit == 1) {
            return (pa * 0.00750062 + 0.5).toNumber().toString();
        }
        return (pa / 100.0 + 0.5).toNumber().toString();
    }

    function formatMoment(m as Time.Moment, is24Hour as Boolean) as String {
        var info = Gregorian.info(m, Time.FORMAT_SHORT);
        var h = info.hour as Number;
        if (!is24Hour) {
            h = h % 12;
            if (h == 0) { h = 12; }
        }
        return h.format("%02d") + ":" + (info.min as Number).format("%02d");
    }

    function getNextSunPair(settings as System.DeviceSettings, isUk as Boolean) as Array<String> {
        var srLbl = isUk ? "СХ" : "SR";
        var ssLbl = isUk ? "ЗХ" : "SS";
        var loc = null as Position.Location?;
        if (Toybox has :Weather) {
            var cc = Weather.getCurrentConditions();
            if (cc != null && cc.observationLocationPosition != null) {
                loc = cc.observationLocationPosition;
            }
        }
        if (loc == null) {
            var ai = Activity.getActivityInfo();
            if (ai != null && ai.currentLocation != null) {
                loc = ai.currentLocation;
            }
        }
        if (loc != null && Toybox has :Weather && Weather has :getSunrise && Weather has :getSunset) {
            var now = Time.now();
            var sr = Weather.getSunrise(loc, now);
            var ss = Weather.getSunset(loc, now);
            if (sr != null && sr.greaterThan(now)) {
                return [srLbl, formatMoment(sr, settings.is24Hour)];
            }
            if (ss != null && ss.greaterThan(now)) {
                return [ssLbl, formatMoment(ss, settings.is24Hour)];
            }
            var tomorrow = now.add(new Time.Duration(86400));
            var nextSr = Weather.getSunrise(loc, tomorrow);
            if (nextSr != null) {
                return [srLbl, formatMoment(nextSr, settings.is24Hour)];
            }
        }
        return [isUk ? "СОН" : "SUN", "--:--"];
    }

    function getRestingHRText() as String {
        var prof = UserProfile.getProfile();
        if (prof != null && prof has :restingHeartRate && prof.restingHeartRate != null) {
            return (prof.restingHeartRate as Number).toString();
        }
        return "--";
    }
}
