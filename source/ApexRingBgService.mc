import Toybox.Application;
import Toybox.Application.Storage;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// Lightweight background service for OpenWeatherMap current weather requests.
// Annotated (:background) so only this tiny class + ApexRingApp load in the 28KB background process.
(:background)
class ApexRingBgService extends System.ServiceDelegate {

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        var apiKey = "";
        try {
            var v = Application.Properties.getValue("OwmApiKey");
            if (v instanceof String) { apiKey = v; }
        } catch (e) {}

        if (apiKey.length() < 8) {
            Background.exit(null);
            return;
        }

        var lat = Storage.getValue("OwmLat");
        var lon = Storage.getValue("OwmLon");
        if (!(lat instanceof Float || lat instanceof Double || lat instanceof Number) ||
            !(lon instanceof Float || lon instanceof Double || lon instanceof Number)) {
            Background.exit(null);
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

        Communications.makeWebRequest(url, params, options, method(:onReceive));
    }

    private function isNum(v as Object?) as Boolean {
        return (v instanceof Number || v instanceof Float || v instanceof Double);
    }

    function onReceive(responseCode as Number, data as Dictionary or String or Null) as Void {
        if (responseCode == 200 && data instanceof Dictionary) {
            var res = {} as Dictionary<String, Numeric>;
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
            Background.exit(res);
            return;
        }
        Background.exit(null);
    }
}
