import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// ApexRing — Customizable radial bezel Garmin Watchface (v1.4.0)
// - Outward-pointing triangle indicator strictly centered on the active progress bar segment
// - Conditional gradient palettes (Red->Green, Green->Red, Red->Purple->Green, Rainbow)
// - Strictly equal font heights for descriptions & metrics with Thin/Normal label weight
// - Separate colors for labels vs values (ring & center) and all decoupled elements
class ApexRingView extends WatchUi.WatchFace {

    // Cached screen geometry (computed once in onLayout)
    private var _w as Number = 280;
    private var _h as Number = 280;
    private var _cx as Number = 140;
    private var _cy as Number = 140;
    private var _r as Float = 140.0;
    private var _rText as Float = 123.0;
    private var _rRing as Number = 103;
    private var _ringPen as Number = 3;
    private var _triGap as Number = 4;
    private var _tickPolys as Array<Array<Graphics.Point2D> >?;

    // Cached center vector fonts (strictly identical height!)
    private var _vCenterThin as Graphics.VectorFont?;
    private var _vCenterNorm as Graphics.VectorFont?;
    private var _vCenterBold as Graphics.VectorFont?;

    private var _awake as Boolean = true;
    private var _curved as ApexRingCurvedText;

    // General options
    private var _colorTheme as Number = 0; // 0=Custom, 1..6=Presets
    private var _dialLang as Number = 0;   // 0=Auto, 1=EN, 2=UK
    private var _dateFormat as Number = 0; // 0..5 date formats
    private var _leadingZero as Boolean = true;
    private var _pressureUnit as Number = 0;
    private var _descWeight as Number = 0; // 0=Thin, 1=Normal
    private var _valWeight as Number = 1;  // 0=Normal, 1=Bold, 2=ExtraBold

    // Clock & bezel colors
    private var _minuteStyle as Number = 0; // 0=Outlined, 1=Solid Filled
    private var _bgColor as Number = 0x000000;
    private var _hourColor as Number = 0xFFFFFF;
    private var _minuteColor as Number = 0xFF0000;
    private var _tickColor as Number = 0xFF0000;

    // Separate label & value colors
    private var _ringLabelColor as Number = 0xAAAAAA;
    private var _ringValueColor as Number = 0xFFFFFF;
    private var _centerTopLabelColor as Number = 0xAAAAAA;
    private var _centerTopValueColor as Number = 0xFFFFFF;
    private var _centerBotLabelColor as Number = 0xAAAAAA;
    private var _centerBotValueColor as Number = 0xFFFFFF;

    // Progress bars (negative color values = gradient modes)
    private var _gauge1 as Number = 0;
    private var _topBarSegs as Number = 5;
    private var _topBarStyle as Number = 1;
    private var _gauge1Color as Number = 0xAAFF55;

    private var _gauge2 as Number = 1;
    private var _botBarSegs as Number = 5;
    private var _botBarStyle as Number = 1;
    private var _gauge2Color as Number = 0x00AAFF;
    private var _dimRingColor as Number = 0x555555;

    // Data slots
    private var _centerTop as Number = 8;
    private var _centerBot as Number = 7;
    private var _outerSlots as Array<Number> = [0, 1, 3, 4, 5, 6];

    // Ukraine Air Raid Alert display options (Red / Yellow / Clear)
    private var _alertMode as Number = 0;       // 0=Off, 1=Ticks, 2=Minutes, 3=Ticks+Minutes, 4=Field Only
    private var _alertClearStyle as Number = 0; // 0=Green on Clear, 1=Theme Color on Clear
    private var _alertPreview as Number = 0;    // 0=Live, 1=Red, 2=Yellow, 3=Clear

    // Power-optimization caches (avoid querying slow sensors every 1Hz frame)
    private var _hasOwmKey as Boolean = false;
    private var _hasLiveHr as Boolean = false;
    private var _lastSlowMin as Number = -1;
    private var _cachedOuterPairs as Array<Array<String> >?;
    private var _cachedCenterTop as Array<String>?;
    private var _cachedCenterBot as Array<String>?;
    private var _cachedG1 as Float = -1.0;
    private var _cachedG2 as Float = -1.0;

    // 6 bezel tick angles (degrees: 90=12h, 30=2h, 330=4h, 270=6h, 210=8h, 150=10h)
    private const TICK_ANGLES = [90, 30, 330, 270, 210, 150];

    // 6 outer curved text sector definitions: [centerDeg, clockwise(1/0)]
    private const SECTOR_CFG = [
        [120, 1], // Top-Left (10-12h)
        [60,  1], // Top-Right (12-2h)
        [0,   1], // Right (2-4h)
        [300, 0], // Bottom-Right (4-6h) - upright CCW
        [240, 0], // Bottom-Left (6-8h)  - upright CCW
        [180, 1]  // Left (8-10h)
    ];

    // MIP-clean 64-color-friendly gradient palettes
    private const GRAD_RED_GREEN = [0xFF0000, 0xFF5500, 0xFFAA00, 0xFFFF00, 0xAAFF55, 0x00FF00];
    private const GRAD_GREEN_RED = [0x00FF00, 0xAAFF55, 0xFFFF00, 0xFFAA00, 0xFF5500, 0xFF0000];
    private const GRAD_RED_PURPLE_GREEN = [0xFF0000, 0xFF0055, 0xAA00FF, 0x5555FF, 0x00AAFF, 0x00FF00];
    private const GRAD_RAINBOW = [0xFF0000, 0xFF5500, 0xFFFF00, 0x00FF00, 0x00AAFF, 0xAA00FF];

    function initialize() {
        WatchFace.initialize();
        _curved = new ApexRingCurvedText();
        loadSettings();
    }

    function loadSettings() as Void {
        _colorTheme = getPropNum("ColorTheme", 0);
        _dialLang = getPropNum("DialLang", 0);
        _dateFormat = getPropNum("DateFormat", 0);
        _leadingZero = getPropBool("LeadingZero", true);
        _pressureUnit = getPropNum("PressureUnit", 0);
        _descWeight = getPropNum("DescWeight", 0);
        _valWeight = getPropNum("ValWeight", 1);
        _minuteStyle = getPropNum("MinuteStyle", 0);

        _bgColor = getPropNum("BgColor", 0x000000);
        _hourColor = getPropNum("HourColor", 0xFFFFFF);
        _minuteColor = getPropNum("MinuteColor", 0xFF0000);
        _tickColor = getPropNum("TickColor", 0xFF0000);

        _ringLabelColor = getPropNum("RingLabelColor", 0xAAAAAA);
        _ringValueColor = getPropNum("RingValueColor", 0xFFFFFF);
        _centerTopLabelColor = getPropNum("CenterTopLabelColor", 0xAAAAAA);
        _centerTopValueColor = getPropNum("CenterTopValueColor", 0xFFFFFF);
        _centerBotLabelColor = getPropNum("CenterBotLabelColor", 0xAAAAAA);
        _centerBotValueColor = getPropNum("CenterBotValueColor", 0xFFFFFF);

        _gauge1 = getPropNum("Gauge1", 0);
        _topBarSegs = clampSegs(getPropNum("TopBarSegs", 5));
        _topBarStyle = getPropNum("TopBarStyle", 1);
        _gauge1Color = getPropNum("Gauge1Color", 0xAAFF55);

        _gauge2 = getPropNum("Gauge2", 1);
        _botBarSegs = clampSegs(getPropNum("BotBarSegs", 5));
        _botBarStyle = getPropNum("BotBarStyle", 1);
        _gauge2Color = getPropNum("Gauge2Color", 0x00AAFF);
        _dimRingColor = getPropNum("DimRingColor", 0x555555);

        if (_colorTheme > 0) {
            applyColorTheme(_colorTheme);
        }

        var fallbackFg = (_bgColor == 0xFFFFFF) ? 0x000000 : 0xFFFFFF;
        if (_hourColor == _bgColor) { _hourColor = fallbackFg; }
        if (_minuteColor == _bgColor) { _minuteColor = 0xFF0000; }
        if (_ringLabelColor == _bgColor) { _ringLabelColor = fallbackFg; }
        if (_ringValueColor == _bgColor) { _ringValueColor = fallbackFg; }
        if (_centerTopLabelColor == _bgColor) { _centerTopLabelColor = fallbackFg; }
        if (_centerTopValueColor == _bgColor) { _centerTopValueColor = fallbackFg; }
        if (_centerBotLabelColor == _bgColor) { _centerBotLabelColor = fallbackFg; }
        if (_centerBotValueColor == _bgColor) { _centerBotValueColor = fallbackFg; }

        _centerTop = getPropNum("CenterTop", 8);
        _centerBot = getPropNum("CenterBot", 7);
        _outerSlots = [
            getPropNum("Outer1", 0),
            getPropNum("Outer2", 1),
            getPropNum("Outer3", 3),
            getPropNum("Outer4", 4),
            getPropNum("Outer5", 5),
            getPropNum("Outer6", 6)
        ] as Array<Number>;

        _alertMode = getPropNum("AlertMode", 0);
        _alertClearStyle = getPropNum("AlertClearStyle", 0);
        _alertPreview = getPropNum("AlertPreview", 0);

        _hasOwmKey = false;
        try {
            var key = Application.Properties.getValue("OwmApiKey");
            if (key instanceof String && key.length() >= 8) {
                _hasOwmKey = true;
            }
        } catch (e) {}

        _hasLiveHr = (_centerTop == 4 || _centerBot == 4 || _gauge1 == 1 || _gauge2 == 1);
        for (var j = 0; j < 6; j++) {
            if ((_outerSlots[j] as Number) == 4) { _hasLiveHr = true; }
        }
        invalidateDataCache();
    }

    function invalidateDataCache() as Void {
        ApexRingData.invalidateCache();
        _lastSlowMin = -1;
    }

    // 6 curated color themes (used when ColorTheme > 0)
    private function applyColorTheme(t as Number) as Void {
        if (t == 1) {
            // 1. Classic Red
            _bgColor = 0x000000; _hourColor = 0xFFFFFF; _minuteColor = 0xFF0000; _tickColor = 0xFF0000;
            _ringLabelColor = 0xAAAAAA; _ringValueColor = 0xFFFFFF;
            _centerTopLabelColor = 0xAAAAAA; _centerTopValueColor = 0xFFFFFF;
            _centerBotLabelColor = 0xAAAAAA; _centerBotValueColor = 0xFFFFFF;
            _gauge1Color = 0xAAFF55; _gauge2Color = 0x00AAFF; _dimRingColor = 0x555555;
        } else if (t == 2) {
            // 2. Tactical Green
            _bgColor = 0x000000; _hourColor = 0xFFFFFF; _minuteColor = 0x55FF55; _tickColor = 0x55FF55;
            _ringLabelColor = 0xAAAAAA; _ringValueColor = 0xFFFFFF;
            _centerTopLabelColor = 0xAAFF55; _centerTopValueColor = 0xFFFFFF;
            _centerBotLabelColor = 0xAAAAAA; _centerBotValueColor = 0xAAFF55;
            _gauge1Color = -1; _gauge2Color = 0x00AAFF; _dimRingColor = 0x555555;
        } else if (t == 3) {
            // 3. Cyber Neon
            _bgColor = 0x000000; _hourColor = 0x00AAFF; _minuteColor = 0xFF55AA; _tickColor = 0xAA55FF;
            _ringLabelColor = 0xAAAAAA; _ringValueColor = 0x00FFFF;
            _centerTopLabelColor = 0xFF55AA; _centerTopValueColor = 0xFFFFFF;
            _centerBotLabelColor = 0xAAAAAA; _centerBotValueColor = 0x00FFFF;
            _gauge1Color = -3; _gauge2Color = 0x00FFFF; _dimRingColor = 0x555555;
        } else if (t == 4) {
            // 4. Ocean Blue
            _bgColor = 0x000055; _hourColor = 0xFFFFFF; _minuteColor = 0x00AAFF; _tickColor = 0x00FFFF;
            _ringLabelColor = 0xAAAAAA; _ringValueColor = 0xFFFFFF;
            _centerTopLabelColor = 0x00FFFF; _centerTopValueColor = 0xFFFFFF;
            _centerBotLabelColor = 0xAAAAAA; _centerBotValueColor = 0xFFFF00;
            _gauge1Color = 0x00FFFF; _gauge2Color = 0xFFFF00; _dimRingColor = 0x555555;
        } else if (t == 5) {
            // 5. Amber Fire
            _bgColor = 0x000000; _hourColor = 0xFFFF00; _minuteColor = 0xFF5500; _tickColor = 0xFF0000;
            _ringLabelColor = 0xAAAAAA; _ringValueColor = 0xFFFF00;
            _centerTopLabelColor = 0xFF5500; _centerTopValueColor = 0xFFFF00;
            _centerBotLabelColor = 0xAAAAAA; _centerBotValueColor = 0xFF5500;
            _gauge1Color = -1; _gauge2Color = 0xFF5500; _dimRingColor = 0x555555;
        } else if (t == 6) {
            // 6. Light Day
            _bgColor = 0xFFFFFF; _hourColor = 0x000000; _minuteColor = 0xFF0000; _tickColor = 0xFF0000;
            _ringLabelColor = 0x555555; _ringValueColor = 0x000000;
            _centerTopLabelColor = 0x555555; _centerTopValueColor = 0x000000;
            _centerBotLabelColor = 0x555555; _centerBotValueColor = 0x000000;
            _gauge1Color = 0x00AA00; _gauge2Color = 0x0055FF; _dimRingColor = 0xAAAAAA;
        }
    }

    private function clampSegs(n as Number) as Number {
        if (n < 3) { return 3; }
        if (n > 12) { return 12; }
        return n;
    }

    private function isUkrainian(settings as System.DeviceSettings) as Boolean {
        if (_dialLang == 2) { return true; }
        if (_dialLang == 1) { return false; }
        if (settings has :systemLanguage && System has :LANGUAGE_UKR) {
            return settings.systemLanguage == System.LANGUAGE_UKR;
        }
        return false;
    }

    private function getPropNum(key as String, fallback as Number) as Number {
        try {
            var v = Application.Properties.getValue(key);
            if (v instanceof Number) { return v; }
        } catch (e) {}
        return fallback;
    }

    private function getPropBool(key as String, fallback as Boolean) as Boolean {
        try {
            var v = Application.Properties.getValue(key);
            if (v instanceof Boolean) { return v; }
        } catch (e) {}
        return fallback;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2;
        _cy = _h / 2;
        _r = ((_w < _h) ? _w : _h) / 2.0;
        _rText = _r * 0.915;
        _rRing = (_r * 0.790 + 0.5).toNumber();
        _ringPen = ((_r * 0.025) + 0.5).toNumber();
        if (_ringPen < 2) { _ringPen = 2; }
        _triGap = ((_r * 0.032) + 0.5).toNumber();
        if (_triGap < 3) { _triGap = 3; }

        // Precompute the 6 radial bezel tick polygons once
        var r0 = _r * 0.865;
        var r1 = _r * 0.995;
        var halfW = _r * 0.017;
        if (halfW < 1.5) { halfW = 1.5; }
        var nTicks = TICK_ANGLES.size();
        var polys = new Array<Array<Graphics.Point2D> >[nTicks];
        for (var i = 0; i < nTicks; i++) {
            var rad = (TICK_ANGLES[i] as Number) * Math.PI / 180.0;
            var c = Math.cos(rad);
            var s = Math.sin(rad);
            var px = s * halfW;
            var py = c * halfW;
            var x0 = _cx + r0 * c;
            var y0 = _cy - r0 * s;
            var x1 = _cx + r1 * c;
            var y1 = _cy - r1 * s;
            polys[i] = [
                [(x0 - px + 0.5).toNumber(), (y0 - py + 0.5).toNumber()],
                [(x0 + px + 0.5).toNumber(), (y0 + py + 0.5).toNumber()],
                [(x1 + px + 0.5).toNumber(), (y1 + py + 0.5).toNumber()],
                [(x1 - px + 0.5).toNumber(), (y1 - py + 0.5).toNumber()]
            ] as Array<Graphics.Point2D>;
        }
        _tickPolys = polys;

        // Init curved & center vector fonts with STRICTLY IDENTICAL height across ALL fields
        _curved.initFont(_w);
        _vCenterThin = null;
        _vCenterNorm = null;
        _vCenterBold = null;
        if (Graphics has :getVectorFont) {
            var szC = ((_w * 0.046) + 0.5).toNumber();
            if (szC < 13) { szC = 13; }
            try {
                _vCenterThin = Graphics.getVectorFont({
                    :face => ["RobotoCondensedLight", "RobotoLight", "RobotoCondensedRegular", "RobotoRegular"],
                    :size => szC
                });
                _vCenterNorm = Graphics.getVectorFont({
                    :face => ["RobotoCondensedRegular", "RobotoRegular", "Swiss721Regular"],
                    :size => szC
                });
                _vCenterBold = Graphics.getVectorFont({
                    :face => ["RobotoCondensedBold", "RobotoBold", "BionicBold"],
                    :size => szC
                });
                if (_vCenterThin == null) { _vCenterThin = _vCenterNorm; }
                if (_vCenterNorm == null) { _vCenterNorm = _vCenterThin; }
                if (_vCenterBold == null) { _vCenterBold = _vCenterNorm; }
            } catch (e) {
                _vCenterThin = null;
                _vCenterNorm = null;
                _vCenterBold = null;
            }
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        // Enable anti-aliasing only on high-res AMOLED screens (>= 360px); saves CPU on 64-color MIP watches
        if (_w >= 360 && dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        var settings = System.getDeviceSettings();
        var clock = System.getClockTime();
        var hour = clock.hour;
        if (!settings.is24Hour) {
            hour = hour % 12;
            if (hour == 0) { hour = 12; }
        }
        var min = clock.min;

        var uaState = ApexRingData.getUaAlertState(_alertPreview);
        var tickCol = (_alertMode == 1 || _alertMode == 3)
            ? ApexRingData.getUaAlertColor(uaState, _alertClearStyle, _tickColor)
            : _tickColor;
        var minCol = (_alertMode == 2 || _alertMode == 3)
            ? ApexRingData.getUaAlertColor(uaState, _alertClearStyle, _minuteColor)
            : _minuteColor;

        // AMOLED Burn-In Safe Always-On Display
        if (!_awake && settings has :requiresBurnInProtection && settings.requiresBurnInProtection) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
            dc.clear();
            var shift = (min % 5) - 2;
            var aodHrCol = (_hourColor == 0x000000) ? Graphics.COLOR_WHITE : _hourColor;
            var aodMinCol = (minCol == 0x000000) ? Graphics.COLOR_RED : minCol;
            drawTimeDigits(dc, hour, min, _cx + shift, _cy + shift, aodHrCol, aodMinCol, Graphics.COLOR_BLACK, true);
            return;
        }

        dc.setColor(_hourColor, _bgColor);
        dc.clear();

        // Refresh slow sensor/weather/date metrics at most once per minute (or on settings/bg change);
        // on intermediate 1Hz high-power frames only refresh live Heart Rate if configured.
        var curMin = clock.hour * 60 + min;
        var needFull = (curMin != _lastSlowMin || _cachedOuterPairs == null);
        if (needFull || _hasLiveHr) {
            var act = ActivityMonitor.getInfo();
            var stats = System.getSystemStats();
            var isUk = isUkrainian(settings);
            if (needFull) {
                ApexRingData.updateSavedLocation(_hasOwmKey);
                var pairs = new Array<Array<String> >[6];
                for (var i = 0; i < 6; i++) {
                    var fId = _outerSlots[i] as Number;
                    if (fId == 21) {
                        pairs[i] = ["", ""];
                    } else if (fId == 25) {
                        pairs[i] = ApexRingData.getUaAlertPair(uaState, isUk);
                    } else {
                        pairs[i] = ApexRingData.getFieldPair(fId, act, stats, settings, _pressureUnit, isUk, _dateFormat);
                    }
                }
                _cachedOuterPairs = pairs;
                _cachedG1 = ApexRingData.getGaugeRatio(_gauge1, act, stats);
                _cachedG2 = ApexRingData.getGaugeRatio(_gauge2, act, stats);
                if (_centerTop == 21) {
                    _cachedCenterTop = ["", ""];
                } else if (_centerTop == 25) {
                    _cachedCenterTop = ApexRingData.getUaAlertPair(uaState, isUk);
                } else {
                    _cachedCenterTop = ApexRingData.getFieldPair(_centerTop, act, stats, settings, _pressureUnit, isUk, _dateFormat);
                }
                if (_centerBot == 21) {
                    _cachedCenterBot = ["", ""];
                } else if (_centerBot == 25) {
                    _cachedCenterBot = ApexRingData.getUaAlertPair(uaState, isUk);
                } else {
                    _cachedCenterBot = ApexRingData.getFieldPair(_centerBot, act, stats, settings, _pressureUnit, isUk, _dateFormat);
                }
                _lastSlowMin = curMin;
            } else {
                var pairs = _cachedOuterPairs as Array<Array<String> >;
                for (var i = 0; i < 6; i++) {
                    if ((_outerSlots[i] as Number) == 4) {
                        pairs[i] = ApexRingData.getFieldPair(4, act, stats, settings, _pressureUnit, isUk, _dateFormat);
                    }
                }
                if (_gauge1 == 1) { _cachedG1 = ApexRingData.getGaugeRatio(1, act, stats); }
                if (_gauge2 == 1) { _cachedG2 = ApexRingData.getGaugeRatio(1, act, stats); }
                if (_centerTop == 4) {
                    _cachedCenterTop = ApexRingData.getFieldPair(4, act, stats, settings, _pressureUnit, isUk, _dateFormat);
                }
                if (_centerBot == 4) {
                    _cachedCenterBot = ApexRingData.getFieldPair(4, act, stats, settings, _pressureUnit, isUk, _dateFormat);
                }
            }
        }

        // 1. Six precomputed polygon radial bezel ticks
        if (_tickPolys != null) {
            dc.setColor(tickCol, Graphics.COLOR_TRANSPARENT);
            var polys = _tickPolys as Array<Array<Graphics.Point2D> >;
            for (var t = 0; t < polys.size(); t++) {
                dc.fillPolygon(polys[t]);
            }
        }

        // 2. Six outer curved text fields (separate label/value colors & weights)
        var outerPairs = _cachedOuterPairs as Array<Array<String> >;
        for (var i = 0; i < 6; i++) {
            var fId = _outerSlots[i] as Number;
            if (fId == 21) { continue; }
            var pair = outerPairs[i] as Array<String>;
            var valCol = (fId == 25)
                ? ApexRingData.getUaAlertColor(uaState, 0, _ringValueColor)
                : _ringValueColor;
            _curved.setStyle(_ringLabelColor, valCol, _descWeight, _valWeight);
            var cfg = SECTOR_CFG[i] as Array<Number>;
            _curved.drawArcPair(
                dc, pair[0] as String, pair[1] as String,
                _cx, _cy, _rText, (cfg[0] as Number).toFloat(), (cfg[1] as Number) == 1, _w
            );
        }

        // 3. Symmetric Top & Bottom Segmented Progress Bars (expanded 0.790*R radius)
        drawProgressBar(dc, 162.0, 18.0, _topBarSegs, _cachedG1, _gauge1Color, _topBarStyle);
        drawProgressBar(dc, 198.0, 342.0, _botBarSegs, _cachedG2, _gauge2Color, _botBarStyle);

        // 4. Center Top data field (symmetrically centered between clock & top bar)
        if (_centerTop != 21 && _cachedCenterTop != null) {
            drawCenterField(dc, _centerTop, _cachedCenterTop as Array<String>, (_cy - _r * 0.46).toNumber(), true, uaState);
        }

        // 5. Giant Center Time (independent Hour & Minute colors)
        drawTimeDigits(dc, hour, min, _cx, _cy, _hourColor, minCol, _bgColor, false);

        // 6. Center Bottom data field (symmetrically centered between clock & bottom bar)
        if (_centerBot != 21 && _cachedCenterBot != null) {
            drawCenterField(dc, _centerBot, _cachedCenterBot as Array<String>, (_cy + _r * 0.46).toNumber(), false, uaState);
        }
    }

    // Resolves segment color for fixed color (>= 0) or conditional gradient palette (< 0)
    private function resolveSegmentColor(colorSetting as Number, segIdx as Number, segCount as Number) as Number {
        if (colorSetting >= 0) {
            return colorSetting;
        }
        var pal = GRAD_RED_GREEN;
        if (colorSetting == -2) { pal = GRAD_GREEN_RED; }
        else if (colorSetting == -3) { pal = GRAD_RED_PURPLE_GREEN; }
        else if (colorSetting == -4) { pal = GRAD_RAINBOW; }

        var pLen = pal.size();
        if (segCount <= 1) { return pal[pLen - 1] as Number; }
        var pIdx = ((segIdx.toFloat() / (segCount - 1).toFloat()) * (pLen - 1) + 0.5).toNumber();
        if (pIdx < 0) { pIdx = 0; }
        if (pIdx >= pLen) { pIdx = pLen - 1; }
        return pal[pIdx] as Number;
    }

    private function drawProgressBar(
        dc as Graphics.Dc,
        startDeg as Float,
        endDeg as Float,
        segCount as Number,
        ratio as Float,
        colorSetting as Number,
        barStyle as Number
    ) as Void {
        dc.setPenWidth(_ringPen);

        var totalSpan = endDeg - startDeg;
        var absSpan = (totalSpan < 0.0) ? -totalSpan : totalSpan;
        var sign = (totalSpan < 0.0) ? -1.0 : 1.0;

        var gapDeg = (segCount >= 10) ? 4.0 : ((segCount >= 6) ? 5.0 : 6.0);
        var segSpan = (absSpan - (segCount - 1) * gapDeg) / segCount.toFloat();
        if (segSpan < 3.0) { segSpan = 3.0; }

        var activeIdx = -1;
        if (ratio >= 0.0) {
            activeIdx = (ratio * segCount.toFloat()).toNumber();
            if (activeIdx >= segCount) { activeIdx = segCount - 1; }
            if (activeIdx < 0) { activeIdx = 0; }
        }

        var activeCenterDeg = startDeg;
        for (var i = 0; i < segCount; i++) {
            var d0 = startDeg + sign * (i * (segSpan + gapDeg));
            var d1 = d0 + sign * segSpan;
            var aMin = (d0 < d1) ? d0 : d1;
            var aMax = (d0 < d1) ? d1 : d0;

            var isLit = false;
            if (ratio >= 0.0) {
                if (barStyle == 0) {
                    if (ratio > 0.0 && i <= activeIdx) { isLit = true; }
                } else {
                    if (i == activeIdx) { isLit = true; }
                }
            }

            if (i == activeIdx) {
                activeCenterDeg = (aMin + aMax) * 0.5;
            }

            var segCol = isLit ? resolveSegmentColor(colorSetting, i, segCount) : _dimRingColor;
            dc.setColor(segCol, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(_cx, _cy, _rRing, Graphics.ARC_COUNTER_CLOCKWISE, (aMin + 0.5).toNumber(), (aMax + 0.5).toNumber());
        }
        dc.setPenWidth(1);

        // Draw outward-pointing triangle STRICTLY centered on the active segment,
        // tip pointing outward directly toward the arc segment (matching reference image!)
        if (ratio >= 0.0 && activeIdx >= 0) {
            var ptrCol = resolveSegmentColor(colorSetting, activeIdx, segCount);
            drawOutwardTriangle(dc, activeCenterDeg, _rRing - _ringPen / 2 - _triGap, ptrCol);
        }
    }

    // Draws a crisp triangle inside the ring whose TIP points OUTWARD toward the active arc segment
    private function drawOutwardTriangle(dc as Graphics.Dc, deg as Float, rTip as Number, color as Number) as Void {
        var rad = deg * Math.PI / 180.0;
        var cosA = Math.cos(rad);
        var sinA = Math.sin(rad);

        var triH = _r * 0.068;
        var triHalfW = _r * 0.044;
        var rBase = rTip - triH;

        // Tip closest to the arc segment (pointing outward)
        var tipX = (_cx + rTip * cosA + 0.5).toNumber();
        var tipY = (_cy - rTip * sinA + 0.5).toNumber();

        // Flat base closer to watch center
        var bcX = _cx + rBase * cosA;
        var bcY = _cy - rBase * sinA;

        var b1X = (bcX - sinA * triHalfW + 0.5).toNumber();
        var b1Y = (bcY - cosA * triHalfW + 0.5).toNumber();
        var b2X = (bcX + sinA * triHalfW + 0.5).toNumber();
        var b2Y = (bcY + cosA * triHalfW + 0.5).toNumber();

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[tipX, tipY], [b1X, b1Y], [b2X, b2Y]]);
    }

    private function drawTimeDigits(
        dc as Graphics.Dc,
        hour as Number,
        min as Number,
        cx as Number,
        cy as Number,
        hourCol as Number,
        minCol as Number,
        bgCol as Number,
        aodMode as Boolean
    ) as Void {
        var dh = (_r * 0.50 + 0.5).toNumber();
        var dw = (_r * 0.285 + 0.5).toNumber();
        var gSmall = (_r * 0.042 + 0.5).toNumber();
        var gMid = (_r * 0.085 + 0.5).toNumber();
        var sw = ((dh * 0.056) + 0.5).toNumber();
        if (sw < 2) { sw = 2; }
        if (aodMode && sw > 3) { sw = 3; }

        var h1 = hour / 10;
        var h2 = hour % 10;
        var m1 = min / 10;
        var m2 = min % 10;
        var showH1 = _leadingZero || (h1 > 0);

        var totalW = showH1
            ? (4 * dw + 2 * gSmall + gMid)
            : (3 * dw + gSmall + gMid);
        var x = cx - totalW / 2;
        var y = cy - dh / 2;

        var hrSw = aodMode ? sw : 0;
        var minSw = (aodMode || _minuteStyle == 0) ? sw : 0;
        ApexRingDigits.resetSlotCursor();
        if (showH1) {
            ApexRingDigits.drawDigit(dc, h1, x, y, dw, dh, hourCol, bgCol, hrSw);
            x += dw + gSmall;
        }
        ApexRingDigits.drawDigit(dc, h2, x, y, dw, dh, hourCol, bgCol, hrSw);
        x += dw + gMid;

        ApexRingDigits.drawDigit(dc, m1, x, y, dw, dh, minCol, bgCol, minSw);
        x += dw + gSmall;
        ApexRingDigits.drawDigit(dc, m2, x, y, dw, dh, minCol, bgCol, minSw);
    }

    private function drawCenterField(
        dc as Graphics.Dc,
        fieldId as Number,
        pair as Array<String>,
        yCenter as Number,
        isTop as Boolean,
        uaState as Number
    ) as Void {
        var lbl = pair[0] as String;
        var val = pair[1] as String;
        if (lbl.length() == 0 && val.length() == 0) { return; }

        var lblCol = isTop ? _centerTopLabelColor : _centerBotLabelColor;
        var valCol = isTop ? _centerTopValueColor : _centerBotValueColor;
        if (fieldId == 25) {
            valCol = ApexRingData.getUaAlertColor(uaState, 0, valCol);
        }

        // API 4.2+ devices: equal-height native VectorFonts with separate colors & weights
        if (_vCenterThin != null && _vCenterBold != null) {
            var fLbl = ((_descWeight == 1) && _vCenterNorm != null) ? (_vCenterNorm as Graphics.VectorFont) : (_vCenterThin as Graphics.VectorFont);
            var fVal = ((_valWeight == 0) && _vCenterNorm != null) ? (_vCenterNorm as Graphics.VectorFont) : (_vCenterBold as Graphics.VectorFont);
            if (val.length() == 0) {
                dc.setColor(lblCol, Graphics.COLOR_TRANSPARENT);
                dc.drawText(_cx, yCenter, fLbl, lbl, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            } else if (lbl.length() == 0) {
                dc.setColor(valCol, Graphics.COLOR_TRANSPARENT);
                dc.drawText(_cx, yCenter, fVal, val, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                if (_valWeight == 2) {
                    dc.drawText(_cx + 1, yCenter, fVal, val, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                }
            } else {
                var lblSpace = lbl + " ";
                var wLbl = dc.getTextWidthInPixels(lblSpace, fLbl);
                var wVal = dc.getTextWidthInPixels(val, fVal);
                var startX = _cx - (wLbl + wVal) / 2;
                dc.setColor(lblCol, Graphics.COLOR_TRANSPARENT);
                dc.drawText(startX, yCenter, fLbl, lblSpace, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                dc.setColor(valCol, Graphics.COLOR_TRANSPARENT);
                dc.drawText(startX + wLbl, yCenter, fVal, val, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                if (_valWeight == 2) {
                    dc.drawText(startX + wLbl + 1, yCenter, fVal, val, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
                }
            }
            return;
        }

        // MIP / Fenix 6 fallback: identical height (0.043 * W) to outer ring text
        _curved.setStyle(lblCol, valCol, _descWeight, _valWeight);
        _curved.drawStraightPair(dc, lbl, val, _cx, yCenter, _w * 0.043, _w);
    }

    function onExitSleep() as Void {
        _awake = true;
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _awake = false;
        WatchUi.requestUpdate();
    }
}
