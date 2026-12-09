package funkin.mobile;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import funkin.backend.assets.Paths;
import funkin.game.Note;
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

	/** Official `pauseCircle` idle scale + alpha (`PauseSubState`). */
	static inline var PAUSE_CIRCLE_SCALE_X:Float = 0.84;
	static inline var PAUSE_CIRCLE_SCALE_Y:Float = 0.8;
	static inline var PAUSE_CIRCLE_ALPHA:Float = 0.1;

	/** Left margin used to pin the mini opponent row to the top-left corner. */
	static inline var MINI_CORNER_MARGIN:Float = 40;

	/**
	 * The official confirm animation is frames 6..32 at 24fps = 1.125s long;
	 * the pause menu opens halfway through it (0.5625s).
	 */
	static inline var PAUSE_CONFIRM_SECONDS:Float = ((32 - 6 + 1) / 24) * 0.5;

	// control name -> state, read by `Strum`
	static var held:Map<String, Bool> = new Map();
	static var justPressed:Map<String, Bool> = new Map();
	static var justReleased:Map<String, Bool> = new Map();

	/** Touch/mouse point id -> the zone it is currently holding. */
	// a pointer can own SEVERAL zones at once: in the "Arrows" scheme the two
	// hitboxes sitting in the gap between adjacent arrows overlap on purpose,
	// so one press there registers both notes of a jump
	var ownership:Map<Int, Array<MobileTouchZone>> = new Map();
	var prevHeld:Map<String, Bool> = new Map();
	var prevPauseDown:Bool = false;
	var opponentNotesHidden:Bool = false;
	var layoutApplied:Bool = false;
	var pauseConfirmDelay:Float = 0;

	public var strumLine:StrumLine = null;
	public var hitbox:MobileHitbox;
	public var pauseZone:MobileTouchZone;
	public var pauseCircle:FlxSprite;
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
		// to the bottom of the screen (downscroll is forced while it's active).
		// The actual layout (`initNoteHitbox()`) and the button build wait for
		// the first `processInput()`: the strumlines only get their receptors in
		// `PlayState.create()` AFTER this object is constructed.
		if (ps != null && Options.touchHitboxScheme == 0)
			ps.downscroll = true;

		touchCam = new FlxCamera();
		touchCam.bgColor.alpha = 0;
		FlxG.cameras.add(touchCam, false);

		scrollFactor.set();
		cameras = [touchCam];

		hitbox = new MobileHitbox();
		add(hitbox);

		// the official V-Slice pause button: the `pauseCircle` backdrop sits
		// behind the `pauseButton` sparrow sprite, with the same 0.8 scale and
		// 35px top/right margins `PlayState` uses in the official game
		pauseCircle = new FlxSprite();
		pauseCircle.loadGraphic(Paths.image('pauseCircle'));
		pauseCircle.scale.set(PAUSE_CIRCLE_SCALE_X, PAUSE_CIRCLE_SCALE_Y);
		pauseCircle.updateHitbox();
		pauseCircle.alpha = PAUSE_CIRCLE_ALPHA;
		pauseCircle.scrollFactor.set();
		pauseCircle.solid = false;
		pauseCircle.immovable = true;
		#if FLX_DEBUG
		pauseCircle.ignoreDrawDebug = true;
		#end
		add(pauseCircle);

		pauseZone = new MobileTouchZone(0, 0, PAUSE_CONTROL, null, null, 0, 1);
		pauseZone.frames = Paths.getSparrowAtlas('pauseButton');
		pauseZone.animation.addByIndices('idle', 'pause', [0], '', 24, false);
		pauseZone.animation.addByIndices('hold', 'pause', [5], '', 24, false);
		// official V-Slice confirm animation: frames 6..32 at 24fps
		// (`PauseSubState.createPauseButton`), 27 frames = 1.125s long
		pauseZone.animation.addByIndices('confirm', 'pause', [for (i in 6...33) i], '', 24, false);
		pauseZone.animation.play('idle');
		pauseZone.animatedPress = true;
		pauseZone.scale.set(0.8, 0.8);
		pauseZone.updateHitbox();
		pauseZone.setPosition((FlxG.width - pauseZone.width) - 35, 35);
		add(pauseZone);

		// center the circle on the button (official math)
		pauseCircle.setPosition((pauseZone.x + pauseZone.width * 0.5) - pauseCircle.width * 0.5,
			(pauseZone.y + pauseZone.height * 0.5) - pauseCircle.height * 0.5);

		// `processInput()` is still driven manually by PlayState, but the group
		// stays active so the pause button's confirm animation can play its frames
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

		// keep the pause button usable even when the opacity slider sits at 0
		// (the official pause button ignores the slider - it's always fully visible)
		if (!pauseZone.animatedPress)
		{
			var pauseAlpha:Float = Math.max(Options.touchHitboxAlpha, 0.3);
			pauseZone.baseAlpha = pauseAlpha;
			if (!pauseZone.isDown) pauseZone.alpha = pauseAlpha;
		}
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
	// Official mobile layout (`initNoteHitbox` / `enterMiniMode`)
	// ---------------------------------------------------------------------

	/**
	 * Port of the official V-Slice `initNoteHitbox()`: while the "Arrows"
	 * scheme is active the player's strumline gets centered horizontally and
	 * the opponent is shrunk into the small "mini mode" receptor row that the
	 * official game pins to the top left of the screen.
	 */
	function applyOfficialLayout(ps:PlayState):Void
	{
		if (strumLine == null || strumLine.members == null || strumLine.members.length != 4) return;
		if (ps.strumLines == null) return;

		// the player's row gets laid out exactly like the official V-Slice
		// `initNoteHitbox()` + `Strumline.getXPos()` (two thumb pairs with a
		// bigger gap in the middle); every CPU row with 4 keys (the opponent,
		// or an extra spectator line some charts define) goes mini in the corner
		placeLikeVSlice(strumLine);
		for (line in ps.strumLines)
		{
			if (line == null || line == strumLine) continue;
			if (line.cpu && line.members != null && line.members.length == 4)
				miniStrumLine(line);
		}
	}

	/**
	 * Centers a strumline horizontally. Notes follow the receptors on their
	 * own, and so do the touch buttons (`followReceptors()`).
	 */
	function centerStrumLine(line:StrumLine):Void
	{
		var n:Int = line.members.length;
		if (n == 0) return;

		var first:Strum = line.members[0];
		var last:Strum = line.members[n - 1];
		if (first == null || last == null) return;

		var rowWidth:Float = (last.x + last.width) - first.x;
		var shift:Float = (FlxG.width - rowWidth) * 0.5 - first.x;
		if (Math.abs(shift) < 1) return;

		for (strum in line.members)
			if (strum != null) strum.x += shift;
	}

	/**
	 * The official V-Slice `PlayState.initNoteHitbox()` + `Strumline.getXPos()`
	 * layout: the four receptors split into two thumb pairs (LEFT/DOWN pulled
	 * left, UP/RIGHT pulled right - a bigger gap opens in the middle) and the
	 * row is centered with the official +48px offset. The touch buttons and the
	 * notes follow the receptors.
	 */
	function placeLikeVSlice(line:StrumLine):Void
	{
		var n:Int = line.members.length;
		if (n != 4) return;

		// the exact formulas the official game uses (resolution independent)
		var amplification:Float = (FlxG.width / FlxG.height) / (FlxG.initialWidth / FlxG.initialHeight);
		var strumlineScale:Float = ((FlxG.height / FlxG.width) * 1.95) * amplification;
		var noteSpacingScale:Float = ((FlxG.height / FlxG.width) * 2.8) * amplification;
		var spacing:Float = Note.swagWidth * noteSpacingScale * strumlineScale;
		var pos:Float = 35 * (FlxG.width / FlxG.height) / (FlxG.initialWidth / FlxG.initialHeight);

		var startX:Float = (FlxG.width - (n * spacing)) * 0.5 + 48;

		for (i in 0...n)
		{
			var strum:Strum = line.members[i];
			if (strum == null) continue;

			var offset:Float = switch (i)
			{
				case 1: -(pos * 2) + spacing;
				case 2: pos + (2 * spacing);
				case 3: pos + (3 * spacing);
				default: -pos * 2;
			};
			strum.x = startX + offset;
		}
	}

	/**
	 * Official `Strumline.enterMiniMode(0.4)`: the opponent's receptors are
	 * scaled down and packed into a compact row that keeps its center, and the
	 * strumline is added to `camHUD.noFlip` so the downscroll camera leaves it
	 * pinned at the top of the screen. Y is left alone on purpose - the intro
	 * tween owns it.
	 */
	function miniStrumLine(line:StrumLine):Void
	{
		var n:Int = line.members.length;
		if (n == 0) return;

		var first:Strum = line.members[0];
		var last:Strum = line.members[n - 1];
		if (first == null || last == null) return;

		var oldSpacing:Float = (n > 1 && line.members[1] != null) ? line.members[1].x - first.x : 0;

		for (strum in line.members)
		{
			if (strum == null) continue;
			strum.scale.set(strum.scale.x * 0.4, strum.scale.y * 0.4);
			strum.updateHitbox();
		}

		var newSpacing:Float = oldSpacing * 0.4;
		// pinned flush to the left edge (top-left corner) instead of keeping
		// the row's original center, like the reference screenshot
		var newStart:Float = MINI_CORNER_MARGIN;
		for (i in 0...n)
		{
			var strum:Strum = line.members[i];
			if (strum != null) strum.x = newStart + newSpacing * i;
		}

		line.miniMode = true;

		var ps:PlayState = PlayState.instance;
		if (ps != null && ps.camHUD != null)
		{
			if (ps.camHUD.noFlip == null) ps.camHUD.noFlip = [];
			for (strum in line.members)
				if (strum != null && ps.camHUD.noFlip.indexOf(strum) == -1)
					ps.camHUD.noFlip.push(strum);
		}
	}

	/**
	 * The opponent's notes are generated after this object is created
	 * (`PlayState` calls `generate()` post-create), so mini mode hides them on
	 * the first input pass, before the first frame gets drawn.
	 */
	function hideOpponentNotes():Void
	{
		var ps:PlayState = PlayState.instance;
		if (ps == null || ps.strumLines == null) return;

		for (line in ps.strumLines)
		{
			if (line == null || !line.miniMode || line.notes == null) continue;
			for (note in line.notes.members)
				if (note != null) note.visible = false;
		}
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

		// the pause button plays its confirm animation first, the menu opens
		// halfway through it (`PAUSE_CONFIRM_SECONDS`)
		if (pauseConfirmDelay > 0)
		{
			pauseConfirmDelay -= FlxG.elapsed;
			if (pauseConfirmDelay <= 0)
			{
				pauseConfirmDelay = 0;
				pauseTapped = true;
			}
		}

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

		// `PlayState.create()` generates the strum receptors AFTER this object's
		// constructor runs, so the official layout + the touch button build are
		// deferred to this first input pass (before the first frame is drawn)
		if (!layoutApplied)
		{
			layoutApplied = true;
			if (Options.touchHitboxScheme == 0) applyOfficialLayout(ps);
			rebuildLayout();
		}

		// mini mode hides the opponent's notes once they've been generated
		if (!opponentNotesHidden)
		{
			opponentNotesHidden = true;
			hideOpponentNotes();
		}

		var blocked:Bool = ps.inCutscene || ps.paused;
		hitbox.visible = !blocked;

		if (blocked)
		{
			// a cutscene takes over: drop any pending pause tap
			pauseConfirmDelay = 0;
			// only the pause button stays interactive
			processPointers([pauseZone], false);
			return;
		}

		// the confirm animation ended without the menu opening, or the menu was
		// opened mid-animation: put the button back on its idle frame
		if (pauseConfirmDelay <= 0 && !pauseZone.isDown && pauseZone.animation != null
			&& pauseZone.animation.name == "confirm")
			pauseZone.animation.play("idle");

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
		var next:Map<Int, Array<MobileTouchZone>> = new Map();
		for (id in [for (key in ownership.keys()) key])
		{
			var owned:Array<MobileTouchZone> = ownership.get(id);
			var stillOwned:Array<MobileTouchZone> = [];
			if (owned != null)
				for (zone in owned)
					if (zones.indexOf(zone) != -1) stillOwned.push(zone);
			if (stillOwned.length > 0) next.set(id, stillOwned);
		}

		// release: pointer gone, released, or slid out of every zone it owned
		// (sliding from the gap onto one of the arrows just drops the other one)
		for (id in [for (key in next.keys()) key])
		{
			var owned:Array<MobileTouchZone> = next.get(id);
			var pointer:PointerInfo = pointerById(pointers, id);
			if (pointer == null || !pointer.pressed)
			{
				next.remove(id);
				continue;
			}

			var stillOwned:Array<MobileTouchZone> = [];
			for (zone in owned)
				if (zone.hits(pointer.x, pointer.y)) stillOwned.push(zone);

			if (stillOwned.length > 0) next.set(id, stillOwned);
			else next.remove(id);
		}

		// acquire: an unowned pressed pointer inside one or more zones
		for (pointer in pointers)
		{
			if (!pointer.pressed || next.exists(pointer.id)) continue;
			var hitZones:Array<MobileTouchZone> = zonesAt(pointer.x, pointer.y, zones);
			if (hitZones.length > 0) next.set(pointer.id, hitZones);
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

	/**
	 * Every zone the point is inside of. The pause button sits on top of
	 * everything else, so when it is hit it owns the pointer alone.
	 */
	static function zonesAt(x:Float, y:Float, zones:Array<MobileTouchZone>):Array<MobileTouchZone>
	{
		var pauseHits:Array<MobileTouchZone> = [];
		for (zone in zones)
			if (zone.control == PAUSE_CONTROL && zone.hits(x, y)) pauseHits.push(zone);
		if (pauseHits.length > 0) return pauseHits;

		var result:Array<MobileTouchZone> = [];
		for (zone in zones)
			if (zone.control != PAUSE_CONTROL && zone.hits(x, y)) result.push(zone);
		return result;
	}

	function applyZoneVisuals():Void
	{
		pauseZone.setDown(false);
		for (zone in hitbox.zones) zone.setDown(false);
		for (owned in ownership)
			for (zone in owned) zone.setDown(true);
	}

	function computeControlStates():Void
	{
		var newHeld:Map<String, Bool> = new Map();
		for (owned in ownership)
			for (zone in owned)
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
		for (owned in ownership)
		{
			if (down) break;
			for (zone in owned)
				if (zone == pauseZone)
				{
					down = true;
					break;
				}
		}

		var tapped:Bool = down && !prevPauseDown;
		prevPauseDown = down;
		pauseZone.setDown(down);

		if (tapped)
		{
			// official press feedback: the circle pops, the confirm animation
			// plays, and `pauseTapped` only fires halfway through it (the tick
			// lives at the top of `processInput`)
			pauseZone.animation.play('confirm');
			pulsePauseCircle();
			pauseConfirmDelay = PAUSE_CONFIRM_SECONDS;
		}
	}

	/**
	 * Official press feedback (`PauseSubState.openPauseMenu`): the circle pops
	 * out behind the button and fades back to its idle state.
	 */
	function pulsePauseCircle():Void
	{
		if (pauseCircle == null) return;

		FlxTween.cancelTweensOf(pauseCircle);
		FlxTween.cancelTweensOf(pauseCircle.scale);

		pauseCircle.scale.set(PAUSE_CIRCLE_SCALE_X * 1.4, PAUSE_CIRCLE_SCALE_Y * 1.4);
		pauseCircle.alpha = 0.4;
		FlxTween.tween(pauseCircle.scale, {x: PAUSE_CIRCLE_SCALE_X, y: PAUSE_CIRCLE_SCALE_Y}, 0.4,
			{ease: FlxEase.backInOut});
		FlxTween.tween(pauseCircle, {alpha: PAUSE_CIRCLE_ALPHA}, 0.6, {ease: FlxEase.quartOut});
	}

	function resetInput():Void
	{
		ownership = new Map();
		prevHeld = new Map();
		pauseConfirmDelay = 0;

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

		// while the pause menu covers us: drop a pending confirm tap (the menu
		// can also be opened with the keyboard) and put the button back on its
		// idle frame so it's clean when we come back
		if (ps != null && ps.paused)
		{
			pauseConfirmDelay = 0;
			if (pauseZone != null && pauseZone.animation != null && pauseZone.animation.name == "confirm")
				pauseZone.animation.play("idle");
		}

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
