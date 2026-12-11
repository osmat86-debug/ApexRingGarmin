import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Draws crisp curved bezel text AND straight center text with:
// - Strictly identical character height for labels and values (no mismatched baselines!)
// - Selectable label weight: Thin (0) or Normal (1), paired with Bold values
// - Separate colors for labels (descriptions) and values (metrics)
// Uses native VectorFont on API 4.2+ devices and crisp vector stroke font on MIP / Fenix 6.
class ApexRingCurvedText {

    private var _vThin as Graphics.VectorFont?;
    private var _vNorm as Graphics.VectorFont?;
    private var _vBold as Graphics.VectorFont?;
    private var _hasRadial as Boolean = false;
    private var _strokes as Dictionary<Char, Array<Number> >;

    // Current style state (avoids exceeding Monkey C 9-argument limit)
    private var _lblCol as Number = 0xAAAAAA;
    private var _valCol as Number = 0xFFFFFF;
    private var _descWeight as Number = 0; // 0=Thin, 1=Normal
    private var _valWeight as Number = 1;  // 0=Normal, 1=Bold, 2=ExtraBold

    function initialize() {
        // Compact 4x6 vector stroke font: (x0<<12)|(y0<<8)|(x1<<4)|y1
        _strokes = {
            '0' => [0x1030, 0x3041, 0x4145, 0x4536, 0x3616, 0x1605, 0x0501, 0x0110],
            '1' => [0x1120, 0x2026, 0x1636],
            '2' => [0x0110, 0x1030, 0x3041, 0x4142, 0x4206, 0x0646],
            '3' => [0x0110, 0x1030, 0x3041, 0x4142, 0x4233, 0x3313, 0x3344, 0x4445, 0x4536, 0x3616, 0x1605],
            '4' => [0x3630, 0x3004, 0x0444],
            '5' => [0x4000, 0x0003, 0x0333, 0x3344, 0x4445, 0x4536, 0x3616, 0x1605],
            '6' => [0x3010, 0x1001, 0x0105, 0x0516, 0x1636, 0x3645, 0x4544, 0x4433, 0x3303],
            '7' => [0x0040, 0x4016],
            '8' => [0x1030, 0x3041, 0x4142, 0x4233, 0x3313, 0x1302, 0x0201, 0x0110, 0x1304, 0x0405, 0x0516, 0x1636, 0x3645, 0x4544, 0x4433],
            '9' => [0x4313, 0x1302, 0x0201, 0x0110, 0x1030, 0x3041, 0x4145, 0x4536, 0x3616],
            'A' => [0x0620, 0x2046, 0x1434],
            'B' => [0x0006, 0x0030, 0x3041, 0x4142, 0x4233, 0x3303, 0x3344, 0x4445, 0x4536, 0x3606],
            'C' => [0x4130, 0x3010, 0x1001, 0x0105, 0x0516, 0x1636, 0x3645],
            'D' => [0x0006, 0x0020, 0x2042, 0x4244, 0x4426, 0x2606],
            'E' => [0x4000, 0x0006, 0x0646, 0x0333],
            'F' => [0x4000, 0x0006, 0x0333],
            'G' => [0x4130, 0x3010, 0x1001, 0x0105, 0x0516, 0x1636, 0x3645, 0x4543, 0x4323],
            'H' => [0x0006, 0x4046, 0x0343],
            'I' => [0x1030, 0x2026, 0x1636],
            'J' => [0x4045, 0x4536, 0x3616, 0x1605],
            'K' => [0x0006, 0x4003, 0x1346],
            'L' => [0x0006, 0x0646],
            'M' => [0x0600, 0x0023, 0x2340, 0x4046],
            'N' => [0x0600, 0x0046, 0x4640],
            'O' => [0x1030, 0x3041, 0x4145, 0x4536, 0x3616, 0x1605, 0x0501, 0x0110],
            'P' => [0x0600, 0x0030, 0x3041, 0x4142, 0x4233, 0x3303],
            'Q' => [0x1030, 0x3041, 0x4145, 0x4536, 0x3616, 0x1605, 0x0501, 0x0110, 0x2446],
            'R' => [0x0600, 0x0030, 0x3041, 0x4142, 0x4233, 0x3303, 0x2346],
            'S' => [0x4130, 0x3010, 0x1001, 0x0102, 0x0213, 0x1333, 0x3344, 0x4445, 0x4536, 0x3616, 0x1605],
            'T' => [0x0040, 0x2026],
            'U' => [0x0005, 0x0516, 0x1636, 0x3645, 0x4540],
            'V' => [0x0026, 0x2640],
            'W' => [0x0006, 0x0624, 0x2446, 0x4640],
            'X' => [0x0046, 0x4006],
            'Y' => [0x0023, 0x4023, 0x2326],
            'Z' => [0x0040, 0x4006, 0x0646],
            '%' => [0x0111, 0x1112, 0x1202, 0x0201, 0x0640, 0x3444, 0x4445, 0x4535, 0x3534],
            '-' => [0x1333],
            '.' => [0x2526],
            ':' => [0x2122, 0x2425],
            '/' => [0x0640],
            '*' => [0x1030, 0x3032, 0x3212, 0x1210],
            '+' => [0x2125, 0x0343],
            ' ' => [],
            // Ukrainian Cyrillic uppercase glyphs
            'А' => [0x0620, 0x2046, 0x1434],
            'Б' => [0x4000, 0x0006, 0x0636, 0x3645, 0x4544, 0x4433, 0x3303],
            'В' => [0x0006, 0x0030, 0x3041, 0x4142, 0x4233, 0x3303, 0x3344, 0x4445, 0x4536, 0x3606],
            'Г' => [0x0600, 0x0040],
            'Ґ' => [0x0600, 0x0040, 0x4041],
            'Д' => [0x0605, 0x0545, 0x4546, 0x1510, 0x1030, 0x3035],
            'Е' => [0x4000, 0x0006, 0x0646, 0x0333],
            'Є' => [0x4130, 0x3010, 0x1001, 0x0105, 0x0516, 0x1636, 0x3645, 0x0333],
            'Ж' => [0x2026, 0x0046, 0x4006],
            'З' => [0x0110, 0x1030, 0x3041, 0x4142, 0x4233, 0x3313, 0x3344, 0x4445, 0x4536, 0x3616, 0x1605],
            'И' => [0x0006, 0x0640, 0x4046],
            'І' => [0x1030, 0x2026, 0x1636],
            'Ї' => [0x2226, 0x1011, 0x3031],
            'Й' => [0x0206, 0x0642, 0x4246, 0x1030],
            'К' => [0x0006, 0x4003, 0x1346],
            'Л' => [0x0616, 0x1620, 0x2040, 0x4046],
            'М' => [0x0600, 0x0023, 0x2340, 0x4046],
            'Н' => [0x0006, 0x4046, 0x0343],
            'О' => [0x1030, 0x3041, 0x4145, 0x4536, 0x3616, 0x1605, 0x0501, 0x0110],
            'П' => [0x0600, 0x0040, 0x4046],
            'Р' => [0x0600, 0x0030, 0x3041, 0x4142, 0x4233, 0x3303],
            'С' => [0x4130, 0x3010, 0x1001, 0x0105, 0x0516, 0x1636, 0x3645],
            'Т' => [0x0040, 0x2026],
            'У' => [0x0023, 0x4023, 0x2306],
            'Ф' => [0x2026, 0x1131, 0x3142, 0x4243, 0x4334, 0x3414, 0x1403, 0x0302, 0x0211],
            'Х' => [0x0046, 0x4006],
            'Ц' => [0x0005, 0x0545, 0x3035, 0x4546],
            'Ч' => [0x0003, 0x0343, 0x4046],
            'Ш' => [0x0006, 0x2026, 0x4046, 0x0646],
            'Щ' => [0x0005, 0x2025, 0x3035, 0x0545, 0x4546],
            'Ь' => [0x0006, 0x0333, 0x3344, 0x4445, 0x4536, 0x3606],
            'Ю' => [0x0006, 0x0313, 0x2030, 0x3041, 0x4145, 0x4536, 0x3626, 0x2615, 0x1511, 0x1120],
            'Я' => [0x4640, 0x4010, 0x1001, 0x0102, 0x0213, 0x1343, 0x2306]
        } as Dictionary<Char, Array<Number> >;
    }

    function setStyle(lblCol as Number, valCol as Number, descWeight as Number, valWeight as Number) as Void {
        _lblCol = lblCol;
        _valCol = valCol;
        _descWeight = descWeight;
        _valWeight = valWeight;
    }

    function initFont(screenW as Number) as Void {
        _vThin = null;
        _vNorm = null;
        _vBold = null;
        _hasRadial = false;
        if (Graphics has :getVectorFont && Graphics has :RADIAL_TEXT_DIRECTION_CLOCKWISE) {
            // Strictly identical pixel height across ALL outer and center fields!
            var sz = ((screenW * 0.046) + 0.5).toNumber();
            if (sz < 13) { sz = 13; }
            try {
                _vThin = Graphics.getVectorFont({
                    :face => ["RobotoCondensedLight", "RobotoLight", "RobotoCondensedRegular", "RobotoRegular"],
                    :size => sz
                });
                _vNorm = Graphics.getVectorFont({
                    :face => ["RobotoCondensedRegular", "RobotoRegular", "Swiss721Regular"],
                    :size => sz
                });
                _vBold = Graphics.getVectorFont({
                    :face => ["RobotoCondensedBold", "RobotoBold", "BionicBold"],
                    :size => sz
                });
                if (_vThin == null) { _vThin = _vNorm; }
                if (_vNorm == null) { _vNorm = _vThin; }
                if (_vBold == null) { _vBold = _vNorm; }
                if (_vThin != null && _vBold != null) {
                    _hasRadial = true;
                }
            } catch (e) {
                _vThin = null;
                _vNorm = null;
                _vBold = null;
                _hasRadial = false;
            }
        }
    }

    // Draws a [label, value] pair along a circular arc with identical height,
    // separate colors (_lblCol / _valCol), and configurable label/value weights.
    function drawArcPair(
        dc as Graphics.Dc,
        lbl as String,
        val as String,
        cx as Number,
        cy as Number,
        radius as Float,
        centerDeg as Float,
        clockwise as Boolean,
        screenW as Number
    ) as Void {
        if (lbl.length() == 0 && val.length() == 0) { return; }

        if (_hasRadial && _vThin != null && _vBold != null && dc has :drawRadialText) {
            var dir = clockwise
                ? Graphics.RADIAL_TEXT_DIRECTION_CLOCKWISE
                : Graphics.RADIAL_TEXT_DIRECTION_COUNTER_CLOCKWISE;
            var rLbl = replaceStar(lbl);
            var rVal = replaceStar(val);
            var fLbl = ((_descWeight == 1) && _vNorm != null) ? (_vNorm as Graphics.VectorFont) : (_vThin as Graphics.VectorFont);
            var fVal = ((_valWeight == 0) && _vNorm != null) ? (_vNorm as Graphics.VectorFont) : (_vBold as Graphics.VectorFont);

            if (rVal.length() == 0) {
                dc.setColor(_lblCol, Graphics.COLOR_TRANSPARENT);
                dc.drawRadialText(cx, cy, fLbl, rLbl,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                    centerDeg.toNumber(), radius.toNumber(), dir);
                return;
            }
            if (rLbl.length() == 0) {
                dc.setColor(_valCol, Graphics.COLOR_TRANSPARENT);
                dc.drawRadialText(cx, cy, fVal, rVal,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                    centerDeg.toNumber(), radius.toNumber(), dir);
                if (_valWeight == 2) {
                    dc.drawRadialText(cx, cy, fVal, rVal,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                        centerDeg.toNumber(), radius.toNumber() + 1, dir);
                }
                return;
            }

            var lblSp = rLbl + " ";
            var wLbl = dc.getTextWidthInPixels(lblSp, fLbl).toFloat();
            var wVal = dc.getTextWidthInPixels(rVal, fVal).toFloat();
            var totalW = wLbl + wVal;
            var degPerPx = 180.0 / (Math.PI * radius);

            var lblOffsetDeg = ((wLbl * 0.5) - (totalW * 0.5)) * degPerPx;
            var valOffsetDeg = ((wLbl + wVal * 0.5) - (totalW * 0.5)) * degPerPx;

            var lblDeg = clockwise ? (centerDeg - lblOffsetDeg) : (centerDeg + lblOffsetDeg);
            var valDeg = clockwise ? (centerDeg - valOffsetDeg) : (centerDeg + valOffsetDeg);

            dc.setColor(_lblCol, Graphics.COLOR_TRANSPARENT);
            dc.drawRadialText(cx, cy, fLbl, rLbl,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                (lblDeg + 0.5).toNumber(), radius.toNumber(), dir);
            dc.setColor(_valCol, Graphics.COLOR_TRANSPARENT);
            dc.drawRadialText(cx, cy, fVal, rVal,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                (valDeg + 0.5).toNumber(), radius.toNumber(), dir);
            if (_valWeight == 2) {
                dc.drawRadialText(cx, cy, fVal, rVal,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                    (valDeg + 0.5).toNumber(), radius.toNumber() + 1, dir);
            }
            return;
        }

        // Fallback: rotated vector stroke font with identical height + configurable pen widths & colors
        var fullStr = lbl;
        var boldStart = lbl.length();
        if (lbl.length() > 0 && val.length() > 0) {
            fullStr = lbl + " " + val;
            boldStart = lbl.length() + 1;
        } else if (lbl.length() == 0) {
            fullStr = val;
            boldStart = 0;
        }

        var chars = fullStr.toCharArray();
        var n = chars.size();
        if (n == 0) { return; }

        var charH = screenW * 0.043;
        var charW = charH * 0.62;
        var stepArc = charW * 1.56;
        var maxArcLen = radius * (52.0 * Math.PI / 180.0);
        if (n * stepArc > maxArcLen) {
            var scale = maxArcLen / (n * stepArc);
            stepArc *= scale;
            charW *= scale;
            charH *= scale;
        }

        var dTheta = stepArc / radius;
        var centerRad = centerDeg * Math.PI / 180.0;
        var lblPen = (_descWeight == 1) ? ((screenW >= 360) ? 3 : 2) : ((screenW >= 360) ? 2 : 1);
        var valPen = (screenW >= 360) ? (3 + _valWeight) : (2 + _valWeight);
        var curPen = -1;
        var curCol = -1;

        // Incremental rotation: 2 trig calls per field instead of 2 per character!
        var stepTheta = clockwise ? -dTheta : dTheta;
        var startTheta = centerRad - ((n - 1) * 0.5) * stepTheta;
        var cosT = Math.cos(startTheta);
        var sinT = Math.sin(startTheta);
        var cosStep = Math.cos(stepTheta);
        var sinStep = Math.sin(stepTheta);

        for (var i = 0; i < n; i++) {
            var ch = chars[i];
            var segs = _strokes[ch];
            if (segs != null && segs.size() > 0) {
                var isVal = (i >= boldStart);
                var wantPen = isVal ? valPen : lblPen;
                var wantCol = isVal ? _valCol : _lblCol;
                if (wantPen != curPen) {
                    dc.setPenWidth(wantPen);
                    curPen = wantPen;
                }
                if (wantCol != curCol) {
                    dc.setColor(wantCol, Graphics.COLOR_TRANSPARENT);
                    curCol = wantCol;
                }

                var tx = clockwise ? sinT : -sinT;
                var ty = clockwise ? cosT : -cosT;
                var ux = clockwise ? cosT : -cosT;
                var uy = clockwise ? -sinT : sinT;

                var bx = cx + radius * cosT;
                var by = cy - radius * sinT;

                for (var s = 0; s < segs.size(); s++) {
                    var code = segs[s] as Number;
                    var x0 = ((code >> 12) & 0xF) - 2.0;
                    var y0 = 3.0 - ((code >> 8) & 0xF);
                    var x1 = ((code >> 4) & 0xF) - 2.0;
                    var y1 = 3.0 - (code & 0xF);

                    var lx0 = (x0 / 4.0) * charW;
                    var ly0 = (y0 / 6.0) * charH;
                    var lx1 = (x1 / 4.0) * charW;
                    var ly1 = (y1 / 6.0) * charH;

                    dc.drawLine(
                        (bx + lx0 * tx + ly0 * ux + 0.5).toNumber(),
                        (by + lx0 * ty + ly0 * uy + 0.5).toNumber(),
                        (bx + lx1 * tx + ly1 * ux + 0.5).toNumber(),
                        (by + lx1 * ty + ly1 * uy + 0.5).toNumber()
                    );
                }
            }
            // Advance (cosT, sinT) by stepTheta
            var nextCos = cosT * cosStep - sinT * sinStep;
            var nextSin = sinT * cosStep + cosT * sinStep;
            cosT = nextCos;
            sinT = nextSin;
        }
        dc.setPenWidth(1);
    }

    // Draws a horizontal centered [label, value] pair with STRICTLY IDENTICAL character height
    function drawStraightPair(
        dc as Graphics.Dc,
        lbl as String,
        val as String,
        cx as Number,
        cy as Number,
        charH as Float,
        screenW as Number
    ) as Void {
        var fullStr = lbl;
        var boldStart = lbl.length();
        if (lbl.length() > 0 && val.length() > 0) {
            fullStr = lbl + " " + val;
            boldStart = lbl.length() + 1;
        } else if (lbl.length() == 0) {
            fullStr = val;
            boldStart = 0;
        }

        var chars = fullStr.toCharArray();
        var n = chars.size();
        if (n == 0) { return; }

        var charW = charH * 0.62;
        var stepX = charW * 1.56;
        var maxW = screenW * 0.64;
        if (n * stepX > maxW) {
            var sc = maxW / (n * stepX);
            stepX *= sc;
            charW *= sc;
            charH *= sc;
        }

        var totalW = (n - 1) * stepX + charW;
        var startX = cx - totalW * 0.5 + charW * 0.5;
        var lblPen = (_descWeight == 1) ? ((screenW >= 360) ? 3 : 2) : ((screenW >= 360) ? 2 : 1);
        var valPen = (screenW >= 360) ? (2 + _valWeight) : (2 + _valWeight);
        var curPen = -1;
        var curCol = -1;

        for (var i = 0; i < n; i++) {
            var ch = chars[i];
            var segs = _strokes[ch];
            if (segs == null || segs.size() == 0) { continue; }

            var isVal = (i >= boldStart);
            var wantPen = isVal ? valPen : lblPen;
            var wantCol = isVal ? _valCol : _lblCol;
            if (wantPen != curPen) {
                dc.setPenWidth(wantPen);
                curPen = wantPen;
            }
            if (wantCol != curCol) {
                dc.setColor(wantCol, Graphics.COLOR_TRANSPARENT);
                curCol = wantCol;
            }

            var bx = startX + i * stepX;
            for (var s = 0; s < segs.size(); s++) {
                var code = segs[s] as Number;
                var x0 = ((code >> 12) & 0xF) - 2.0;
                var y0 = ((code >> 8) & 0xF) - 3.0;
                var x1 = ((code >> 4) & 0xF) - 2.0;
                var y1 = (code & 0xF) - 3.0;

                dc.drawLine(
                    (bx + (x0 / 4.0) * charW + 0.5).toNumber(),
                    (cy + (y0 / 6.0) * charH + 0.5).toNumber(),
                    (bx + (x1 / 4.0) * charW + 0.5).toNumber(),
                    (cy + (y1 / 6.0) * charH + 0.5).toNumber()
                );
            }
        }
        dc.setPenWidth(1);
    }

    private function replaceStar(s as String) as String {
        var idx = s.find("*");
        if (idx == null) { return s; }
        return s.substring(0, idx) + "°" + s.substring(idx + 1, s.length());
    }
}
