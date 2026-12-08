package funkin.mobile;

import flixel.FlxG;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxRect;
import flixel.util.FlxColor;

/**
 * Builds the on-screen touch button layouts.
 *
 * Ported from the official V-Slice `FunkinHitbox`, with the 5 preset schemes:
 * - Arrows
 * - Four Lanes
 * - Double Thumb Triangle
 * - Double Thumb Square
 * - Double Thumb DPad
 *
 * There is no drag-to-reposition editor, exactly like the official game - the layout
 * is picked from these presets and saved as an index.
 */
class MobileHitbox extends FlxSpriteGroup
{
	/** Names of the schemes, in the order they're shown in the options menu. */
	public static final SCHEME_NAMES:Array<String> = ["Arrows", "Four Lanes", "Double Thumb Triangle", "Double Thumb Square", "Double Thumb DPad"];

	/** Colors of the 4 directions (left, down, up, right), taken from the official game. */
	public static final COLORS:Array<FlxColor> = [0xFFC34B9A, 0xFF00FFFF, 0xFF12FB06, 0xFFF9393F];

	/** Every zone currently in the layout. */
	public var zones:Array<MobileTouchZone> = [];

	public var schemeIndex:Int = 0;
	public var opacity:Float = MobileTouchZone.BASE_ALPHA;

	public function new()
	{
		super();
		scrollFactor.set();
	}

	/**
	 * Throws away the current layout and builds the requested one.
	 * @param arrowRects receptor rectangles (game space), only used by the "Arrows" scheme.
	 */
	public function rebuild(schemeIndex:Int, opacity:Float, keyCount:Int, ?arrowRects:Array<FlxRect>):Void
	{
		for (zone in zones)
		{
			remove(zone);
			zone.destroy();
		}
		zones = [];

		this.schemeIndex = schemeIndex;
		this.opacity = opacity;

		// every scheme except the generic lanes is built for exactly 4 keys
		if (keyCount != 4)
		{
			buildFourLanes(opacity, keyCount);
			return;
		}

		switch (schemeIndex)
		{
			case 0:
				buildArrows(opacity, keyCount, arrowRects != null ? arrowRects : defaultArrowRects());
			case 1:
				buildFourLanes(opacity, keyCount);
			case 2:
				buildDoubleThumbTriangle(opacity, keyCount);
			case 3:
				buildDoubleThumbSquare(opacity, keyCount);
			case 4:
				buildDoubleThumbDPad(opacity, keyCount);
			default:
				buildArrows(opacity, keyCount, defaultArrowRects());
		}
	}

	function defaultArrowRects():Array<FlxRect>
	{
		var result:Array<FlxRect> = [];
		var width:Float = FlxG.width / 4;
		for (i in 0...4)
			result.push(FlxRect.get(i * width, 0, width, FlxG.height));
		return result;
	}

	function addZone(zone:MobileTouchZone):MobileTouchZone
	{
		add(zone);
		zones.push(zone);
		return zone;
	}

	inline function controlFor(dir:Int, keyCount:Int):String
	{
		return keyCount == 4 ? ["NOTE_LEFT", "NOTE_DOWN", "NOTE_UP", "NOTE_RIGHT"][dir] : keyCount + "k" + dir;
	}

	function addLane(x:Float, y:Float, width:Float, height:Float, dir:Int, keyCount:Int, gradient:Bool = true, label:Bool = true):Void
	{
		var graphic = MobileTouchZone.makeLaneGraphic(Std.int(width), Std.int(height), COLORS[dir], gradient, label);
		addZone(new MobileTouchZone(x, y, controlFor(dir, keyCount), graphic, null, 0, opacity));
	}

	function addTriangle(x:Float, y:Float, width:Float, height:Float, dir:Int, keyCount:Int, gradient:Bool = true):Void
	{
		var graphic = MobileTouchZone.makeTriangleGraphic(Std.int(width), Std.int(height), dir, COLORS[dir], gradient);
		addZone(new MobileTouchZone(x, y, controlFor(dir, keyCount), graphic, MobileTouchZone.triangleVertices(width, height, dir), 0, opacity));
	}

	function addCircle(x:Float, y:Float, radius:Float, outline:Int, dir:Int, keyCount:Int):Void
	{
		var graphic = MobileTouchZone.makeCircleGraphic(radius, outline, COLORS[dir]);
		var zone = new MobileTouchZone(x, y, controlFor(dir, keyCount), graphic, null, radius, opacity);
		addZone(zone);
	}

	// ---------------------------------------------------------------------
	// Schemes
	// ---------------------------------------------------------------------

	/**
	 * 4 tall columns sitting on top of the player's receptors, each with a direction marker.
	 */
	function buildArrows(opacity:Float, keyCount:Int, arrowRects:Array<FlxRect>):Void
	{
		for (dir in 0...4)
		{
			var rect:FlxRect = (arrowRects != null && dir < arrowRects.length) ? arrowRects[dir] : null;
			if (rect == null)
			{
				var fallback:Float = FlxG.width / 4;
				rect = FlxRect.get(dir * fallback, 0, fallback, FlxG.height);
			}

			var columnWidth:Int = Math.floor(rect.width * 1.35);
			var columnX:Float = rect.x + rect.width * 0.5 - columnWidth * 0.5;
			var markerY:Float = rect.y + rect.height * 0.5;

			var graphic = MobileTouchZone.makeArrowColumnGraphic(columnWidth, FlxG.height, COLORS[dir], markerY, dir);
			addZone(new MobileTouchZone(columnX, 0, controlFor(dir, keyCount), graphic, null, 0, opacity));
		}
	}

	/**
	 * 4 full-height lanes splitting the screen in quarters.
	 */
	function buildFourLanes(opacity:Float, keyCount:Int):Void
	{
		var count:Int = keyCount < 1 ? 4 : keyCount;
		var hintWidth:Int = Math.floor(FlxG.width / count);

		for (dir in 0...count)
			addLane(dir * hintWidth, 0, hintWidth, FlxG.height, dir, count, true, true);
	}

	/**
	 * Two clusters of triangles, one for each thumb.
	 */
	function buildDoubleThumbTriangle(opacity:Float, keyCount:Int):Void
	{
		var screenHalf:Int = Math.floor(FlxG.width / 2);

		for (i in 0...2)
		{
			var xOffset:Int = (i == 1) ? screenHalf : 0;

			addTriangle(xOffset, 0, Math.floor(FlxG.width / 4), FlxG.height, 0, keyCount);
			addTriangle(xOffset, FlxG.height / 2, Math.floor(FlxG.width / 2), Math.floor(FlxG.height / 2), 1, keyCount);
			addTriangle(xOffset, 0, Math.floor(FlxG.width / 2), Math.floor(FlxG.height / 2), 2, keyCount);
			addTriangle(xOffset + Math.floor(FlxG.width / 4), 0, Math.floor(FlxG.width / 4), FlxG.height, 3, keyCount);
		}
	}

	/**
	 * Two clusters of rectangles, one for each thumb.
	 */
	function buildDoubleThumbSquare(opacity:Float, keyCount:Int):Void
	{
		var screenHalf:Int = Math.floor(FlxG.width / 2);
		var hintWidth:Int = Math.floor((FlxG.width / 4) / 2);
		var hintHeight:Int = FlxG.height;
		var boxWidth:Int = Math.floor(hintWidth * 2);
		var boxHeight:Int = Math.floor(hintHeight / 2);

		for (i in 0...2)
		{
			var xOffset:Int = (i == 1) ? screenHalf : 0;

			for (dir in 0...4)
			{
				if (dir == 1 || dir == 2)
					addLane(xOffset + hintWidth, (dir == 1) ? boxHeight : 0, boxWidth, boxHeight, dir, keyCount, false, false);
				else
					addLane(xOffset + (dir == 0 ? 0 : hintWidth + boxWidth), 0, hintWidth, hintHeight, dir, keyCount, false, false);
			}
		}
	}

	/**
	 * Two circular d-pads, one in the bottom left, one in the bottom right.
	 */
	function buildDoubleThumbDPad(opacity:Float, keyCount:Int):Void
	{
		var hintSize:Int = 75;
		var outlineThickness:Int = 5;
		var angles:Array<Float> = [Math.PI, Math.PI / 2, Math.PI * 1.5, 0];
		var zoneRadius:Int = 115;

		for (i in 0...2)
		{
			for (dir in 0...4)
			{
				var xPos:Float = ((i == 1) ? FlxG.width - (hintSize * 4) : hintSize * 2) + Math.cos(angles[dir]) * zoneRadius;
				var yPos:Float = (FlxG.height - (hintSize * 3.75)) + Math.sin(angles[dir]) * zoneRadius;

				addCircle(xPos, yPos, hintSize, outlineThickness, dir, keyCount);
			}
		}
	}
}
