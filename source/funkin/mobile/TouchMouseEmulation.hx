package funkin.mobile;

import flixel.FlxG;
import openfl.events.MouseEvent;
import openfl.geom.Point;

/**
 * Feeds the first finger into OpenFL/flixel's mouse.
 *
 * Every menu in the engine is written against `FlxG.mouse`, so instead of rewriting
 * all of them for touch, the first touch point is turned into a synthetic mouse
 * press/release on the stage. Multi-touch gameplay input is handled separately by
 * `MobileControls`, this class only exists so menus (and anything else using the
 * mouse) work on a touch screen.
 */
class TouchMouseEmulation
{
	static var installed:Bool = false;
	static var wasDown:Bool = false;
	static var stagePoint:Point = new Point();
	static var gamePoint:flixel.math.FlxPoint = flixel.math.FlxPoint.get();

	public static function init():Void
	{
		if (installed) return;
		installed = true;
		FlxG.signals.preUpdate.add(update);
	}

	static function update():Void
	{
		var touches = FlxG.touches.list;
		var touch = touches.length > 0 ? touches[0] : null;

		if (touch == null)
		{
			if (wasDown)
			{
				dispatch(MouseEvent.MOUSE_UP);
				wasDown = false;
			}
			return;
		}

		// never fight a real mouse button that is already held down
		if (!wasDown && FlxG.mouse.pressed) return;

		var raw = touch.getGamePosition(gamePoint);
		// `getGamePosition()` undoes the scale mode, put it back to get game space
		var gameX:Float = raw.x * FlxG.scaleMode.scale.x;
		var gameY:Float = raw.y * FlxG.scaleMode.scale.y;
		raw.put();

		stagePoint.setTo(gameX, gameY);
		FlxG.game.localToGlobal(stagePoint);

		@:privateAccess
		{
			FlxG.stage.__mouseX = stagePoint.x;
			FlxG.stage.__mouseY = stagePoint.y;
		}

		if (touch.justPressed && !wasDown)
		{
			dispatch(MouseEvent.MOUSE_DOWN);
			wasDown = true;
		}
		else if (touch.justReleased)
		{
			dispatch(MouseEvent.MOUSE_UP);
			wasDown = false;
		}
	}

	static function dispatch(type:String):Void
	{
		@:privateAccess
		FlxG.stage.dispatchEvent(new MouseEvent(type, true, false, FlxG.stage.__mouseX, FlxG.stage.__mouseY));
	}
}
