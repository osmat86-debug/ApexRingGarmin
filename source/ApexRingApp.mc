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
            var uiChanged = false;
            var cacheChanged = false;
            var uaChar = data["uaChar"];
            if (uaChar instanceof String && uaChar.length() >= 1) {
                var prevChar = Storage.getValue("UaAlertChar");
                var prevErr = Storage.getValue("UaAlertErr");
                if (!(prevChar instanceof String) || !prevChar.equals(uaChar)) {
                    Storage.setValue("UaAlertChar", uaChar);
                    uiChanged = true;
                    cacheChanged = true;
                }
                if (prevErr instanceof Number && prevErr != 0) {
                    Storage.setValue("UaAlertErr", 0);
                    uiChanged = true;
                    cacheChanged = true;
                }
                // Throttle timestamp Flash writes to once per 30 min (cuts Flash writes by 6x)
                var uaTs = data["uaTs"];
                if (uaTs instanceof Number) {
                    var prevTs = Storage.getValue("UaAlertTs");
                    if (uiChanged || !(prevTs instanceof Number) || (uaTs - prevTs) >= 1800) {
                        Storage.setValue("UaAlertTs", uaTs);
                        cacheChanged = true;
                    }
                }
            } else {
                var uaErr = data["uaErr"];
                if (uaErr instanceof Number && uaErr != 0) {
                    var prevErr = Storage.getValue("UaAlertErr");
                    if (!(prevErr instanceof Number) || prevErr != uaErr) {
                        Storage.setValue("UaAlertErr", uaErr);
                        uiChanged = true;
                        cacheChanged = true;
                    }
                }
            }
            var owm = data["owm"];
            if (owm instanceof Dictionary) {
                Storage.setValue("OwmData", owm);
                uiChanged = true;
                cacheChanged = true;
            } else if (data["ts"] instanceof Number) {
                Storage.setValue("OwmData", data);
                uiChanged = true;
                cacheChanged = true;
            }
            // Ensure repeating 5-min schedule continues after a one-shot quick fetch
            if (isUaAlertActive() && (Toybox.Background has :registerForTemporalEvent)) {
                try {
                    Background.registerForTemporalEvent(new Time.Duration(300));
                } catch (e) {}
            }
            if (cacheChanged && _view != null) {
                _view.invalidateDataCache();
            }
            if (uiChanged) {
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

    private function resolveLocationUid() as Number {
        var uid = 31; // Default: Kyiv City
        try {
            var custom = Application.Properties.getValue("AlertCustomUid");
            if (custom instanceof String && custom.length() > 0) {
                var parsed = custom.toNumber();
                if (parsed != null && parsed > 0) {
                    return parsed;
                }
            }
            var reg = Application.Properties.getValue("AlertRegion");
            if (reg instanceof Number && reg > 0) {
                uid = reg;
            }
        } catch (e) {}
        return uid;
    }

    private function scheduleBgServices(forceQuick as Boolean) as Void {
        if (!(Toybox.System has :ServiceDelegate) || !(Toybox.Background has :registerForTemporalEvent)) {
            return;
        }
        var uaActive = isUaAlertActive();
        Storage.setValue("UaAlertActive", uaActive);

        var newUid = resolveLocationUid();
        var oldUid = Storage.getValue("UaLocationUid");
        if (!(oldUid instanceof Number) || oldUid != newUid) {
            Storage.setValue("UaLocationUid", newUid);
            // Clear cached alert status from previous city/region
            Storage.deleteValue("UaAlertChar");
        }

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
