import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.Position;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.Weather;

// Provides formatted strings for all 22 configurable watchface fields
// and normalized 0.0..1.0 ratios for the 2 ring gauges.
module ApexRingData {

    const MONTHS_EN = ["JAN","FEB","MAR","APR","MAY","JUNE","JULY","AUG","SEPT","OCT","NOV","DEC"];
    const DAYS_EN = ["SUN","MON","TUE","WED","THU","FRI","SAT"];
    const MONTHS_UK = ["СІЧ","ЛЮТ","БЕР","КВІТ","ТРАВ","ЧЕРВ","ЛИП","СЕРП","ВЕР","ЖОВТ","ЛИСТ","ГРУД"];
    const DAYS_UK = ["НД","ПН","ВТ","СР","ЧТ","ПТ","СБ"];

    // Returns [label, value] so center fields can style label & value distinctly,
    // while outer radial fields join them with a space.
    function getFieldPair(
        id as Number,
        act as ActivityMonitor.Info,
        stats as System.Stats,
        settings as System.DeviceSettings,
        pressureUnit as Number,
        isUk as Boolean
    ) as Array<String> {
        if (id == 0) {
            var info = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
            var m = (info.month as Number) - 1;
            var d = info.day as Number;
            var dow = (info.day_of_week as Number) - 1;
            var months = isUk ? MONTHS_UK : MONTHS_EN;
            var days = isUk ? DAYS_UK : DAYS_EN;
            var mStr = (m >= 0 && m < 12) ? (months[m] as String) : "";
            var dStr = (dow >= 0 && dow < 7) ? (days[dow] as String) : "";
            return [mStr + " " + dStr, d.toString()];
        } else if (id == 1) {
            return getWeatherHiLo(settings, isUk);
        } else if (id == 2) {
            return [isUk ? "ТЕМП" : "TEMP", getCurrentTemp(settings)];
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
        }
        return ["", ""];
    }

    function getFieldString(
        id as Number,
        act as ActivityMonitor.Info,
        stats as System.Stats,
        settings as System.DeviceSettings,
        pressureUnit as Number,
        isUk as Boolean
    ) as String {
        if (id == 21) { return ""; }
        var pair = getFieldPair(id, act, stats, settings, pressureUnit, isUk);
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

    function getWeatherHiLo(settings as System.DeviceSettings, isUk as Boolean) as Array<String> {
        var hiLbl = isUk ? "В " : "H ";
        var loLbl = isUk ? "Н " : "L ";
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
        if (Toybox has :Weather) {
            var cc = Weather.getCurrentConditions();
            if (cc != null && cc.temperature != null) {
                return convertTemp(cc.temperature as Numeric, settings).toString() + "*";
            }
        }
        return "--*";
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
