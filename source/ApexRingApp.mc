import Toybox.Application;
import Toybox.Application.Storage;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

(:background)
class ApexRingApp extends Application.AppBase {
    private var _view as ApexRingView?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        scheduleBgServices(false);
        _view = new ApexRingView();
        return [_view as ApexRingView];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new ApexRingBgService()];
    }

    function onBackgroundData(data as Application.PersistableType) as Void {
        if (data instanceof Dictionary) {
            var changed = false;
            var ua = data["ua"];
            if (ua instanceof String && ua.length() == 27) {
                Storage.setValue("UaAlertStr", ua);
                var uaTs = data["uaTs"];
                if (uaTs instanceof Number) {
                    Storage.setValue("UaAlertTs", uaTs);
                }
                changed = true;
            }
            var owm = data["owm"];
            if (owm instanceof Dictionary) {
                Storage.setValue("OwmData", owm);
                changed = true;
            } else if (data["ts"] instanceof Number) {
                // Backwards compatibility with direct OWM payload
                Storage.setValue("OwmData", data);
                changed = true;
            }
            if (changed) {
                WatchUi.requestUpdate();
            }
        }
    }

    function onSettingsChanged() as Void {
        scheduleBgServices(true);
        if (_view != null) {
            _view.loadSettings();
        }
        WatchUi.requestUpdate();
    }

    private function isUaAlertActive() as Boolean {
        try {
            var mode = Application.Properties.getValue("AlertMode");
            if (mode instanceof Number && mode > 0) { return true; }
            var keys = ["CenterTop", "CenterBot", "Outer1", "Outer2", "Outer3", "Outer4", "Outer5", "Outer6"];
            for (var i = 0; i < keys.size(); i++) {
                var f = Application.Properties.getValue(keys[i] as String);
                if (f instanceof Number && f == 25) { return true; }
            }
        } catch (e) {}
        return false;
    }

    private function scheduleBgServices(forceQuick as Boolean) as Void {
        if (!(Toybox.System has :ServiceDelegate) || !(Toybox.Background has :registerForTemporalEvent)) {
            return;
        }
        var uaActive = isUaAlertActive();
        Storage.setValue("UaAlertActive", uaActive);

        // Mirror optional alert API settings into Storage for SDK 3.2 background safety
        var uaToken = "";
        var uaProxy = "";
        var owmKey = "";
        var owmInterval = 30;
        try {
            var t = Application.Properties.getValue("AlertApiToken");
            if (t instanceof String) { uaToken = t; }
            var p = Application.Properties.getValue("AlertProxyUrl");
            if (p instanceof String) { uaProxy = p; }
            var k = Application.Properties.getValue("OwmApiKey");
            if (k instanceof String) { owmKey = k; }
            var iv = Application.Properties.getValue("OwmInterval");
            if (iv instanceof Number && iv >= 15) { owmInterval = iv; }
        } catch (e) {}

        Storage.setValue("UaApiToken", uaToken);
        Storage.setValue("UaProxyUrl", uaProxy);

        if (uaActive) {
            try {
                if (forceQuick) {
                    var lastEv = Background.getLastTemporalEventTime();
                    var now = Time.now();
                    if (lastEv == null || now.subtract(lastEv).value() >= 300) {
                        Background.registerForTemporalEvent(new Time.Moment(now.value() + 2));
                        return;
                    }
                }
                Background.registerForTemporalEvent(new Time.Duration(300));
            } catch (e) {}
        } else if (owmKey.length() >= 8) {
            try {
                Background.registerForTemporalEvent(new Time.Duration(owmInterval * 60));
            } catch (e) {}
        } else {
            try {
                if (Background has :deleteTemporalEvent) {
                    Background.deleteTemporalEvent();
                }
            } catch (e) {}
        }
    }
}
