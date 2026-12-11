import Toybox.Application;
import Toybox.Application.Storage;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// Lightweight background service for Ukraine Air Raid Alerts (v2 Red/Yellow/Clear by City/Oblast UID)
// and OpenWeatherMap current weather requests.
// Annotated (:background) so only this tiny class + ApexRingApp load in the 28KB background process.
(:background)
class ApexRingBgService extends System.ServiceDelegate {

    // Token-less Garmin-compatible endpoints:
    // - Oblasts + Kyiv(31) + Sevastopol(30): Content-Type: text/plain (27 chars: R/Y/N)
    const MIRROR_OBLASTS_URL = "https://alerts-api.dan.org.ua/iot/active_air_alert_levels_by_oblast.json";
    // - Cities / hromadas (uid > 31): Content-Type: application/json (proper JSON object with "level":"R"|"Y"|"N")
    const MIRROR_CITY_BASE   = "https://alerts-api.dan.org.ua/cities/";
    // Official alerts.in.ua v2 endpoint (used if user provides a personal token)
    const OFFICIAL_UA_BASE   = "https://api.alerts.in.ua/v2/iot/active_air_raid_alerts/";

    private var _uaChar as String?;
    private var _uaTs as Number = 0;
    private var _uaErr as Number = 0;
    private var _targetOblastIdx as Number = -1;

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        // Power optimization: bail out immediately if phone Bluetooth is not connected
        var ds = System.getDeviceSettings();
        if (ds has :phoneConnected && !ds.phoneConnected) {
            Background.exit(null);
            return;
        }

        _uaChar = null;
        _uaTs = 0;
        _uaErr = 0;
        _targetOblastIdx = -1;

        var uaActive = Storage.getValue("UaAlertActive");
        if (uaActive instanceof Boolean && uaActive) {
            fetchUaAlert();
            return;
        }
        fetchOwmIfDue();
    }

    // Maps official alerts.in.ua oblast UID (3..31) to index (0..26) in the 27-char oblast string
    private function uidToOblastIndex(uid as Number) as Number {
        if (uid == 29) { return 0; }  // AR Crimea
        if (uid == 8)  { return 1; }  // Volyn
        if (uid == 4)  { return 2; }  // Vinnytsia
        if (uid == 9)  { return 3; }  // Dnipropetrovsk
        if (uid == 28) { return 4; }  // Donetsk
        if (uid == 10) { return 5; }  // Zhytomyr
        if (uid == 11) { return 6; }  // Zakarpattia
        if (uid == 12) { return 7; }  // Zaporizhzhia
        if (uid == 13) { return 8; }  // Ivano-Frankivsk
        if (uid == 31) { return 9; }  // Kyiv City
        if (uid == 14) { return 10; } // Kyiv Oblast
        if (uid == 15) { return 11; } // Kirovohrad
        if (uid == 16) { return 12; } // Luhansk
        if (uid == 27) { return 13; } // Lviv
        if (uid == 17) { return 14; } // Mykolaiv
        if (uid == 18) { return 15; } // Odesa
        if (uid == 19) { return 16; } // Poltava
        if (uid == 5)  { return 17; } // Rivne
        if (uid == 30) { return 18; } // Sevastopol City
        if (uid == 20) { return 19; } // Sumy
        if (uid == 21) { return 20; } // Ternopil
        if (uid == 22) { return 21; } // Kharkiv
        if (uid == 23) { return 22; } // Kherson
        if (uid == 3)  { return 23; } // Khmelnytskyi
        if (uid == 24) { return 24; } // Cherkasy
        if (uid == 26) { return 25; } // Chernivtsi
        if (uid == 25) { return 26; } // Chernihiv
        return -1;
    }

    private function fetchUaAlert() as Void {
        var uidVal = Storage.getValue("UaLocationUid");
        var uid = (uidVal instanceof Number && uidVal > 0) ? uidVal : 31;

        var customUrl = Storage.getValue("UaProxyUrl");
        var token = Storage.getValue("UaApiToken");

        var url = "";
        var params = null as Dictionary<Object, Object>?;
        var respType = Communications.HTTP_RESPONSE_CONTENT_TYPE_TEXT_PLAIN;

        if (customUrl instanceof String && customUrl.length() > 8) {
            // User custom proxy (e.g. Cloudflare Worker returning text/plain)
            url = customUrl;
            if (token instanceof String && token.length() > 0) {
                params = { "token" => token } as Dictionary<Object, Object>;
            }
        } else if (token instanceof String && token.length() > 0) {
            // Direct alerts.in.ua v2 with personal token
            url = OFFICIAL_UA_BASE + uid.toString() + ".json";
            params = { "token" => token } as Dictionary<Object, Object>;
        } else {
            // Token-less mirror with strict Garmin Connect Mobile Content-Type compliance!
            var oblastIdx = uidToOblastIndex(uid);
            if (oblastIdx >= 0) {
                _targetOblastIdx = oblastIdx;
                url = MIRROR_OBLASTS_URL;
                respType = Communications.HTTP_RESPONSE_CONTENT_TYPE_TEXT_PLAIN;
            } else {
                url = MIRROR_CITY_BASE + uid.toString();
                respType = Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON;
            }
        }

        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => respType
        };
        Communications.makeWebRequest(url, params, options, method(:onReceiveUa));
    }

    function onReceiveUa(responseCode as Number, data as Dictionary or String or Null) as Void {
        if (responseCode == 200 && data != null) {
            var ch = null as String?;
            if (data instanceof Dictionary) {
                // JSON object from /cities/{uid}: { "active": bool, "level": "R"|"Y"|"N" }
                var lvl = data["level"];
                if (lvl instanceof String && lvl.length() >= 1) {
                    ch = extractSingleAlertChar(lvl);
                } else {
                    var act = data["active"];
                    if (act instanceof Boolean) {
                        ch = act ? "R" : "N";
                    }
                }
            } else if (data instanceof String) {
                if (_targetOblastIdx >= 0) {
                    ch = extractCharAtIndex(data, _targetOblastIdx);
                } else {
                    ch = extractSingleAlertChar(data);
                }
            }

            if (ch != null) {
                _uaChar = ch;
                _uaTs = Time.now().value();
                _uaErr = 0;
            } else {
                _uaErr = -2;
            }
        } else {
            _uaErr = responseCode;
        }
        fetchOwmIfDue();
    }

    private function extractCharAtIndex(raw as String, idx as Number) as String? {
        var chars = raw.toCharArray();
        var pos = 0;
        for (var i = 0; i < chars.size(); i++) {
            var c = chars[i];
            if (c == 'R' || c == 'A' || c == 'Y' || c == 'P' || c == 'N') {
                if (pos == idx) {
                    return c.toString();
                }
                pos++;
            }
        }
        return null;
    }

    private function extractSingleAlertChar(raw as String) as String? {
        var chars = raw.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var c = chars[i];
            if (c == 'R' || c == 'A' || c == 'Y' || c == 'P' || c == 'N') {
                return c.toString();
            }
        }
        return null;
    }

    private function fetchOwmIfDue() as Void {
        var apiKey = "";
        var intervalMin = 30;
        try {
            var v = Application.Properties.getValue("OwmApiKey");
            if (v instanceof String) { apiKey = v; }
            var iv = Application.Properties.getValue("OwmInterval");
            if (iv instanceof Number && iv >= 15) { intervalMin = iv; }
        } catch (e) {}

        if (apiKey.length() < 8) {
            finishBg(null);
            return;
        }

        // Skip OWM if fresh enough (important when running every 5 min for UA alerts)
        var oldOwm = Storage.getValue("OwmData");
        if (oldOwm instanceof Dictionary) {
            var oldTs = oldOwm["ts"];
            if (oldTs instanceof Number) {
                if ((Time.now().value() - oldTs) < (intervalMin * 60 - 30)) {
                    finishBg(null);
                    return;
                }
            }
        }

        var lat = Storage.getValue("OwmLat");
        var lon = Storage.getValue("OwmLon");
        if (!(lat instanceof Float || lat instanceof Double || lat instanceof Number) ||
            !(lon instanceof Float || lon instanceof Double || lon instanceof Number)) {
            finishBg(null);
            return;
        }

        var url = "https://api.openweathermap.org/data/2.5/weather";
        var params = {
            "lat" => lat.toString(),
            "lon" => lon.toString(),
            "appid" => apiKey,
            "units" => "metric"
        };
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };

        Communications.makeWebRequest(url, params, options, method(:onReceiveOwm));
    }

    private function isNum(v as Object?) as Boolean {
        return (v instanceof Number || v instanceof Float || v instanceof Double);
    }

    function onReceiveOwm(responseCode as Number, data as Dictionary or String or Null) as Void {
        var res = null as Dictionary<String, Numeric>?;
        if (responseCode == 200 && data instanceof Dictionary) {
            res = {} as Dictionary<String, Numeric>;
            var main = data["main"];
            if (main instanceof Dictionary) {
                if (isNum(main["temp"])) { res["t"] = (main["temp"] as Numeric).toFloat(); }
                if (isNum(main["temp_max"])) { res["hi"] = (main["temp_max"] as Numeric).toFloat(); }
                if (isNum(main["temp_min"])) { res["lo"] = (main["temp_min"] as Numeric).toFloat(); }
                if (isNum(main["humidity"])) { res["hum"] = (main["humidity"] as Numeric).toNumber(); }
            }
            var weather = data["weather"];
            if (weather instanceof Array && weather.size() > 0) {
                var w0 = weather[0];
                if (w0 instanceof Dictionary && isNum(w0["id"])) {
                    res["cid"] = (w0["id"] as Numeric).toNumber();
                }
            }
            var wind = data["wind"];
            if (wind instanceof Dictionary && isNum(wind["speed"])) {
                res["wnd"] = (wind["speed"] as Numeric).toFloat();
            }
            res["ts"] = Time.now().value();
        }
        finishBg(res);
    }

    private function finishBg(owmRes as Dictionary<String, Numeric>?) as Void {
        var payload = {} as Dictionary<Application.PropertyKeyType, Application.PropertyValueType>;
        if (_uaChar != null) {
            payload["uaChar"] = _uaChar as String;
            payload["uaTs"] = _uaTs;
            payload["uaErr"] = 0;
        } else if (_uaErr != 0) {
            payload["uaErr"] = _uaErr;
        }
        if (owmRes != null) {
            payload["owm"] = owmRes;
        }
        if (payload.size() > 0) {
            Background.exit(payload);
        } else {
            Background.exit(null);
        }
    }
}
