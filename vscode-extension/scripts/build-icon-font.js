// Builds a single-glyph WOFF font (`maxon-icons.woff`) used for the
// `maxon-logo` codicon. Uses opentype.js so we get direct control over
// contour winding direction — TrueType uses the nonzero fill rule, so the
// outer contour and the inner "hole" contour must wind opposite directions
// or the hole won't cut.
//
// Run with:  node scripts/build-icon-font.js
//
// The .woff is committed; this script only needs to run when the glyph
// design changes.

const fs = require('fs');
const path = require('path');
const opentype = require('opentype.js');

// Glyph design grid: 1000 units. Authored in top-left coords, then flipped
// to font coords (origin bottom-left) at emission time.
const UNITS_PER_EM = 1000;

const CENTER = UNITS_PER_EM / 2;

// The 8-point star of the SVG logo: tips at OUTER_RADIUS, notches at
// OUTER_RADIUS × the SVG's 5.8 / 7.4, outlined RING_WIDTH thick.
const STAR = { points: 8, outerRadius: 480, innerRadius: 376, ringWidth: 80 };

// The "M" shrinks about the centre to clear the star's notches.
const M_SCALE = 0.85;

const M_POINTS = [
	[250, 690], [250, 310], [350, 310],
	[500, 540], [650, 310], [750, 310],
	[750, 690], [670, 690], [670, 450],
	[540, 650], [460, 650], [330, 450],
	[330, 690],
];

// Visually clockwise in top-left coords, starting at the top tip.
function starPoints({ points, outerRadius, innerRadius }) {
	const result = [];
	for (let i = 0; i < 2 * points; i++) {
		const angle = -Math.PI / 2 + (i * Math.PI) / points;
		const radius = i % 2 === 0 ? outerRadius : innerRadius;
		result.push([CENTER + radius * Math.cos(angle), CENTER + radius * Math.sin(angle)]);
	}
	return result;
}

// Moves every edge of a visually clockwise polygon `width` inward and joins
// neighbouring edges at their intersection.
function insetPolygon(points, width) {
	const lines = points.map((a, i) => {
		const b = points[(i + 1) % points.length];
		const length = Math.hypot(b[0] - a[0], b[1] - a[1]);
		const nx = -(b[1] - a[1]) / length;
		const ny = (b[0] - a[0]) / length;
		return { a: [a[0] + nx * width, a[1] + ny * width], d: [b[0] - a[0], b[1] - a[1]] };
	});
	return lines.map((current, i) => {
		const previous = lines[(i + lines.length - 1) % lines.length];
		const cross = previous.d[0] * current.d[1] - previous.d[1] * current.d[0];
		if (cross === 0) throw new Error(`insetPolygon: edges ${i - 1} and ${i} are parallel`);
		const t = ((current.a[0] - previous.a[0]) * current.d[1] - (current.a[1] - previous.a[1]) * current.d[0]) / cross;
		return [previous.a[0] + previous.d[0] * t, previous.a[1] + previous.d[1] * t];
	});
}

const outerStar = starPoints(STAR);

// Each contour is a list of [x, y] points in top-left coordinates. The
// `cw` flag describes the *visual* winding (in top-left coords). Y-flipping
// to font coords reverses the visual direction, so during emission we
// reverse points when needed to land at the TrueType convention:
// outer contours CCW in font coords, hole contours CW in font coords.
const CONTOURS = [
	{ cw: true, points: outerStar },
	{ cw: false, points: insetPolygon(outerStar, STAR.ringWidth) },
	{
		cw: true,
		points: M_POINTS.map(([x, y]) => [CENTER + (x - CENTER) * M_SCALE, CENTER + (y - CENTER) * M_SCALE]),
	},
];

function buildPath() {
	const p = new opentype.Path();
	for (const contour of CONTOURS) {
		// Flip Y to font coords (origin bottom-left). The flip reverses
		// visual winding: a contour that was CW in top-left coords ends
		// up CCW in font coords, and vice versa.
		//
		// PostScript convention: outer = CW, hole = CCW (in font coords).
		// TrueType convention: outer = CCW, hole = CW (in font coords).
		// Both rasterizers (Chromium/Skia included) honor TrueType
		// convention for .ttf/.woff. So we want outer CCW in font coords.
		// After Y-flip, a top-left CW contour is already CCW in font
		// coords — so reverse outer contours, leave holes alone.
		let pts = contour.points.map(([x, y]) => [x, UNITS_PER_EM - y]);
		if (contour.cw) pts = pts.slice().reverse();

		const [x0, y0] = pts[0];
		p.moveTo(x0, y0);
		for (let i = 1; i < pts.length; i++) {
			p.lineTo(pts[i][0], pts[i][1]);
		}
		p.close();
	}
	return p;
}

const notdef = new opentype.Glyph({
	name: '.notdef',
	unicode: 0,
	advanceWidth: UNITS_PER_EM,
	path: new opentype.Path(),
});

const logo = new opentype.Glyph({
	name: 'maxon-logo',
	unicode: 0xE000,
	advanceWidth: UNITS_PER_EM,
	path: buildPath(),
});

const font = new opentype.Font({
	familyName: 'maxon-icons',
	styleName: 'Regular',
	unitsPerEm: UNITS_PER_EM,
	ascender: UNITS_PER_EM,
	descender: 0,
	glyphs: [notdef, logo],
});

const ttfBuffer = Buffer.from(font.toArrayBuffer());

// Convert TTF → WOFF.
const ttf2woff = require('ttf2woff');
const woffBuffer = Buffer.from(ttf2woff(ttfBuffer).buffer);

const outDir = path.join(__dirname, '..', 'icons');
fs.mkdirSync(outDir, { recursive: true });
const outPath = path.join(outDir, 'maxon-icons.woff');
fs.writeFileSync(outPath, woffBuffer);
console.log(`Wrote ${outPath} (${woffBuffer.length} bytes)`);
