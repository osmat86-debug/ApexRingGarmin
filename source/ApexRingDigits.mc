import Toybox.Graphics;
import Toybox.Lang;

// Renders bold rounded-geometric digital clock digits (0-9) in either
// SOLID mode (hours) or OUTLINED/HOLLOW mode (minutes & AMOLED AOD).
// All coordinates are normalized to a 0..100 x 0..100 box and scaled to any resolution.
module ApexRingDigits {

    // strokeW <= 0 draws SOLID digit; strokeW > 0 draws OUTLINED (hollow) digit
    function drawDigit(
        dc as Graphics.Dc,
        digit as Number,
        x as Number,
        y as Number,
        w as Number,
        h as Number,
        color as Number,
        bgColor as Number,
        strokeW as Number
    ) as Void {
        if (digit == 0) {
            drawZero(dc, x, y, w, h, color, bgColor, strokeW);
            return;
        }

        var outer = getOuterPoly(digit);
        if (outer == null) { return; }

        var hole1 = getHole1Poly(digit);
        var hole2 = getHole2Poly(digit);

        if (strokeW <= 0) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(scalePoly(outer, x, y, w, h));
            if (hole1 != null) {
                dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(scalePoly(hole1, x, y, w, h));
            }
            if (hole2 != null) {
                dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(scalePoly(hole2, x, y, w, h));
            }
        } else {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            strokePoly(dc, scalePoly(outer, x, y, w, h), strokeW);
            if (hole1 != null) {
                strokePoly(dc, scalePoly(hole1, x, y, w, h), strokeW);
            }
            if (hole2 != null) {
                strokePoly(dc, scalePoly(hole2, x, y, w, h), strokeW);
            }
        }
    }

    function drawZero(
        dc as Graphics.Dc,
        x as Number,
        y as Number,
        w as Number,
        h as Number,
        color as Number,
        bgColor as Number,
        sw as Number
    ) as Void {
        var rOut = ((w * 0.34) + 0.5).toNumber();
        if (rOut < 4) { rOut = 4; }
        var tx = ((w * 0.28) + 0.5).toNumber();
        var ty = ((h * 0.17) + 0.5).toNumber();
        var inW = w - 2 * tx;
        var inH = h - 2 * ty;
        var rIn = ((inW * 0.32) + 0.5).toNumber();
        if (rIn < 2) { rIn = 2; }

        if (sw <= 0) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x, y, w, h, rOut);
            dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x + tx, y + ty, inW, inH, rIn);
        } else {
            var rOutIn = rOut - sw;
            if (rOutIn < 2) { rOutIn = 2; }
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x, y, w, h, rOut);
            dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x + sw, y + sw, w - 2 * sw, h - 2 * sw, rOutIn);

            var rInOut = rIn + sw;
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x + tx - sw, y + ty - sw, inW + 2 * sw, inH + 2 * sw, rInOut);
            dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x + tx, y + ty, inW, inH, rIn);
        }
    }

    function scalePoly(pts as Array<Array<Number> >, x as Number, y as Number, w as Number, h as Number) as Array<Graphics.Point2D> {
        var n = pts.size();
        var out = new Array<Graphics.Point2D>[n];
        for (var i = 0; i < n; i++) {
            var p = pts[i] as Array<Number>;
            var px = x + ((p[0] * w) / 100.0 + 0.5).toNumber();
            var py = y + ((p[1] * h) / 100.0 + 0.5).toNumber();
            out[i] = [px, py];
        }
        return out;
    }

    function strokePoly(dc as Graphics.Dc, pts as Array<Graphics.Point2D>, sw as Number) as Void {
        var n = pts.size();
        if (n < 2) { return; }
        dc.setPenWidth(sw);
        var r = sw / 2;
        for (var i = 0; i < n; i++) {
            var a = pts[i];
            var b = pts[(i + 1) % n];
            dc.drawLine(a[0], a[1], b[0], b[1]);
            if (r > 0) {
                dc.fillCircle(a[0], a[1], r);
            }
        }
        dc.setPenWidth(1);
    }

    function getOuterPoly(d as Number) as Array<Array<Number> >? {
        if (d == 1) {
            return [
                [48, 0], [80, 0], [80, 100], [48, 100],
                [48, 25], [16, 37], [16, 17]
            ] as Array<Array<Number> >;
        } else if (d == 2) {
            return [
                [24, 0], [76, 0], [92, 6], [100, 16], [100, 34], [91, 46],
                [39, 82], [100, 82], [100, 100], [0, 100], [0, 82], [8, 71],
                [64, 34], [70, 27], [70, 21], [63, 17], [37, 17], [30, 22], [30, 30],
                [2, 30], [2, 16], [10, 6]
            ] as Array<Array<Number> >;
        } else if (d == 3) {
            return [
                [22, 0], [78, 0], [92, 6], [100, 17], [100, 35], [90, 46], [80, 50],
                [90, 54], [100, 65], [100, 83], [92, 94], [78, 100], [22, 100],
                [8, 94], [0, 82], [0, 70], [29, 70], [29, 78], [36, 83], [64, 83],
                [71, 78], [71, 64], [64, 59], [42, 59], [42, 41], [64, 41],
                [71, 36], [71, 22], [64, 17], [36, 17], [29, 22], [29, 30],
                [0, 30], [0, 18], [8, 6]
            ] as Array<Array<Number> >;
        } else if (d == 4) {
            return [
                [54, 0], [84, 0], [84, 62], [100, 62], [100, 80], [84, 80],
                [84, 100], [54, 100], [54, 80], [0, 80], [0, 61]
            ] as Array<Array<Number> >;
        } else if (d == 5) {
            return [
                [4, 0], [96, 0], [96, 18], [32, 18], [32, 37], [76, 37],
                [92, 43], [100, 54], [100, 83], [92, 94], [76, 100],
                [22, 100], [8, 94], [0, 82], [0, 70], [29, 70], [29, 78],
                [36, 83], [64, 83], [71, 78], [71, 60], [64, 55], [4, 55]
            ] as Array<Array<Number> >;
        } else if (d == 6) {
            return [
                [24, 0], [76, 0], [92, 6], [98, 18], [98, 28], [70, 28],
                [70, 21], [63, 17], [37, 17], [30, 22], [30, 41], [76, 41],
                [92, 47], [100, 58], [100, 83], [92, 94], [76, 100], [24, 100],
                [8, 94], [0, 83], [0, 17], [8, 6]
            ] as Array<Array<Number> >;
        } else if (d == 7) {
            return [
                [0, 0], [100, 0], [100, 19], [52, 100], [20, 100], [68, 19], [0, 19]
            ] as Array<Array<Number> >;
        } else if (d == 8) {
            return [
                [24, 0], [76, 0], [92, 6], [100, 17], [100, 38], [90, 48], [84, 50],
                [90, 52], [100, 62], [100, 83], [92, 94], [76, 100], [24, 100],
                [8, 94], [0, 83], [0, 62], [10, 52], [16, 50], [10, 48],
                [0, 38], [0, 17], [8, 6]
            ] as Array<Array<Number> >;
        } else if (d == 9) {
            return [
                [24, 0], [76, 0], [92, 6], [100, 17], [100, 83], [92, 94],
                [76, 100], [24, 100], [8, 94], [2, 82], [2, 72], [30, 72],
                [30, 79], [37, 83], [63, 83], [70, 78], [70, 59], [24, 59],
                [8, 53], [0, 42], [0, 17], [8, 6]
            ] as Array<Array<Number> >;
        }
        return null;
    }

    function getHole1Poly(d as Number) as Array<Array<Number> >? {
        if (d == 4) {
            return [
                [54, 24], [54, 62], [26, 62]
            ] as Array<Array<Number> >;
        } else if (d == 6) {
            return [
                [34, 58], [66, 58], [71, 63], [71, 78], [66, 83], [34, 83], [29, 78], [29, 63]
            ] as Array<Array<Number> >;
        } else if (d == 8) {
            return [
                [34, 17], [66, 17], [71, 22], [71, 36], [66, 41], [34, 41], [29, 36], [29, 22]
            ] as Array<Array<Number> >;
        } else if (d == 9) {
            return [
                [34, 17], [66, 17], [71, 22], [71, 37], [66, 42], [34, 42], [29, 37], [29, 22]
            ] as Array<Array<Number> >;
        }
        return null;
    }

    function getHole2Poly(d as Number) as Array<Array<Number> >? {
        if (d == 8) {
            return [
                [34, 59], [66, 59], [71, 64], [71, 78], [66, 83], [34, 83], [29, 78], [29, 64]
            ] as Array<Array<Number> >;
        }
        return null;
    }
}
