import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// ApexRing — Customizable radial bezel Garmin Watchface
// Inspired by Garmin Enduro/Fenix/Forerunner tactical dial design.
class ApexRingView extends WatchUi.WatchFace {

    private var _w as Number = 280;
    private var _h as Number = 280;
    private var _cx as Number = 140;
    private var _cy as Number = 140;
    private var _r as Float = 140.0;
    private var _awake as Boolean = true;
    private var _curved as ApexRingCurvedText;

    // Configurable colors
    private var _bgColor as Number = 0x000000;
    private var _hourColor as Number = 0xFFFFFF;
    private var _accentColor as Number = 0xFF0000;
    private var _ringTextColor as Number = 0xFFFFFF;
    private var _centerTextColor as Number = 0xFFFFFF;
    private var _gauge1Color as Number = 0xAAFF55;
    private var _gauge2Color as Number = 0x00AAFF;
    private var _dimRingColor as Number = 0x555555;

    // Configurable options & slots
    private var _leadingZero as Boolean = true;
    private var _pressureUnit as Number = 0;
    private var _dialLang as Number = 0; // 0=Auto, 1=EN, 2=UK
    private var _outerSlots as Array<Number> = [0, 1, 3, 4, 5, 6];
    private var _centerTop as Number = 8;
    private var _centerBot as Number = 7;
    private var _gauge1 as Number = 0;
    private var _gauge2 as Number = 1;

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

    // 10 inner ring segment centers (5 top + 5 bottom, leaving 3h & 9h open for giant time)
    // Index 4 (44 deg) = Top-Right Gauge, Index 8 (300 deg) = Bottom-Right Gauge
    private const RING_SEGS = [
        [146, 166], // Top far-left
        [114, 138], // Top mid-left
        [78,  102], // Top center (12h)
        [34,  62],  // Top-Right GAUGE 1 (green)
        [198, 224], // Bottom far-left
        [232, 256], // Bottom mid-left
        [262, 282], // Bottom center (6h)
        [288, 316], // Bottom-Right GAUGE 2 (cyan)
        [324, 344]  // Bottom far-right
    ];

    function initialize() {
        WatchFace.initialize();
        _curved = new ApexRingCurvedText();
        loadSettings();
    }

    function loadSettings() as Void {
        _bgColor = getPropNum("BgColor", 0x000000);
        _hourColor = getPropNum("HourColor", 0xFFFFFF);
        _accentColor = getPropNum("AccentColor", 0xFF0000);
        _ringTextColor = getPropNum("RingTextColor", 0xFFFFFF);
        _centerTextColor = getPropNum("CenterTextColor", 0xFFFFFF);
        _gauge1Color = getPropNum("Gauge1Color", 0xAAFF55);
        _gauge2Color = getPropNum("Gauge2Color", 0x00AAFF);

        // Guard against invisible text if user selects same color as background
        var fallbackFg = (_bgColor == 0xFFFFFF) ? 0x000000 : 0xFFFFFF;
        if (_hourColor == _bgColor) { _hourColor = fallbackFg; }
        if (_accentColor == _bgColor) { _accentColor = 0xFF0000; }
        if (_ringTextColor == _bgColor) { _ringTextColor = fallbackFg; }
        if (_centerTextColor == _bgColor) { _centerTextColor = fallbackFg; }
        _dimRingColor = (_bgColor == 0xFFFFFF) ? 0xAAAAAA : 0x555555;

        _leadingZero = getPropBool("LeadingZero", true);
        _pressureUnit = getPropNum("PressureUnit", 0);
        _dialLang = getPropNum("DialLang", 0);
        _outerSlots = [
            getPropNum("Outer1", 0),
            getPropNum("Outer2", 1),
            getPropNum("Outer3", 3),
            getPropNum("Outer4", 4),
            getPropNum("Outer5", 5),
            getPropNum("Outer6", 6)
        ] as Array<Number>;
        _centerTop = getPropNum("CenterTop", 8);
        _centerBot = getPropNum("CenterBot", 7);
        _gauge1 = getPropNum("Gauge1", 0);
        _gauge2 = getPropNum("Gauge2", 1);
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
        _curved.initFont(_w);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        if (dc has :setAntiAlias) {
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

        // AMOLED Burn-In Safe Always-On Display (low pixel-on ratio, periodic shift)
        if (!_awake && settings has :requiresBurnInProtection && settings.requiresBurnInProtection) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
            dc.clear();
            var shift = (min % 5) - 2;
            var aodHrCol = (_hourColor == 0x000000) ? Graphics.COLOR_WHITE : _hourColor;
            var aodMinCol = (_accentColor == 0x000000) ? Graphics.COLOR_RED : _accentColor;
            drawTimeDigits(dc, hour, min, _cx + shift, _cy + shift, aodHrCol, aodMinCol, Graphics.COLOR_BLACK, true);
            return;
        }

        // Normal active / MIP render
        dc.setColor(_hourColor, _bgColor);
        dc.clear();

        var act = ActivityMonitor.getInfo();
        var stats = System.getSystemStats();
        var isUk = isUkrainian(settings);

        // 1. Six radial bezel tick marks
        drawBezelTicks(dc);

        // 2. Six outer curved text data fields
        var rText = _r * 0.885;
        dc.setColor(_ringTextColor, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < 6; i++) {
            var fId = _outerSlots[i] as Number;
            if (fId == 21) { continue; }
            var txt = ApexRingData.getFieldString(fId, act, stats, settings, _pressureUnit, isUk);
            if (txt.length() > 0) {
                var cfg = SECTOR_CFG[i] as Array<Number>;
                _curved.drawArcText(dc, txt, _cx, _cy, rText, (cfg[0] as Number).toFloat(), (cfg[1] as Number) == 1, _w);
            }
        }

        // 3. Inner segmented ring + 2 live colored gauges with inward triangles
        var g1Ratio = ApexRingData.getGaugeRatio(_gauge1, act, stats);
        var g2Ratio = ApexRingData.getGaugeRatio(_gauge2, act, stats);
        drawInnerRing(dc, g1Ratio, g2Ratio);

        // 4. Center Top data field (e.g. PRODUCTIVE / ПРОДУКТИВНО)
        if (_centerTop != 21) {
            drawCenterField(dc, _centerTop, act, stats, settings, (_cy - _r * 0.43).toNumber(), false, isUk);
        }

        // 5. Giant Center Time (Hours SOLID, Minutes OUTLINED)
        drawTimeDigits(dc, hour, min, _cx, _cy, _hourColor, _accentColor, _bgColor, false);

        // 6. Center Bottom data field (e.g. VO2 MAX 55 / VO2 МАКС 55)
        if (_centerBot != 21) {
            drawCenterField(dc, _centerBot, act, stats, settings, (_cy + _r * 0.43).toNumber(), true, isUk);
        }
    }

    private function drawBezelTicks(dc as Graphics.Dc) as Void {
        var r0 = _r * 0.84;
        var r1 = _r * 0.995;
        var penW = ((_r * 0.036) + 0.5).toNumber();
        if (penW < 3) { penW = 3; }

        dc.setColor(_accentColor, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(penW);
        for (var i = 0; i < TICK_ANGLES.size(); i++) {
            var rad = (TICK_ANGLES[i] as Number) * Math.PI / 180.0;
            var c = Math.cos(rad);
            var s = Math.sin(rad);
            var x0 = (_cx + r0 * c + 0.5).toNumber();
            var y0 = (_cy - r0 * s + 0.5).toNumber();
            var x1 = (_cx + r1 * c + 0.5).toNumber();
            var y1 = (_cy - r1 * s + 0.5).toNumber();
            dc.drawLine(x0, y0, x1, y1);
        }
        dc.setPenWidth(1);
    }

    private function drawInnerRing(dc as Graphics.Dc, g1Ratio as Float, g2Ratio as Float) as Void {
        var rRing = (_r * 0.745 + 0.5).toNumber();
        var penW = ((_r * 0.025) + 0.5).toNumber();
        if (penW < 2) { penW = 2; }
        dc.setPenWidth(penW);

        for (var i = 0; i < RING_SEGS.size(); i++) {
            var seg = RING_SEGS[i] as Array<Number>;
            var a0 = seg[0] as Number;
            var a1 = seg[1] as Number;

            if (i == 3 && g1Ratio >= 0.0) {
                // Top-Right Gauge (Green)
                dc.setColor(_gauge1Color, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(_cx, _cy, rRing, Graphics.ARC_COUNTER_CLOCKWISE, a0, a1);
                var ptrDeg = a0 + (a1 - a0) * g1Ratio;
                drawInwardTriangle(dc, ptrDeg, rRing - penW - 2, _gauge1Color);
            } else if (i == 7 && g2Ratio >= 0.0) {
                // Bottom-Right Gauge (Cyan)
                dc.setColor(_gauge2Color, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(_cx, _cy, rRing, Graphics.ARC_COUNTER_CLOCKWISE, a0, a1);
                var ptrDeg = a0 + (a1 - a0) * g2Ratio;
                drawInwardTriangle(dc, ptrDeg, rRing - penW - 2, _gauge2Color);
            } else {
                dc.setColor(_dimRingColor, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(_cx, _cy, rRing, Graphics.ARC_COUNTER_CLOCKWISE, a0, a1);
            }
        }
        dc.setPenWidth(1);
    }

    private function drawInwardTriangle(dc as Graphics.Dc, deg as Float, rBase as Number, color as Number) as Void {
        var rad = deg * Math.PI / 180.0;
        var cosA = Math.cos(rad);
        var sinA = Math.sin(rad);

        var triH = _r * 0.068;
        var triHalfW = _r * 0.042;
        var rTip = rBase - triH;

        // Tip pointing toward watch center
        var tipX = (_cx + rTip * cosA + 0.5).toNumber();
        var tipY = (_cy - rTip * sinA + 0.5).toNumber();

        // Base center
        var bcX = _cx + rBase * cosA;
        var bcY = _cy - rBase * sinA;

        // Tangent unit vector perpendicular to radial: (-sinA, -cosA)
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
        if (showH1) {
            ApexRingDigits.drawDigit(dc, h1, x, y, dw, dh, hourCol, bgCol, hrSw);
            x += dw + gSmall;
        }
        ApexRingDigits.drawDigit(dc, h2, x, y, dw, dh, hourCol, bgCol, hrSw);
        x += dw + gMid;

        ApexRingDigits.drawDigit(dc, m1, x, y, dw, dh, minCol, bgCol, sw);
        x += dw + gSmall;
        ApexRingDigits.drawDigit(dc, m2, x, y, dw, dh, minCol, bgCol, sw);
    }

    private function drawCenterField(
        dc as Graphics.Dc,
        fieldId as Number,
        act as ActivityMonitor.Info,
        stats as System.Stats,
        settings as System.DeviceSettings,
        yCenter as Number,
        boldValue as Boolean,
        isUk as Boolean
    ) as Void {
        var pair = ApexRingData.getFieldPair(fieldId, act, stats, settings, _pressureUnit, isUk);
        var lbl = pair[0] as String;
        var val = pair[1] as String;
        if (lbl.length() == 0 && val.length() == 0) { return; }

        var fontLbl = (_w >= 360) ? Graphics.FONT_XTINY : Graphics.FONT_XTINY;
        var fontVal = boldValue ? Graphics.FONT_TINY : fontLbl;

        dc.setColor(_centerTextColor, Graphics.COLOR_TRANSPARENT);
        if (val.length() == 0) {
            dc.drawText(_cx, yCenter, fontLbl, lbl, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else if (lbl.length() == 0) {
            dc.drawText(_cx, yCenter, fontVal, val, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else if (!boldValue) {
            dc.drawText(_cx, yCenter, fontLbl, lbl + " " + val, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            var lblSpace = lbl + " ";
            var wLbl = dc.getTextWidthInPixels(lblSpace, fontLbl);
            var wVal = dc.getTextWidthInPixels(val, fontVal);
            var startX = _cx - (wLbl + wVal) / 2;
            dc.drawText(startX, yCenter, fontLbl, lblSpace, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(startX + wLbl, yCenter, fontVal, val, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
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
