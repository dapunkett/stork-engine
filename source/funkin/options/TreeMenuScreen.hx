package funkin.options;

import flixel.group.FlxSpriteGroup;
import flixel.util.FlxSignal;
import funkin.backend.system.Controls;
import funkin.backend.TurboControls;
import funkin.options.TreeMenu.ITreeOption;
import funkin.options.TreeMenu.ITreeFloatOption;
import funkin.options.type.OptionType;
import funkin.options.type.Separator;

class TreeMenuScreen extends FlxSpriteGroup {
	public var persistentUpdate:Bool = false;
	public var persistentDraw:Bool = false;

	public var onClose:FlxSignal = new FlxSignal();

	public var parent:TreeMenu;
	public var transitioning:Bool = false;
	public var inputEnabled:Bool = false;
	public var curSelected:Int = 0;

	public var name:String;
	public var desc:String;
	/**
	 * The prefix to add to the translations ids.
	**/
	public var prefix:String = "";

	private var rawName(default, set):String;
	private var rawDesc(default, set):String;

	function set_rawName(v:String) {
		rawName = v;
		name = TU.exists(v) ? TU.translate(v) : v;
		return v;
	}

	function set_rawDesc(v:String) {
		rawDesc = v;
		desc = TU.exists(v) ? TU.translate(v) : v;
		return v;
	}

	public inline function getNameID(name):String return prefix + name + "-name";
	public inline function getDescID(name):String return prefix + name + "-desc";
	public inline function getID(name):String return prefix + name;
	public function translate(name:String, ?args:Array<Dynamic>):String return TU.translate(getID(name), args);

	public var controls(get, never):Controls;
	inline function get_controls():Controls return PlayerSettings.solo.controls;

	var leftTurboControl:TurboControls = new TurboControls([Control.LEFT], 0.2, 1 / 48);
	var rightTurboControl:TurboControls = new TurboControls([Control.RIGHT], 0.2, 1 / 48);
	var upTurboControl:TurboControls = new TurboControls([Control.UP]);
	var downTurboControl:TurboControls = new TurboControls([Control.DOWN]);
	var turboBasics:Array<TurboBasic>;

	var curOption:ITreeOption;
	var curFloatOption:ITreeFloatOption;
	var __firstFrame:Bool = true;

	// Pointer (mouse AND touch - TouchMouseEmulation feeds touches into the
	// mouse) drag scrolling, since phones have no mouse wheel.
	var pointerDown:Bool = false;
	var pointerDragged:Bool = false;
	var pointerReleased:Bool = false;
	var pointerCandidate:Int = -1;
	var pointerStartY:Float = 0;
	var pointerStartX:Float = 0;
	var pointerLastY:Float = 0;
	var pointerDragAccum:Float = 0;
	var pointerSfxCool:Float = 0;
	var muteScrollSfx:Bool = false;

	/** Pixels of movement before a press turns into a scroll instead of a tap. */
	static inline var POINTER_DRAG_THRESHOLD:Float = 20;
	/** Seconds between the scroll ticks played while dragging. */
	static inline var POINTER_SFX_COOLDOWN:Float = 0.12;

	public function new(name:String, desc:String, prefix:String = "", ?objects:Array<FlxSprite>) {
		super();
		this.prefix = prefix;
		rawName = name;
		rawDesc = desc;

		turboBasics = [leftTurboControl, rightTurboControl, upTurboControl, downTurboControl];

		if (objects != null) for (object in objects) add(object);
	}

	public function reloadStrings() {
		rawName = rawName;
		rawDesc = rawDesc;

		for (object in members) if (object != null && object is OptionType) cast(object, OptionType).reloadStrings();
	}

	override function update(elapsed:Float) {
		super.update(elapsed);

		if (__firstFrame) {
			__firstFrame = false;
			if (members[curSelected] is ITreeOption) {
				(curOption = cast members[curSelected]).selected = true;
				if (curOption is ITreeFloatOption) curFloatOption = cast curOption;
			}
			updateItems(true);
			return;
		}

		if (inputEnabled) {
			for (basic in turboBasics) basic.update(elapsed);

			var change = (upTurboControl.activated ? -1 : 0) + (downTurboControl.activated ? 1 : 0) - FlxG.mouse.wheel, mouseControl = false;
			// The animated back button owns its own clicks.
			var backHeld:Bool = parent?.backButton != null && (parent.backButton.holding || parent.backButton.confirming);

			// Touch/mouse drag scrolling - phones have no mouse wheel. A tap
			// still selects the option under the finger, but only on release
			// and only if the finger never travelled far enough to scroll.
			var dragChange:Int = updatePointer(elapsed, backHeld);
			if (dragChange != 0) {
				change += dragChange;
				mouseControl = true;
			}
			else if (pointerReleased && pointerCandidate >= 0 && pointerCandidate != curSelected) {
				// tap on a different item -> jump to it
				change = pointerCandidate - curSelected;
				mouseControl = true;
			}

			var tapSelect:Bool = pointerReleased && !pointerDragged && pointerCandidate >= 0 && pointerCandidate == curSelected;

			changeSelection(change);

			if (length > 0 && curOption != null) {
				if (controls.ACCEPT || tapSelect) curOption.select();
				if (curFloatOption != null) {
					if (controls.LEFT) curFloatOption.changeValue(-elapsed);
					if (controls.RIGHT) curFloatOption.changeValue(elapsed);
				}
				else {
					if (leftTurboControl.activated) curOption.changeSelection(-1);
					if (rightTurboControl.activated) curOption.changeSelection(1);
				}
			}

			if (controls.BACK || (FlxG.mouse.justPressedRight && Main.timeSinceFocus > 0.3)) close();
		}

		updateItems();
	}

	dynamic function updateItem(object:FlxSprite, itemHeight:Float, centerY:Float, lerpRatio:Float) {
		object.y = CoolUtil.fpsLerp(object.y, centerY - itemHeight * 0.5, lerpRatio);
		object.x = x + 100 - Math.pow(Math.abs((object.y - (FlxG.height - itemHeight) * 0.5) / itemHeight / FlxG.height * FlxG.initialHeight), 1.6) * 15;
	}

	public function updateItems(force = false) {
		var r = force ? 1 : 0.25, initY = FlxG.height * 0.5;
		var i = curSelected, y = initY, object:FlxSprite = null, itemHeight:Float = 0;

		while (i < length) if ((object = members[i++]) != null) {
			itemHeight = object.height;
			updateItem(object, itemHeight, y, r);
			y += itemHeight;
		}

		y = initY;
		i = curSelected;
		while (i-- > 0) if ((object = members[i]) != null) {
			y -= (itemHeight = object.height);
			updateItem(object, itemHeight, y, r);
		}
	}

	public function close() {
		onClose.dispatch();

		if (curOption != null) curOption.selected = false;

		if (parent == null) return destroy();
		else parent.removeMenu(this);

		CoolUtil.playMenuSFX(CANCEL).persist = true;
	}

	public function changeSelection(change:Int, force:Bool = false) {
		if (length == 0 || (change == 0 && !force)) return;

		var prevSelect = curSelected = FlxMath.wrap(curSelected + change, 0, members.length - 1);
		while (members[curSelected] is Separator)
			if ((curSelected = FlxMath.wrap(curSelected + (change > 0 ? 1 : -1), 0, members.length - 1)) == prevSelect) break;

		if (curOption != null) curOption.selected = false;
		if (members[curSelected] is ITreeOption) {
			(curOption = cast members[curSelected]).selected = true;
			if (curOption is ITreeFloatOption) curFloatOption = cast curOption;
			else curFloatOption = null;
		}
		else {
			curOption = null;
			curFloatOption = null;
		}
		updateMenuDesc();

		if (!muteScrollSfx) CoolUtil.playMenuSFX(SCROLL);
	}

	/**
	 * Tracks the pointer for taps and drag scrolling.
	 *
	 * A press starts a gesture: if the finger stays put (or moves mostly
	 * sideways, so sliders keep working) it is a tap, otherwise the list
	 * scrolls one item every time the finger travels one item height.
	 *
	 * @return how many items the drag wants to move the selection by
	 *         (positive = down the list, negative = up), 0 when not dragging.
	 */
	function updatePointer(elapsed:Float, backHeld:Bool):Int
	{
		pointerReleased = false;
		muteScrollSfx = false;
		if (pointerSfxCool > 0) pointerSfxCool -= elapsed;

		// the animated back button swallows everything while it is held/confirming
		if (backHeld) {
			pointerDown = false;
			pointerDragged = false;
			return 0;
		}

		if (FlxG.mouse.justPressed) {
			pointerDown = true;
			pointerDragged = false;
			pointerCandidate = itemAtPointer();
			pointerStartX = FlxG.mouse.x;
			pointerStartY = pointerLastY = FlxG.mouse.y;
			pointerDragAccum = 0;
		}

		if (!pointerDown) return 0;

		if (!FlxG.mouse.pressed) {
			pointerDown = false;
			pointerReleased = true;
			return 0;
		}

		if (!pointerDragged) {
			var dx:Float = FlxG.mouse.x - pointerStartX;
			var dy:Float = FlxG.mouse.y - pointerStartY;
			// vertical-dominant movement only, so horizontal slider drags are left alone
			if (Math.abs(dy) < POINTER_DRAG_THRESHOLD || Math.abs(dy) < Math.abs(dx)) return 0;
			pointerDragged = true;
			pointerLastY = pointerStartY;
			pointerDragAccum = 0;
		}

		pointerDragAccum += FlxG.mouse.y - pointerLastY;
		pointerLastY = FlxG.mouse.y;

		var step:Float = (members[curSelected] != null ? members[curSelected].height : 0);
		if (!(step > 0)) step = 70;

		var steps:Int = 0;
		while (pointerDragAccum >= step && steps < 5) { pointerDragAccum -= step; steps++; }
		while (pointerDragAccum <= -step && steps < 5) { pointerDragAccum += step; steps--; }
		if (steps == 0) return 0;

		// one scroll tick per gesture, then one every cooldown while dragging
		muteScrollSfx = pointerSfxCool > 0;
		pointerSfxCool = POINTER_SFX_COOLDOWN;

		// finger moves down -> the list moves down -> the selection goes up
		return -steps;
	}

	/** Index of the option sitting under the finger/mouse, -1 if there is none. */
	function itemAtPointer():Int
	{
		for (i in 0...length) {
			var object:FlxSprite = members[i];
			if (object == null || object is Separator) continue;
			if (mouseOverlaps(object)) return i;
		}
		return -1;
	}

	public function updateMenuDesc(?customTxt:String) {
		if (parent != null) parent.updateDesc(customTxt);
	}

	function mouseOverlaps(sprite:FlxSprite):Bool
		return sprite.overlapsPoint(FlxG.mouse.getPosition(@:privateAccess flixel.input.FlxPointer._cachedPoint), true);

	override function destroy() {
		super.destroy();
		for (basic in turboBasics) basic.destroy();
	}
}