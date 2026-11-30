import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ApexRingApp extends Application.AppBase {
    private var _view as ApexRingView?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        _view = new ApexRingView();
        return [_view as ApexRingView];
    }

    function onSettingsChanged() as Void {
        if (_view != null) {
            _view.loadSettings();
        }
        WatchUi.requestUpdate();
    }
}
