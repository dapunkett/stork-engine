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
	 * On mobile the touch zones stay fully tappable, but their graphics are not
	 * drawn - the receptors and the notes themselves show where to tap.
	 * Desktop builds (used to preview the schemes) keep drawing them.
	 */
	override public function draw():Void
	{
		#if mobile
		return;
		#else
		super.draw();
		#end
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
	 * The official "Arrows" scheme: 4 big arrow buttons sitting on the player's
	 * receptors at the bottom of the screen.
	 *
	 * Mirrors the V-Slice `FunkinHitboxControlSchemes.Arrows` layout:
	 * 146x149 buttons, 80px apart, horizontally centered, hugging the bottom.
	 * `MobileControls.followReceptors()` keeps them glued to the receptors,
	 * exactly like `FunkinHint.follow()` does in the official game.
	 */
	function buildArrows(opacity:Float, keyCount:Int, arrowRects:Array<FlxRect>):Void
	{
		var hintWidth:Int = 146;
		var hintHeight:Int = 149;
		var noteSpacing:Int = 80;

		// shrink the buttons when the receptors sit closer together than they are wide
		if (arrowRects != null && arrowRects.length >= 2)
		{
			var spacing:Float = arrowRects[1].x - arrowRects[0].x;
			if (spacing > 20)
			{
				hintWidth = Std.int(Math.min(hintWidth, spacing - 10));
				hintHeight = Math.floor(hintWidth * (149 / 146));
			}
		}

		var xPos:Float = Math.floor((FlxG.width - (hintWidth + noteSpacing) * 4) / 2);
		var yPos:Float = Math.floor(FlxG.height - hintHeight - 24);

		// these buttons sit ON the receptors, so they get a higher alpha floor
		// than the generic schemes - the opacity slider still raises them further
		var buttonAlpha:Float = Math.max(opacity, 0.45);

		for (dir in 0...4)
		{
			var rect:FlxRect = (arrowRects != null && dir < arrowRects.length) ? arrowRects[dir] : null;
			var x:Float = (rect != null) ? rect.x + rect.width * 0.5 - hintWidth * 0.5 : xPos + dir * (hintWidth + noteSpacing);
			var y:Float = (rect != null) ? rect.y + rect.height * 0.5 - hintHeight * 0.5 : yPos;

			var graphic = MobileTouchZone.makeArrowButtonGraphic(hintWidth, hintHeight, COLORS[dir], dir);
			addZone(new MobileTouchZone(x, y, controlFor(dir, keyCount), graphic, null, 0, buttonAlpha));
		}

		// Fill the whole gap inside each thumb pair - left/down and up/right -
		// so a single press landing between the two arrows registers BOTH notes
		// of a jump. The graphics stay exactly where they are, only the touch
		// area grows. The centre gap between down and up is left alone.
		fillPairGap(zones[0], zones[1]);
		fillPairGap(zones[2], zones[3]);
	}

	/**
	 * Makes both zones cover the entire gap between them, so the gap belongs to
	 * the two arrows at once (and to nothing else - neither zone grows into the
	 * other one's body or into the centre of the screen).
	 */
	function fillPairGap(a:MobileTouchZone, b:MobileTouchZone):Void
	{
		if (a == null || b == null) return;
		var gap:Float = b.x - (a.x + a.width);
		if (gap <= 0) return;
		a.hitboxPadRight = gap;
		b.hitboxPadLeft = gap;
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
