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

    // Free token-less v2 levels mirror (returns "R" Red, "Y" Yellow, "P" Partial, "N" Clear — 3 bytes!)
    const DEFAULT_UA_BASE  = "https://alerts-api.dan.org.ua/iot/active_air_alert_levels/";
    // Official alerts.in.ua v2 endpoint (used automatically if user provides a personal token)
    const OFFICIAL_UA_BASE = "https://api.alerts.in.ua/v2/iot/active_air_raid_alerts/";

    private var _uaChar as String?;
    private var _uaTs as Number = 0;

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        _uaChar = null;
        _uaTs = 0;

        var uaActive = Storage.getValue("UaAlertActive");
        if (uaActive instanceof Boolean && uaActive) {
            fetchUaAlert();
            return;
        }
        fetchOwmIfDue();
    }

    private function fetchUaAlert() as Void {
        var uidVal = Storage.getValue("UaLocationUid");
        var uid = (uidVal instanceof Number && uidVal > 0) ? uidVal : 31;

        var customUrl = Storage.getValue("UaProxyUrl");
        var token = Storage.getValue("UaApiToken");

        var url = DEFAULT_UA_BASE + uid.toString() + ".json";
        var params = null as Dictionary<Object, Object>?;

        if (customUrl instanceof String && customUrl.length() > 8) {
            url = customUrl;
            if (token instanceof String && token.length() > 0) {
                params = { "token" => token } as Dictionary<Object, Object>;
            }
        } else if (token instanceof String && token.length() > 0) {
            url = OFFICIAL_UA_BASE + uid.toString() + ".json";
            params = { "token" => token } as Dictionary<Object, Object>;
        }

        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_TEXT_PLAIN
        };
        Communications.makeWebRequest(url, params, options, method(:onReceiveUa));
    }

    function onReceiveUa(responseCode as Number, data as Dictionary or String or Null) as Void {
        if (responseCode == 200 && data instanceof String) {
            var ch = extractSingleAlertChar(data);
            if (ch != null) {
                _uaChar = ch;
                _uaTs = Time.now().value();
            }
        }
        fetchOwmIfDue();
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
