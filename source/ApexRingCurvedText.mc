import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Draws crisp curved text along a circular arc with distinct font weights:
// THIN weight for field labels (e.g. "STEPS", "КРОКИ", "JUNE FRI")
// BOLD weight for metric values (e.g. "8455", "65%", "28").
// Uses native Graphics.Dc.drawRadialText + VectorFont on API 4.2+ devices,
// and an optimized rotated vector stroke font with dual pen widths on MIP / API 3.2+ devices.
class ApexRingCurvedText {

    private var _vThin as Graphics.VectorFont?;
    private var _vBold as Graphics.VectorFont?;
    private var _hasRadial as Boolean = false;
    private var _strokes as Dictionary<Char, Array<Number> >;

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

    function initFont(screenW as Number) as Void {
        _vThin = null;
        _vBold = null;
        _hasRadial = false;
        if (Graphics has :getVectorFont && Graphics has :RADIAL_TEXT_DIRECTION_CLOCKWISE) {
            var szThin = ((screenW * 0.051) + 0.5).toNumber();
            var szBold = ((screenW * 0.056) + 0.5).toNumber();
            if (szThin < 13) { szThin = 13; }
            if (szBold < 14) { szBold = 14; }
            try {
                _vThin = Graphics.getVectorFont({
                    :face => ["RobotoCondensedRegular", "RobotoRegular", "Swiss721Regular"],
                    :size => szThin
                });
                _vBold = Graphics.getVectorFont({
                    :face => ["RobotoCondensedBold", "RobotoBold", "BionicBold"],
                    :size => szBold
                });
                if (_vThin == null) { _vThin = _vBold; }
                if (_vBold == null) { _vBold = _vThin; }
                if (_vThin != null && _vBold != null) {
                    _hasRadial = true;
                }
            } catch (e) {
                _vThin = null;
                _vBold = null;
                _hasRadial = false;
            }
        }
    }

    // Draws a [label, value] pair along a circular arc:
    // label in THIN weight, value in BOLD weight (matching reference dial typography).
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

            if (rVal.length() == 0) {
                dc.drawRadialText(cx, cy, _vThin as Graphics.VectorFont, rLbl,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                    centerDeg.toNumber(), radius.toNumber(), dir);
                return;
            }
            if (rLbl.length() == 0) {
                dc.drawRadialText(cx, cy, _vBold as Graphics.VectorFont, rVal,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                    centerDeg.toNumber(), radius.toNumber(), dir);
                return;
            }

            // Compute exact pixel widths so thin label + bold value sit seamlessly centered on centerDeg
            var lblSp = rLbl + " ";
            var wLbl = dc.getTextWidthInPixels(lblSp, _vThin as Graphics.VectorFont).toFloat();
            var wVal = dc.getTextWidthInPixels(rVal, _vBold as Graphics.VectorFont).toFloat();
            var totalW = wLbl + wVal;
            var degPerPx = 180.0 / (Math.PI * radius);

            // Center offset of each piece along reading direction (in degrees)
            var lblOffsetDeg = ((wLbl * 0.5) - (totalW * 0.5)) * degPerPx;
            var valOffsetDeg = ((wLbl + wVal * 0.5) - (totalW * 0.5)) * degPerPx;

            var lblDeg = clockwise ? (centerDeg - lblOffsetDeg) : (centerDeg + lblOffsetDeg);
            var valDeg = clockwise ? (centerDeg - valOffsetDeg) : (centerDeg + valOffsetDeg);

            dc.drawRadialText(cx, cy, _vThin as Graphics.VectorFont, rLbl,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                (lblDeg + 0.5).toNumber(), radius.toNumber(), dir);
            dc.drawRadialText(cx, cy, _vBold as Graphics.VectorFont, rVal,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
                (valDeg + 0.5).toNumber(), radius.toNumber(), dir);
            return;
        }

        // Fallback: rotated vector stroke font with THIN pen for label, BOLD pen for value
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
        var stepArc = charW * 1.38;
        var maxArcLen = radius * (48.0 * Math.PI / 180.0);
        if (n * stepArc > maxArcLen) {
            var scale = maxArcLen / (n * stepArc);
            stepArc *= scale;
            charW *= scale;
            charH *= scale;
        }

        var dTheta = stepArc / radius;
        var centerRad = centerDeg * Math.PI / 180.0;
        var thinPen = (screenW >= 360) ? 2 : 1;
        var boldPen = (screenW >= 360) ? 4 : 2;
        var curPen = -1;

        for (var i = 0; i < n; i++) {
            var ch = chars[i];
            var segs = _strokes[ch];
            if (segs == null || segs.size() == 0) { continue; }

            var wantPen = (i >= boldStart) ? boldPen : thinPen;
            if (wantPen != curPen) {
                dc.setPenWidth(wantPen);
                curPen = wantPen;
            }

            var offset = (i - (n - 1) / 2.0) * dTheta;
            var theta = clockwise ? (centerRad - offset) : (centerRad + offset);
            var cosT = Math.cos(theta);
            var sinT = Math.sin(theta);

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
        dc.setPenWidth(1);
    }

    private function replaceStar(s as String) as String {
        var idx = s.find("*");
        if (idx == null) { return s; }
        return s.substring(0, idx) + "°" + s.substring(idx + 1, s.length());
    }
}
