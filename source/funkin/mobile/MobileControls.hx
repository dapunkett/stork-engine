package funkin.mobile;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import funkin.game.PlayState;
import funkin.game.Strum;
import funkin.game.StrumLine;
import funkin.options.Options;

private typedef PointerInfo = {id:Int, x:Float, y:Float, pressed:Bool}

/**
 * Holds the on-screen touch buttons and translates multi-touch input into
 * the regular `NOTE_LEFT/DOWN/UP/RIGHT` controls that `Strum` already polls.
 *
 * The input pipeline mirrors the official V-Slice one:
 * - every touch point can only ever own one zone (`touchPointID -> zone`)
 * - a zone is "held" as long as at least one touch point stays inside of it
 * - `held` / `justPressed` / `justReleased` are diffed once per frame, before `keyShit()`
 */
class MobileControls extends FlxSpriteGroup
{
	/** The active instance, used by `Strum` to read the touch state. */
	public static var instance:MobileControls = null;

	/** Set for exactly one frame when the on screen pause button gets tapped. */
	public static var pauseTapped:Bool = false;

	static final NOTE_CONTROLS:Array<String> = ["NOTE_LEFT", "NOTE_DOWN", "NOTE_UP", "NOTE_RIGHT"];
	static inline var MOUSE_ID:Int = -4242;
	public static inline var PAUSE_CONTROL:String = "__PAUSE__";
	static inline var PAUSE_BUTTON_SIZE:Int = 64;

	// control name -> state, read by `Strum`
	static var held:Map<String, Bool> = new Map();
	static var justPressed:Map<String, Bool> = new Map();
	static var justReleased:Map<String, Bool> = new Map();

	/** Touch/mouse point id -> the zone it is currently holding. */
	var ownership:Map<Int, MobileTouchZone> = new Map();
	var prevHeld:Map<String, Bool> = new Map();
	var prevPauseDown:Bool = false;

	public var strumLine:StrumLine = null;
	public var hitbox:MobileHitbox;
	public var pauseZone:MobileTouchZone;
	public var touchCam:FlxCamera;

	/** Set to false while input shouldn't be read at all (used by the static bridge). */
	public var enabled:Bool = true;

	var _touchPoint:FlxPoint = FlxPoint.get();

	public function new()
	{
		super();

		instance = this;

		var ps:PlayState = PlayState.instance;
		strumLine = findPlayerStrumLine(ps);

		// like the official V-Slice game, the "Arrows" scheme pins the strumline
		// to the bottom of the screen (downscroll is forced while it's active)
		if (ps != null && Options.touchHitboxScheme == 0) ps.downscroll = true;

		touchCam = new FlxCamera();
		touchCam.bgColor.alpha = 0;
		FlxG.cameras.add(touchCam, false);

		scrollFactor.set();
		cameras = [touchCam];

		hitbox = new MobileHitbox();
		add(hitbox);

		var pauseGraphic = MobileTouchZone.makePauseGraphic(PAUSE_BUTTON_SIZE);
		pauseZone = new MobileTouchZone(FlxG.width - PAUSE_BUTTON_SIZE - 12, 12, PAUSE_CONTROL, pauseGraphic, null, 0,
			Options.touchHitboxAlpha);
		add(pauseZone);

		rebuildLayout();

		// no per frame work needed, `processInput()` is called manually by PlayState
		active = false;
	}

	// ---------------------------------------------------------------------
	// Static bridge, called from `Strum.__get*`
	// ---------------------------------------------------------------------

	public static function isHeld(strumLine:StrumLine, id:Int):Bool
	{
		var i:MobileControls = instance;
		return i != null && i.enabled && i.strumLine == strumLine && validID(id) && held.exists(i.controlFor(id));
	}

	public static function isJustPressed(strumLine:StrumLine, id:Int):Bool
	{
		var i:MobileControls = instance;
		return i != null && i.enabled && i.strumLine == strumLine && validID(id) && justPressed.exists(i.controlFor(id));
	}

	public static function isJustReleased(strumLine:StrumLine, id:Int):Bool
	{
		var i:MobileControls = instance;
		return i != null && i.enabled && i.strumLine == strumLine && validID(id) && justReleased.exists(i.controlFor(id));
	}

	static inline function validID(id:Int):Bool
		return id >= 0 && id < NOTE_CONTROLS.length;

	// ---------------------------------------------------------------------
	// Layout
	// ---------------------------------------------------------------------

	function controlFor(id:Int):String
	{
		var count:Int = keyCount();
		return count == 4 ? NOTE_CONTROLS[id] : count + "k" + id;
	}

	inline function keyCount():Int
		return (strumLine != null && strumLine.members != null) ? strumLine.members.length : 4;

	function rebuildLayout():Void
	{
		var rects:Array<FlxRect> = (Options.touchHitboxScheme == 0) ? receptorRects() : null;
		hitbox.rebuild(Options.touchHitboxScheme, Options.touchHitboxAlpha, keyCount(), rects);

		pauseZone.baseAlpha = Options.touchHitboxAlpha;
		if (!pauseZone.isDown) pauseZone.alpha = Options.touchHitboxAlpha;
	}

	/**
	 * Where the player's receptors currently sit, in game space (downscroll aware).
	 */
	function receptorRects():Array<FlxRect>
	{
		var result:Array<FlxRect> = [];
		var ps:PlayState = PlayState.instance;
		var flip:Bool = ps != null && ps.downscroll;

		for (dir in 0...NOTE_CONTROLS.length)
		{
			var strum:Strum = null;
			if (strumLine != null && strumLine.members != null && dir < strumLine.members.length)
				strum = strumLine.members[dir];

			if (strum == null)
			{
				var fallbackWidth:Float = FlxG.width / NOTE_CONTROLS.length;
				result.push(FlxRect.get(dir * fallbackWidth, 0, fallbackWidth, FlxG.height));
				continue;
			}

			var strumY:Float = strum.y;
			if (flip) strumY = FlxG.height - strum.y - strum.height;

			result.push(FlxRect.get(strum.x, strumY, strum.width, strum.height));
		}

		return result;
	}

	/**
	 * Keeps the "Arrows" buttons glued onto the player's receptors, the same way
	 * the official V-Slice game follows its hints (`FunkinHint.follow()`), so the
	 * buttons stay at the bottom with the strumline no matter how it's laid out.
	 */
	function followReceptors():Void
	{
		// `hitbox.schemeIndex` is the scheme the layout was BUILT with, so a
		// mid-song option change can never make us drag lanes around as buttons
		if (hitbox.schemeIndex != 0) return;
		if (strumLine == null || strumLine.members == null || strumLine.members.length != NOTE_CONTROLS.length) return;
		if (hitbox.zones.length != NOTE_CONTROLS.length) return;

		var rects:Array<FlxRect> = receptorRects();
		for (dir in 0...NOTE_CONTROLS.length)
		{
			if (dir >= rects.length) break;
			var rect:FlxRect = rects[dir];
			var zone:MobileTouchZone = hitbox.zones[dir];
			zone.x = rect.x + (rect.width - zone.width) * 0.5;
			zone.y = rect.y + (rect.height - zone.height) * 0.5;
			rect.put();
		}
	}

	static function findPlayerStrumLine(ps:PlayState):StrumLine
	{
		if (ps == null || ps.strumLines == null) return null;

		var wanted:Int = PlayState.opponentMode ? 0 : 1;
		var fallback:StrumLine = null;

		for (line in ps.strumLines)
		{
			if (line == null) continue;
			if (line.data != null && line.data.type == wanted) return line;
			if (!line.cpu && fallback == null) fallback = line;
		}

		return fallback;
	}

	// ---------------------------------------------------------------------
	// Input
	// ---------------------------------------------------------------------

	/**
	 * Called by PlayState before `keyShit()`.
	 */
	public function processInput():Void
	{
		pauseTapped = false;

		var ps:PlayState = PlayState.instance;
		if (ps == null)
		{
			enabled = false;
			resetInput();
			visible = false;
			return;
		}

		enabled = true;
		visible = true;
		pauseZone.visible = true;

		var blocked:Bool = ps.inCutscene || ps.paused;
		hitbox.visible = !blocked;

		if (blocked)
		{
			// only the pause button stays interactive
			processPointers([pauseZone], false);
			return;
		}

		followReceptors();
		processPointers(buildZoneList(), true);
	}

	function buildZoneList():Array<MobileTouchZone>
	{
		var list:Array<MobileTouchZone> = [pauseZone];
		for (zone in hitbox.zones) list.push(zone);
		return list;
	}

	function processPointers(zones:Array<MobileTouchZone>, allowMouse:Bool):Void
	{
		var pointers:Array<PointerInfo> = collectPointers(allowMouse);

		// start from the previous ownership, dropping zones that aren't interactive anymore
		var next:Map<Int, MobileTouchZone> = new Map();
		for (id in [for (key in ownership.keys()) key])
		{
			var zone:MobileTouchZone = ownership.get(id);
			if (zones.indexOf(zone) != -1) next.set(id, zone);
		}

		// release: pointer gone, released, or slid out of the zone
		for (id in [for (key in next.keys()) key])
		{
			var zone:MobileTouchZone = next.get(id);
			var pointer:PointerInfo = pointerById(pointers, id);
			if (pointer == null || !pointer.pressed || !zone.hits(pointer.x, pointer.y)) next.remove(id);
		}

		// acquire: an unowned pressed pointer inside a zone (pause button has priority)
		for (pointer in pointers)
		{
			if (!pointer.pressed || next.exists(pointer.id)) continue;
			var zone:MobileTouchZone = zoneAt(pointer.x, pointer.y, zones);
			if (zone != null) next.set(pointer.id, zone);
		}

		ownership = next;
		applyZoneVisuals();
		computeControlStates();
		computePauseState();
	}

	function collectPointers(allowMouse:Bool):Array<PointerInfo>
	{
		var result:Array<PointerInfo> = [];

		for (touch in FlxG.touches.list)
		{
			var p = touch.getGamePosition(_touchPoint);
			result.push({id: touch.touchPointID, x: p.x, y: p.y, pressed: touch.pressed});
		}

		// the mouse is only used as a fallback so desktop builds can test the layout;
		// when touches are around they own the input (avoids stale mouse positions)
		if (allowMouse && FlxG.touches.list.length == 0 && FlxG.mouse.pressed)
		{
			var p = FlxG.mouse.getGamePosition(_touchPoint);
			result.push({id: MOUSE_ID, x: p.x, y: p.y, pressed: true});
		}

		return result;
	}

	static function pointerById(pointers:Array<PointerInfo>, id:Int):PointerInfo
	{
		for (pointer in pointers)
			if (pointer.id == id) return pointer;
		return null;
	}

	static function zoneAt(x:Float, y:Float, zones:Array<MobileTouchZone>):MobileTouchZone
	{
		// the pause button sits on top of everything else
		for (zone in zones)
			if (zone.control == PAUSE_CONTROL && zone.hits(x, y)) return zone;

		for (zone in zones)
			if (zone.control != PAUSE_CONTROL && zone.hits(x, y)) return zone;

		return null;
	}

	function applyZoneVisuals():Void
	{
		pauseZone.setDown(false);
		for (zone in hitbox.zones) zone.setDown(false);
		for (zone in ownership) zone.setDown(true);
	}

	function computeControlStates():Void
	{
		var newHeld:Map<String, Bool> = new Map();
		for (zone in ownership)
		{
			if (zone == pauseZone || zone.control == PAUSE_CONTROL) continue;
			newHeld.set(zone.control, true);
		}

		clearMap(justPressed);
		clearMap(justReleased);

		for (key in newHeld.keys())
			if (!prevHeld.exists(key)) justPressed.set(key, true);

		for (key in prevHeld.keys())
			if (!newHeld.exists(key)) justReleased.set(key, true);

		clearMap(held);
		for (key in newHeld.keys()) held.set(key, true);

		prevHeld = newHeld;
	}

	function computePauseState():Void
	{
		var down:Bool = false;
		for (zone in ownership)
		{
			if (zone == pauseZone)
			{
				down = true;
				break;
			}
		}

		pauseTapped = down && !prevPauseDown;
		prevPauseDown = down;
		pauseZone.setDown(down);
	}

	function resetInput():Void
	{
		ownership = new Map();
		prevHeld = new Map();

		clearMap(held);
		clearMap(justPressed);
		clearMap(justReleased);

		if (pauseZone != null) pauseZone.setDown(false);
		if (hitbox != null)
			for (zone in hitbox.zones) zone.setDown(false);
	}

	static function clearMap(map:Map<String, Bool>):Void
	{
		for (key in [for (k in map.keys()) k]) map.remove(key);
	}

	// ---------------------------------------------------------------------

	/**
	 * The state can be covered by a substate (pause menu, cutscene) without
	 * `processInput()` getting a chance to run, so hide ourselves when that happens.
	 */
	override public function draw():Void
	{
		var ps:PlayState = PlayState.instance;
		visible = ps != null && !ps.paused && !ps.inCutscene && enabled;
		if (visible) super.draw();
	}

	override public function destroy()
	{
		if (instance == this) instance = null;

		clearMap(held);
		clearMap(justPressed);
		clearMap(justReleased);

		_touchPoint.put();
		_touchPoint = null;

		if (touchCam != null)
		{
			if (FlxG.cameras.list.contains(touchCam)) FlxG.cameras.remove(touchCam, true);
			touchCam = null;
		}

		super.destroy();
	}
}
