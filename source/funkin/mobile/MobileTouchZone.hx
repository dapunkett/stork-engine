package funkin.mobile;

import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxColor;
import openfl.display.BitmapData;
import openfl.display.GradientType;
import openfl.display.InterpolationMethod;
import openfl.display.SpreadMethod;
import openfl.display.Shape;
import openfl.geom.Matrix;

/**
 * A single on-screen touch zone.
 *
 * Zones don't handle input themselves, `MobileControls` owns the touch-point -> zone
 * relationship and only asks the zone if a point is inside of it (`hits()`).
 *
 * The geometry can be a plain rectangle (default), a circle (`radius > 0`) or an
 * arbitrary polygon (`polygon`), exactly like the official V-Slice `FunkinButton`.
 */
class MobileTouchZone extends FlxSprite
{
	/** Alpha used when the zone is idle. */
	public static inline var BASE_ALPHA:Float = 0.3;

	/** Which control this zone presses (ex: `NOTE_LEFT`, `4k0`, `__PAUSE__`). */
	public var control:String = "";

	/** Optional polygon hitbox, stored as `[x1, y1, x2, y2, ...]`, relative to the zone's top-left. */
	public var polygon:Null<Array<Float>> = null;

	/** Optional circular hitbox radius (relative to the zone's center). */
	public var radius:Float = 0;

	/**
	 * Extra hitbox width added on the left / right side of the zone.
	 *
	 * The graphic never moves or resizes - only the touch area grows. The
	 * "Arrows" scheme uses this to fill the gap between two adjacent arrows so
	 * a single press landing in that gap registers both notes of a jump.
	 */
	public var hitboxPadLeft:Float = 0;
	public var hitboxPadRight:Float = 0;

	/** Whether the zone is currently being held down. */
	public var isDown:Bool = false;

	/** The alpha the zone rests at. */
	public var baseAlpha:Float = BASE_ALPHA;

	/**
	 * When true the zone doesn't flash its alpha while pressed, it plays its
	 * `hold`/`idle` frame animations instead (used by the official pause button,
	 * which swaps to the `pause0005` frame while held).
	 */
	public var animatedPress:Bool = false;

	public function new(X:Float = 0, Y:Float = 0, control:String = "", graphic:FlxGraphic, ?polygon:Array<Float>, radius:Float = 0, alpha:Float = MobileTouchZone.BASE_ALPHA)
	{
		super(X, Y);

		this.control = control;
		this.polygon = polygon;
		this.radius = radius;
		this.baseAlpha = alpha;

		if (graphic != null) loadGraphic(graphic);

		scrollFactor.set();
		solid = false;
		immovable = true;
		#if FLX_DEBUG
		ignoreDrawDebug = true;
		#end

		this.alpha = alpha;
	}

	/**
	 * Point collision test. `px`/`py` are in game coordinates (the same space `getGamePosition()` returns).
	 */
	public function hits(px:Float, py:Float):Bool
	{
		if (polygon != null && polygon.length >= 6 && polygon.length % 2 == 0)
			return pointInPolygon(polygon, px - x, py - y);

		if (radius > 0)
		{
			var dx:Float = px - (x + width * 0.5);
			var dy:Float = py - (y + height * 0.5);
			return dx * dx + dy * dy <= radius * radius;
		}

		return px >= x - hitboxPadLeft && px <= x + width + hitboxPadRight && py >= y && py <= y + height;
	}

	/**
	 * Updates the visual pressed state of the zone.
	 */
	public function setDown(value:Bool):Void
	{
		if (isDown == value) return;
		isDown = value;

		if (animatedPress)
		{
			// the confirm animation owns the button until it finishes - the
			// ownership bookkeeping re-runs setDown every frame and would
			// otherwise stomp it back to `hold`/`idle`
			if (animation != null && animation.name == "confirm" && !animation.finished) return;
			if (animation != null) animation.play(value ? "hold" : "idle");
			return;
		}

		alpha = value ? Math.min(1, baseAlpha + 0.4) : baseAlpha;
	}

	static function pointInPolygon(vertices:Array<Float>, px:Float, py:Float):Bool
	{
		var inside:Bool = false;
		var count:Int = Std.int(vertices.length / 2);
		var j:Int = count - 1;

		for (i in 0...count)
		{
			var xi:Float = vertices[i * 2];
			var yi:Float = vertices[i * 2 + 1];
			var xj:Float = vertices[j * 2];
			var yj:Float = vertices[j * 2 + 1];

			if ((yi > py) != (yj > py) && px < (xj - xi) * (py - yi) / (yj - yi) + xi)
				inside = !inside;

			j = i;
		}

		return inside;
	}

	// ---------------------------------------------------------------------
	// Graphic factories (ported from the official V-Slice `FunkinHitbox`)
	// ---------------------------------------------------------------------

	static inline function toGraphic(shape:Shape, width:Int, height:Int):FlxGraphic
	{
		var graphicData:BitmapData = new BitmapData(width, height, true, 0);
		graphicData.draw(shape);
		return FlxGraphic.fromBitmapData(graphicData, false, null, false);
	}

	/**
	 * A vertical lane, optionally with the darker gradient "label" bars on the top and bottom.
	 */
	public static function makeLaneGraphic(width:Int, height:Int, color:FlxColor, gradient:Bool = true, label:Bool = true):FlxGraphic
	{
		var shape:Shape = new Shape();

		if (gradient)
		{
			var matrix:Matrix = new Matrix();
			matrix.createGradientBox(width, height, 0, 0, 0);
			shape.graphics.beginGradientFill(GradientType.RADIAL, [color.rgb, color.rgb], [0, color.alphaFloat], [60, 255], matrix,
				SpreadMethod.PAD, InterpolationMethod.RGB, 0);
		}
		else
		{
			shape.graphics.beginFill(color.rgb, color.alphaFloat);
		}

		shape.graphics.drawRect(0, 0, width, height);
		shape.graphics.endFill();

		if (label)
		{
			var labelHeight:Int = Math.floor(height * 0.035);

			var topMatrix:Matrix = new Matrix();
			topMatrix.createGradientBox(width, labelHeight, Math.PI / 2, 0, 0);
			shape.graphics.beginGradientFill(GradientType.LINEAR, [color.rgb, color.rgb], [color.alphaFloat, 0], [0, 255], topMatrix);
			shape.graphics.drawRect(0, 0, width, labelHeight);
			shape.graphics.endFill();

			var bottomMatrix:Matrix = new Matrix();
			bottomMatrix.createGradientBox(width, labelHeight, Math.PI / 2, 0, height - labelHeight);
			shape.graphics.beginGradientFill(GradientType.LINEAR, [color.rgb, color.rgb], [0, color.alphaFloat], [0, 255], bottomMatrix);
			shape.graphics.drawRect(0, height - labelHeight, width, labelHeight);
			shape.graphics.endFill();
		}

		return toGraphic(shape, width, height);
	}

	/**
	 * A directional triangle, used by the "Double Thumb Triangle" scheme.
	 */
	public static function makeTriangleGraphic(width:Int, height:Int, facing:Int, color:FlxColor, gradient:Bool = true):FlxGraphic
	{
		var shape:Shape = new Shape();

		if (gradient)
		{
			var matrix:Matrix = new Matrix();
			matrix.createGradientBox(width, height, 0, 0, 0);
			shape.graphics.beginGradientFill(GradientType.RADIAL, [color.rgb, color.rgb], [0, color.alphaFloat], [60, 255], matrix,
				SpreadMethod.PAD, InterpolationMethod.RGB, 0);
		}
		else
		{
			shape.graphics.beginFill(color.rgb, color.alphaFloat);
		}

		var v:Array<Float> = triangleVertices(width, height, facing);
		shape.graphics.moveTo(v[0], v[1]);
		shape.graphics.lineTo(v[2], v[3]);
		shape.graphics.lineTo(v[4], v[5]);
		shape.graphics.endFill();

		return toGraphic(shape, width, height);
	}

	/**
	 * A circle with a bright outline, used by the "Double Thumb DPad" scheme.
	 */
	public static function makeCircleGraphic(radius:Float, outlineThickness:Int, color:FlxColor):FlxGraphic
	{
		var brightColor:FlxColor = color;
		brightColor.brightness += 0.6;

		if (color.brightness >= 0.75) color.alphaFloat -= color.brightness * 0.35;

		var shape:Shape = new Shape();
		shape.graphics.beginFill(color.rgb, color.alphaFloat);
		shape.graphics.lineStyle(outlineThickness, brightColor.rgb, brightColor.alpha);
		shape.graphics.drawCircle(radius, radius, radius);
		shape.graphics.endFill();

		var matrix:Matrix = new Matrix();
		matrix.translate(outlineThickness, outlineThickness);

		var size:Int = Math.floor((radius + outlineThickness) * 2);
		var graphicData:BitmapData = new BitmapData(size, size, true, 0);
		graphicData.draw(shape, matrix);
		return FlxGraphic.fromBitmapData(graphicData, false, null, false);
	}

	/**
	 * A full height lane with a white arrow marker sitting on top of the receptor,
	 * used by the "Arrows" scheme.
	 */
	public static function makeArrowColumnGraphic(width:Int, height:Int, color:FlxColor, arrowCenterY:Float, facing:Int):FlxGraphic
	{
		var shape:Shape = new Shape();

		var matrix:Matrix = new Matrix();
		matrix.createGradientBox(width, height, 0, 0, 0);
		shape.graphics.beginGradientFill(GradientType.RADIAL, [color.rgb, color.rgb], [0, color.alphaFloat], [60, 255], matrix, SpreadMethod.PAD,
			InterpolationMethod.RGB, 0);
		shape.graphics.drawRect(0, 0, width, height);
		shape.graphics.endFill();

		// white direction marker
		var arrowWidth:Float = Math.min(width * 0.6, 72);
		var arrowHeight:Float = arrowWidth * 0.8;
		var cx:Float = width * 0.5;
		var cy:Float = arrowCenterY;
		var left:Float = cx - arrowWidth * 0.5;
		var top:Float = cy - arrowHeight * 0.5;

		shape.graphics.beginFill(0xFFFFFF, 0.85);

		switch (facing)
		{
			case 0: // LEFT
				shape.graphics.moveTo(left, cy);
				shape.graphics.lineTo(left + arrowWidth, top);
				shape.graphics.lineTo(left + arrowWidth, top + arrowHeight);
			case 1: // DOWN
				shape.graphics.moveTo(cx, top + arrowHeight);
				shape.graphics.lineTo(left, top);
				shape.graphics.lineTo(left + arrowWidth, top);
			case 2: // UP
				shape.graphics.moveTo(cx, top);
				shape.graphics.lineTo(left, top + arrowHeight);
				shape.graphics.lineTo(left + arrowWidth, top + arrowHeight);
			case 3: // RIGHT
				shape.graphics.moveTo(left + arrowWidth, cy);
				shape.graphics.lineTo(left, top);
				shape.graphics.lineTo(left, top + arrowHeight);
			default:
				shape.graphics.drawRect(left, top, arrowWidth, arrowHeight);
		}

		shape.graphics.endFill();

		return toGraphic(shape, width, height);
	}

	/**
	 * A big chunky arrow button, used by the official "Arrows" scheme
	 * (V-Slice `FunkinHitbox` `createHintTransparentNote` equivalent).
	 */
	public static function makeArrowButtonGraphic(width:Int, height:Int, color:FlxColor, facing:Int):FlxGraphic
	{
		var shape:Shape = new Shape();

		// dark rounded backdrop so the button reads as a button on any stage
		shape.graphics.beginFill(0x000000, 0.55);
		shape.graphics.drawRoundRect(0, 0, width, height, height * 0.18, height * 0.18);
		shape.graphics.endFill();

		// FNF style chunky arrow, authored pointing right then rotated per direction
		var base:Array<Float> = [
			0.00, 0.30,
			0.52, 0.30,
			0.52, 0.06,
			1.00, 0.50,
			0.52, 0.94,
			0.52, 0.70,
			0.00, 0.70
		];
		var angle:Float = switch (facing)
		{
			case 0: Math.PI; // LEFT
			case 1: Math.PI / 2; // DOWN
			case 2: -Math.PI / 2; // UP
			default: 0; // RIGHT
		};
		var cos:Float = Math.cos(angle);
		var sin:Float = Math.sin(angle);
		var cx:Float = width * 0.5;
		var cy:Float = height * 0.5;
		var scale:Float = Math.min(width, height) * 0.86;

		shape.graphics.lineStyle(Math.max(4, scale * 0.1), 0xFFFFFF, 1);
		shape.graphics.beginFill(color.rgb, 1);
		var firstX:Float = 0;
		var firstY:Float = 0;
		for (i in 0...Std.int(base.length / 2))
		{
			var nx:Float = base[i * 2] - 0.5;
			var ny:Float = base[i * 2 + 1] - 0.5;
			var rx:Float = cx + (nx * cos - ny * sin) * scale;
			var ry:Float = cy + (nx * sin + ny * cos) * scale;
			if (i == 0)
			{
				firstX = rx;
				firstY = ry;
				shape.graphics.moveTo(rx, ry);
			}
			else shape.graphics.lineTo(rx, ry);
		}
		// openfl Graphics has no closePath, close the outline manually
		shape.graphics.lineTo(firstX, firstY);
		shape.graphics.endFill();

		return toGraphic(shape, width, height);
	}

	/**
	 * The small pause button in the top right corner.
	 */
	public static function makePauseGraphic(size:Int):FlxGraphic
	{
		var shape:Shape = new Shape();
		var barWidth:Float = size * 0.16;
		var gap:Float = size * 0.12;
		var barHeight:Float = size * 0.42;
		var startY:Float = (size - barHeight) * 0.5;

		shape.graphics.beginFill(0x000000, 0.55);
		shape.graphics.drawRoundRect(0, 0, size, size, size * 0.25, size * 0.25);
		shape.graphics.endFill();

		shape.graphics.beginFill(0xFFFFFF, 0.9);
		shape.graphics.drawRect(size * 0.5 - gap * 0.5 - barWidth, startY, barWidth, barHeight);
		shape.graphics.drawRect(size * 0.5 + gap * 0.5, startY, barWidth, barHeight);
		shape.graphics.endFill();

		return toGraphic(shape, size, size);
	}

	/**
	 * Triangle vertices, matching the official `getTriangleVertices()`.
	 * @param facing 0 = left, 1 = down, 2 = up, 3 = right
	 */
	public static function triangleVertices(width:Float, height:Float, facing:Int):Array<Float>
	{
		// the official code swaps UP and DOWN before building the vertices
		return switch (facing)
		{
			case 2: // UP -> treated as DOWN
				[0.0, 0.0, width, 0.0, width * 0.5, height];
			case 1: // DOWN -> treated as UP
				[width * 0.5, 0.0, 0.0, height, width, height];
			case 0: // LEFT
				[0.0, 0.0, width, height * 0.5, 0.0, height];
			case 3: // RIGHT
				[width, 0.0, 0.0, height * 0.5, width, height];
			default:
				[0.0, 0.0, width, 0.0, width, height];
		}
	}
}
