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
        scheduleWeatherBg();
        _view = new ApexRingView();
        return [_view as ApexRingView];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new ApexRingBgService()];
    }

    function onBackgroundData(data as Application.PersistableType) as Void {
        if (data instanceof Dictionary) {
            Storage.setValue("OwmData", data);
            WatchUi.requestUpdate();
        }
    }

    function onSettingsChanged() as Void {
        scheduleWeatherBg();
        if (_view != null) {
            _view.loadSettings();
        }
        WatchUi.requestUpdate();
    }

    private function scheduleWeatherBg() as Void {
        if (!(Toybox.System has :ServiceDelegate) || !(Toybox.Background has :registerForTemporalEvent)) {
            return;
        }
        var apiKey = "";
        var intervalMin = 30;
        try {
            var k = Application.Properties.getValue("OwmApiKey");
            if (k instanceof String) { apiKey = k; }
            var iv = Application.Properties.getValue("OwmInterval");
            if (iv instanceof Number && iv >= 15) { intervalMin = iv; }
        } catch (e) {}

        if (apiKey.length() >= 8) {
            try {
                Background.registerForTemporalEvent(new Time.Duration(intervalMin * 60));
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
