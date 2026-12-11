import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Renders bold rounded-geometric digital clock digits (0-9) in either
// SOLID mode (hours) or artifact-free OUTLINED/HOLLOW mode (minutes & AMOLED AOD)
// using exact normal-offset inset polygons (no drawLine/fillCircle join artifacts).
module ApexRingDigits {

    // 4-slot polygon cache (eliminates ~70 Math.sqrt + array allocations per frame when time hasn't changed)
    // Each entry: [keyString, outerP2D, insetOuterP2D, h1P2D, h1OutP2D, h2P2D, h2OutP2D]
    var _polyCache as Array<Array<Object?>?> = [null, null, null, null] as Array<Array<Object?>?>;
    var _nextSlot as Number = 0;

    function resetSlotCursor() as Void {
        _nextSlot = 0;
    }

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
        var slot = _nextSlot;
        _nextSlot = (slot + 1) & 3;

        if (digit == 0) {
            drawZero(dc, x, y, w, h, color, bgColor, strokeW);
            return;
        }

        // Fast integer signature key (no String allocation!)
        var sig = (((digit * 512 + x) * 512 + y) * 32 + strokeW);
        var cached = _polyCache[slot];
        if (cached == null || (cached[0] as Number) != sig) {
            var outer = getOuterPoly(digit);
            if (outer == null) { return; }
            var hole1 = getHole1Poly(digit);
            var hole2 = getHole2Poly(digit);
            var outerPts = scalePolyF(outer, x, y, w, h);
            var outerP2D = toPoint2D(outerPts);
            var insetOuterP2D = null as Array<Graphics.Point2D>?;
            var h1P2D = null as Array<Graphics.Point2D>?;
            var h1OutP2D = null as Array<Graphics.Point2D>?;
            var h2P2D = null as Array<Graphics.Point2D>?;
            var h2OutP2D = null as Array<Graphics.Point2D>?;

            if (strokeW > 0) {
                var swF = strokeW.toFloat();
                insetOuterP2D = toPoint2D(insetPoly(outerPts, swF));
                if (hole1 != null) {
                    var h1 = scalePolyF(hole1, x, y, w, h);
                    h1OutP2D = toPoint2D(insetPoly(h1, -swF));
                    h1P2D = toPoint2D(h1);
                }
                if (hole2 != null) {
                    var h2 = scalePolyF(hole2, x, y, w, h);
                    h2OutP2D = toPoint2D(insetPoly(h2, -swF));
                    h2P2D = toPoint2D(h2);
                }
            } else {
                if (hole1 != null) { h1P2D = toPoint2D(scalePolyF(hole1, x, y, w, h)); }
                if (hole2 != null) { h2P2D = toPoint2D(scalePolyF(hole2, x, y, w, h)); }
            }
            cached = [sig, outerP2D, insetOuterP2D, h1P2D, h1OutP2D, h2P2D, h2OutP2D] as Array<Object?>;
            _polyCache[slot] = cached;
        }

        if (strokeW <= 0) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(cached[1] as Array<Graphics.Point2D>);
            if (cached[3] != null) {
                dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(cached[3] as Array<Graphics.Point2D>);
            }
            if (cached[5] != null) {
                dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(cached[5] as Array<Graphics.Point2D>);
            }
        } else {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(cached[1] as Array<Graphics.Point2D>);
            dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(cached[2] as Array<Graphics.Point2D>);
            if (cached[4] != null && cached[3] != null) {
                dc.setColor(color, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(cached[4] as Array<Graphics.Point2D>);
                dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(cached[3] as Array<Graphics.Point2D>);
            }
            if (cached[6] != null && cached[5] != null) {
                dc.setColor(color, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(cached[6] as Array<Graphics.Point2D>);
                dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon(cached[5] as Array<Graphics.Point2D>);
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

    function scalePolyF(pts as Array<Array<Number> >, x as Number, y as Number, w as Number, h as Number) as Array<Array<Float> > {
        var n = pts.size();
        var out = new Array<Array<Float> >[n];
        var xf = x.toFloat();
        var yf = y.toFloat();
        var wf = w.toFloat();
        var hf = h.toFloat();
        for (var i = 0; i < n; i++) {
            var p = pts[i] as Array<Number>;
            out[i] = [xf + (p[0] * wf) / 100.0, yf + (p[1] * hf) / 100.0] as Array<Float>;
        }
        return out;
    }

    // Offsets a clockwise polygon (y-down screen coords) inward by distance d (negative = outward)
    function insetPoly(pts as Array<Array<Float> >, d as Float) as Array<Array<Float> > {
        var n = pts.size();
        var out = new Array<Array<Float> >[n];
        var maxScale = (d >= 0.0) ? (d * 2.2) : (-d * 2.2);
        for (var i = 0; i < n; i++) {
            var p0 = pts[(i - 1 + n) % n] as Array<Float>;
            var p1 = pts[i] as Array<Float>;
            var p2 = pts[(i + 1) % n] as Array<Float>;

            var dx1 = p1[0] - p0[0];
            var dy1 = p1[1] - p0[1];
            var l1 = Math.sqrt(dx1 * dx1 + dy1 * dy1).toFloat();

            var dx2 = p2[0] - p1[0];
            var dy2 = p2[1] - p1[1];
            var l2 = Math.sqrt(dx2 * dx2 + dy2 * dy2).toFloat();

            if (l1 < 0.001 || l2 < 0.001) {
                out[i] = [p1[0], p1[1]] as Array<Float>;
                continue;
            }

            var nx1 = -dy1 / l1;
            var ny1 = dx1 / l1;
            var nx2 = -dy2 / l2;
            var ny2 = dx2 / l2;

            var bx = nx1 + nx2;
            var by = ny1 + ny2;
            var bl = Math.sqrt(bx * bx + by * by).toFloat();

            if (bl < 0.001) {
                out[i] = [p1[0] + nx1 * d, p1[1] + ny1 * d] as Array<Float>;
            } else {
                bx /= bl;
                by /= bl;
                var denom = bx * nx1 + by * ny1;
                if (denom >= 0.0 && denom < 0.35) { denom = 0.35; }
                else if (denom < 0.0 && denom > -0.35) { denom = -0.35; }
                var sc = d / denom;
                if (sc > maxScale) { sc = maxScale; }
                else if (sc < -maxScale) { sc = -maxScale; }
                out[i] = [p1[0] + bx * sc, p1[1] + by * sc] as Array<Float>;
            }
        }
        return out;
    }

    function toPoint2D(pts as Array<Array<Float> >) as Array<Graphics.Point2D> {
        var n = pts.size();
        var out = new Array<Graphics.Point2D>[n];
        for (var i = 0; i < n; i++) {
            var p = pts[i] as Array<Float>;
            out[i] = [(p[0] + 0.5).toNumber(), (p[1] + 0.5).toNumber()];
        }
        return out;
    }

    function getOuterPoly(d as Number) as Array<Array<Number> >? {
        if (d == 1) {
            return [
                [48, 0], [80, 0], [80, 100], [48, 100],
                [48, 25], [16, 37], [16, 17]
            ] as Array<Array<Number> >;
        } else if (d == 2) {
            return [
                [22, 0], [78, 0], [93, 6], [100, 17], [100, 34], [91, 46],
                [40, 82], [100, 82], [100, 100], [0, 100], [0, 82], [9, 71],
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
                [54, 30], [54, 62], [31, 62]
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
