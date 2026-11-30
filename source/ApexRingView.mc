import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// ApexRing — Customizable radial bezel Garmin Watchface
// Symmetric configurable top & bottom segmented progress bars, artifact-free vector digits,
// polygon bezel ticks, Ukrainian & English localization, and AMOLED burn-in safe AOD.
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

    // Symmetric configurable progress bars (top & bottom)
    private var _gauge1 as Number = 0;
    private var _topBarSegs as Number = 5;
    private var _gauge2 as Number = 1;
    private var _botBarSegs as Number = 5;
    private var _barStyle as Number = 0; // 0=Fill segments + arrow, 1=Single active segment + arrow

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
        _topBarSegs = clampSegs(getPropNum("TopBarSegs", 5));
        _gauge2 = getPropNum("Gauge2", 1);
        _botBarSegs = clampSegs(getPropNum("BotBarSegs", 5));
        _barStyle = getPropNum("BarStyle", 0);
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

        // 1. Six crisp polygon radial bezel ticks (flat radial ends, zero cap artifacts)
        drawBezelTicks(dc);

        // 2. Six outer curved text data fields
        var rText = _r * 0.878;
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

        // 3. Symmetric Top & Bottom Segmented Progress Bars (both 144 deg span, identical geometry)
        var g1Ratio = ApexRingData.getGaugeRatio(_gauge1, act, stats);
        var g2Ratio = ApexRingData.getGaugeRatio(_gauge2, act, stats);
        // Top bar: left-to-right from 162 deg to 18 deg (symmetric around 90 deg = 12h)
        drawProgressBar(dc, 162.0, 18.0, _topBarSegs, g1Ratio, _gauge1Color);
        // Bottom bar: left-to-right from 198 deg to 342 deg (symmetric around 270 deg = 6h)
        drawProgressBar(dc, 198.0, 342.0, _botBarSegs, g2Ratio, _gauge2Color);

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

    // Draws 6 radial bezel ticks as rotated filled rectangles (clean ends on all angles)
    private function drawBezelTicks(dc as Graphics.Dc) as Void {
        var r0 = _r * 0.84;
        var r1 = _r * 0.995;
        var halfW = _r * 0.017;
        if (halfW < 1.5) { halfW = 1.5; }

        dc.setColor(_accentColor, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < TICK_ANGLES.size(); i++) {
            var rad = (TICK_ANGLES[i] as Number) * Math.PI / 180.0;
            var c = Math.cos(rad);
            var s = Math.sin(rad);
            // Perpendicular unit vector in screen coords: (s, c)
            var px = s * halfW;
            var py = c * halfW;

            var x0 = _cx + r0 * c;
            var y0 = _cy - r0 * s;
            var x1 = _cx + r1 * c;
            var y1 = _cy - r1 * s;

            var poly = [
                [(x0 - px + 0.5).toNumber(), (y0 - py + 0.5).toNumber()],
                [(x0 + px + 0.5).toNumber(), (y0 + py + 0.5).toNumber()],
                [(x1 + px + 0.5).toNumber(), (y1 + py + 0.5).toNumber()],
                [(x1 - px + 0.5).toNumber(), (y1 - py + 0.5).toNumber()]
            ] as Array<Graphics.Point2D>;
            dc.fillPolygon(poly);
        }
    }

    // Symmetric segmented arc progress bar used for BOTH top and bottom arcs.
    // startDeg -> endDeg goes left-to-right (top: 162->18, bottom: 198->342).
    private function drawProgressBar(
        dc as Graphics.Dc,
        startDeg as Float,
        endDeg as Float,
        segCount as Number,
        ratio as Float,
        activeColor as Number
    ) as Void {
        var rRing = (_r * 0.735 + 0.5).toNumber();
        var penW = ((_r * 0.024) + 0.5).toNumber();
        if (penW < 2) { penW = 2; }
        dc.setPenWidth(penW);

        var totalSpan = endDeg - startDeg; // -144 for top, +144 for bottom
        var absSpan = (totalSpan < 0.0) ? -totalSpan : totalSpan;
        var sign = (totalSpan < 0.0) ? -1.0 : 1.0;

        var gapDeg = (segCount >= 10) ? 4.0 : ((segCount >= 6) ? 5.0 : 6.0);
        var segSpan = (absSpan - (segCount - 1) * gapDeg) / segCount.toFloat();
        if (segSpan < 3.0) { segSpan = 3.0; }

        // Determine active segment index (0 .. segCount-1) when ratio >= 0
        var activeIdx = -1;
        if (ratio >= 0.0) {
            activeIdx = (ratio * segCount.toFloat()).toNumber();
            if (activeIdx >= segCount) { activeIdx = segCount - 1; }
            if (activeIdx < 0) { activeIdx = 0; }
        }

        for (var i = 0; i < segCount; i++) {
            var d0 = startDeg + sign * (i * (segSpan + gapDeg));
            var d1 = d0 + sign * segSpan;
            var aMin = (d0 < d1) ? d0 : d1;
            var aMax = (d0 < d1) ? d1 : d0;

            var isLit = false;
            if (ratio >= 0.0) {
                if (_barStyle == 0) {
                    // Fill segments left-to-right up to current value
                    if (ratio > 0.0 && i <= activeIdx) { isLit = true; }
                } else {
                    // Single active segment highlight (classic look)
                    if (i == activeIdx) { isLit = true; }
                }
            }

            dc.setColor(isLit ? activeColor : _dimRingColor, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(_cx, _cy, rRing, Graphics.ARC_COUNTER_CLOCKWISE, (aMin + 0.5).toNumber(), (aMax + 0.5).toNumber());
        }
        dc.setPenWidth(1);

        // Draw crisp inward-pointing triangle indicator at the exact progress angle
        if (ratio >= 0.0) {
            var ptrDeg = startDeg + totalSpan * ratio;
            var triGap = ((_r * 0.032) + 0.5).toNumber();
            if (triGap < 3) { triGap = 3; }
            drawInwardTriangle(dc, ptrDeg, rRing - penW / 2 - triGap, activeColor);
        }
    }

    private function drawInwardTriangle(dc as Graphics.Dc, deg as Float, rBase as Number, color as Number) as Void {
        var rad = deg * Math.PI / 180.0;
        var cosA = Math.cos(rad);
        var sinA = Math.sin(rad);

        var triH = _r * 0.064;
        var triHalfW = _r * 0.040;
        var rTip = rBase - triH;

        var tipX = (_cx + rTip * cosA + 0.5).toNumber();
        var tipY = (_cy - rTip * sinA + 0.5).toNumber();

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

        var fontLbl = Graphics.FONT_XTINY;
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
