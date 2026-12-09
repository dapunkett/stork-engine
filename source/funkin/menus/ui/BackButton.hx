package funkin.menus.ui;

import flixel.FlxSprite;
import flixel.input.mouse.FlxMouse;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;

/**
 * V-Slice style animated back button, ported from the official engine's
 * `funkin.mobile.ui.FunkinBackButton`.
 *
 * Animations (from `assets/images/backButton.xml`):
 * - `idle`    - frame 0
 * - `hold`    - frame 5
 * - `confirm` - frames 6..22, plays once while the button is held,
 *               then calls the callback (the menu changes as the animation ends).
 *
 * Clicking inside the button bounds (or holding it with a finger) starts the
 * animation. While the button is in use, no other clicks reach the menu.
 *
 * Because `TouchMouseEmulation` feeds touches as mouse input, this works both
 * with the mouse on desktop and with finger taps on mobile.
 */
class BackButton extends FlxSprite
{
	public static inline final HOLD_FRAME:Int = 5;
	public static inline final CONFIRM_START:Int = 6;
	public static inline final FRAME_COUNT:Int = 23;

	/** The callback called once the confirm animation finishes. */
	public var callback:Void->Void = null;

	/** Opacity while the button is resting. */
	public var restingOpacity:Float = 1;

	/** True while the confirm animation is playing. */
	public var confirming:Bool = false;

	/** True while the finger/mouse is held inside the button. */
	public var holding:Bool = false;

	/** Set when the confirm animation finishes; handled on the next update. */
	var __finishPending:Bool = false;

	var __mouse:FlxMouse;
	var __tempPoint:FlxPoint;
	var __hasAnims:Bool = false;

	public function new(x:Float = 0, y:Float = 0, ?color:FlxColor, callback:Void->Void, restingOpacity:Float = 1)
	{
		super(x, y);

		this.callback = callback;
		this.restingOpacity = restingOpacity;

		frames = Paths.getSparrowAtlas('backButton');
		if (frames != null)
		{
			__hasAnims = true;
			animation.addByIndices('idle', 'back', [0], '', 24, true);
			animation.addByIndices('hold', 'back', [HOLD_FRAME], '', 24, true);
			animation.addByIndices('confirm', 'back', [for (i in CONFIRM_START...FRAME_COUNT) i], '', 24, false);
			animation.play('idle');
		}
		else
		{
			// Asset missing - keep the button alive so menus don't crash.
			makeGraphic(100, 100, 0x00FFFFFF);
		}

		if (color != null)
			this.color = color;

		scale.set(0.7, 0.7);
		updateHitbox();

		alpha = restingOpacity;

		// UI element - always screen fixed, like the rest of the menus' HUD.
		scrollFactor.set(0, 0);

		__mouse = FlxG.mouse;
		__tempPoint = FlxPoint.get();
	}

	/** True if the given point is inside the button. */
	public function overlapsPointScreen(point:FlxPoint):Bool
	{
		return point.x >= x && point.x <= x + width && point.y >= y && point.y <= y + height;
	}

	function isMouseOverlapping():Bool
	{
		__mouse.getScreenPosition(null, __tempPoint);
		return overlapsPointScreen(__tempPoint);
	}

	function playConfirm():Void
	{
		if (confirming)
			return;

		confirming = true;
		holding = false;
		alpha = 1;
		if (__hasAnims)
		{
			animation.play('confirm');
			FlxG.sound.play(Paths.sound('cancelMenu'));
			animation.onFinish.addOnce(onFinishConfirm);
		}
		else
			onFinishConfirm(null);
	}

	function onFinishConfirm(_):Void
	{
		// This runs from *inside* the animation's finish dispatch, so switching
		// states / destroying the sprite right here corrupts the signal.
		// Just flag it - the next update() picks it up.
		__finishPending = true;
	}

	override function update(elapsed:Float):Void
	{
		if (__finishPending)
		{
			__finishPending = false;

			var cb = callback;
			callback = null;
			if (cb != null)
				cb();

			// The callback normally switches states (which destroys us).
			// If it didn't, at least stop showing the button.
			kill();
			return;
		}

		super.update(elapsed);

		if (confirming)
			return;

		var overlapping:Bool = isMouseOverlapping();

		if (__mouse.justPressed && overlapping)
			holding = true;

		// Started inside, released anywhere -> play the confirm animation.
		if (holding && (!__mouse.pressed || __mouse.justReleased))
		{
			playConfirm();
			return;
		}

		if (holding || overlapping)
		{
			alpha = 1;
			if (__hasAnims)
				animation.play(holding ? 'hold' : 'idle');
		}
		else
		{
			alpha = restingOpacity;
			if (__hasAnims)
				animation.play('idle');
		}
	}

	override function destroy():Void
	{
		// must happen BEFORE super.destroy(), which nulls `animation`
		if (animation != null)
			animation.onFinish.remove(onFinishConfirm);

		super.destroy();

		if (__tempPoint != null)
			__tempPoint.put();
		__tempPoint = null;
		__mouse = null;
	}
}
