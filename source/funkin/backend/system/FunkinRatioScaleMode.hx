package funkin.backend.system;

import flixel.system.scaleModes.RatioScaleMode;

class FunkinRatioScaleMode extends RatioScaleMode {
	@:isVar public var width(get, set):Null<Int> = null;
	@:isVar public var height(get, set):Null<Int> = null;

	public override function updateGameSize(Width:Int, Height:Int):Void
	{
		#if android
		// Follow the device aspect ratio exactly so the game fills the whole
		// screen: no black bars, no stretching and no cropped UI. Only the
		// logical width changes (720 height stays), so every layout that reads
		// `FlxG.width` - strumlines, menus, the mobile hitboxes - follows the
		// phone automatically and touch positions stay pixel exact.
		if (Width > 0 && Height > 0 && FlxG.initialHeight > 0)
		{
			final target:Int = Std.int(Math.max(480, Math.round(FlxG.initialHeight * (Width / Height))));
			// Writing `width` can go through `set_width`, which calls
			// `FlxG.game.onResize()` and lands back here - so only write when
			// the value actually changes, which bounds the recursion to one
			// extra pass. `gameSize`/`applyGameSize` are idempotent, so the
			// inner pass finishing first is harmless.
			if (this.width != target)
				this.width = target;
			gameSize.x = Width;
			gameSize.y = Height;
			applyGameSize();
			return;
		}
		#end

		var ratio:Float = width / height;
		var realRatio:Float = Width / Height;

		var scaleY:Bool = realRatio < ratio;
		if (fillScreen)
		{
			scaleY = !scaleY;
		}

		if (scaleY)
		{
			gameSize.x = Width;
			gameSize.y = Math.floor(gameSize.x / ratio);
		}
		else
		{
			gameSize.y = Height;
			gameSize.x = Math.floor(gameSize.y * ratio);
		}

		applyGameSize();
	}

	/**
	 * Pushes the computed game size into the cameras and `FlxG.width/height`.
	 * The camera check runs against the *previous* size, which is what makes a
	 * width change (1280 -> phone width) propagate to already created cameras.
	 */
	function applyGameSize():Void
	{
		@:privateAccess {

			for(c in FlxG.cameras.list) {
				if (c.width == FlxG.width && c.height == FlxG.height) {
					c.width = width;
					c.height = height;
				}
			}

			FlxG.width = width;
			FlxG.height = height;
		}
	}

	public function resetSize() {
		width = null;
		height = null;
	}
	private inline function get_width():Null<Int>
		return this.width == null ? FlxG.initialWidth : this.width;
	private inline function get_height():Null<Int>
		return this.height == null ? FlxG.initialHeight : this.height;
	private inline function set_width(v:Null<Int>):Null<Int> {
		this.width = v;
		@:privateAccess
		FlxG.game.onResize(null);
		return v;
	}
	private inline function set_height(v:Null<Int>):Null<Int> {
		this.height = v;
		@:privateAccess
		FlxG.game.onResize(null);
		return v;
	}
}