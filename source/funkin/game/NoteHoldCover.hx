package funkin.game;

/**
 * Hold Note Cover, a glow that appears on top of the receptor
 * while a sustain note is being held.
 *
 * Ported from the v-slice `NoteHoldCover` script, adapted to this engine's
 * note system (there's no `NoteStyle`/`SustainTrail` here, so the cover is
 * attached to its `Strum` instead).
 *
 * The flow is the same as the original:
 * `holdCoverStart` -> (onFinish) -> `holdCover` (loop) -> released early ->
 * hidden instantly (no splash) / fully finished -> (after END_DELAY) ->
 * `holdCoverEnd` -> (onFinish) -> hidden.
 */
class NoteHoldCover extends FlxSprite
{
	static inline final FRAMERATE_DEFAULT:Int = 24;

	/**
	 * The strum this cover is attached to.
	 * WARNING: It can be null
	 */
	public var strum:Strum = null;

	/**
	 * The current color of the cover (`Purple`, `Blue`, `Green` or `Red`).
	 */
	public var colorName:String = null;

	/**
	 * The current state of the cover.
	 */
	public var state:HoldCoverState = HoldCoverState.IDLE;

	/**
	 * Time left (in milliseconds) until the pending end sequence starts,
	 * `-1` when nothing is pending. Driven by `HoldCoverHandler`.
	 */
	public var endTimer:Float = -1;

	/**
	 * Accumulator (in milliseconds) used to tick the score by 1 point
	 * at a time while a sustain is being held. Driven by `HoldCoverHandler`.
	 */
	public var scoreTimer:Float = 0;

	/**
	 * How many milliseconds of holding = 1 score point.
	 * Smaller = faster score ticking. (tunable)
	 */
	public static inline final SCORE_TICK:Float = 20;

	public function new()
	{
		super();

		visible = false;
		antialiasing = true;
	}

	/**
	 * Shows the cover, playing the start animation.
	 * @param strum The strum to attach the cover to
	 * @param noteData The direction of the sustain being held (0-3)
	 */
	public function show(strum:Strum, noteData:Int):Void
	{
		this.strum = strum;
		ensureColor(noteData);

		scale.set(strum.strumLine.strumScale, strum.strumLine.strumScale);
		updateHitbox();

		visible = true;
		state = HoldCoverState.START;
		endTimer = -1;
		animation.play('start', true);

		syncToStrum();
	}

	/**
	 * Loads the atlas and ALL the animations for the given direction.
	 * We will recycle and reuse this sprite multiple times, only the color changes.
	 */
	function ensureColor(noteData:Int):Void
	{
		final color = switch (noteData % 4)
		{
			case 0: "Purple";
			case 1: "Blue";
			case 2: "Green";
			case 3: "Red";
			default: "Purple";
		};

		if (colorName == color && frames != null) return;
		colorName = color;

		frames = Paths.getSparrowAtlas('game/holdcovers/holdCover$color');
		animation.addByPrefix('start', 'holdCoverStart$color', FRAMERATE_DEFAULT, false);
		animation.addByPrefix('hold', 'holdCover$color', FRAMERATE_DEFAULT, true);
		animation.addByPrefix('end', 'holdCoverEnd$color', FRAMERATE_DEFAULT, false);
		animation.finishCallback = onAnimationFinished;
		updateHitbox();
	}

	/**
	 * Loops the hold animation. Called when the start animation finishes.
	 */
	public function playContinue():Void
	{
		animation.play('hold', true);
	}

	/**
	 * Plays the end animation. Called when the sustain is released or finishes.
	 */
	public function playEnd():Void
	{
		state = HoldCoverState.END;
		if (animation.exists('end'))
			animation.play('end', true);
		else
			hide();
	}

	/**
	 * Hides the cover completely.
	 */
	public function hide():Void
	{
		state = HoldCoverState.IDLE;
		visible = false;
		endTimer = -1;
		animation.stop();
	}

	public function onAnimationFinished(animationName:String):Void
	{
		if (!visible) return;

		if (animationName == 'start')
		{
			state = HoldCoverState.HOLD;
			playContinue();
		}
		else if (animationName == 'end')
		{
			// *lightning* *zap* *crackle*
			hide();
		}
	}

	/**
	 * Horizontal offset applied to the cover, to push it a bit to the left.
	 * Change this value to move the covers right/left.
	 */
	public static inline final X_OFFSET:Float = -10;
	/**
	 * Vertical offset applied to the cover, to push it a bit below the receptor.
	 * Change this value to move the covers up/down.
	 */
	public static inline final Y_OFFSET:Float = 50;
	/**
	 * Delay (in milliseconds) between the hold note FULLY finishing and the
	 * cover starting its end sequence (the end splash). Keep it below 1000
	 * (1 second). Change this value to make the cover end a bit later/earlier.
	 */
	public static inline final END_DELAY:Float = 0;
	/**
	 * How much EARLIER (in milliseconds) the cover starts its end sequence
	 * compared to the exact end of the hold note. Bigger = earlier.
	 * Change this value to move the cover's ending a bit earlier/later.
	 */
	public static inline final END_EARLY:Float = 45;

	/**
	 * Keeps the cover glued to the center of its strum (like the note splashes do),
	 * pushed left/down by `X_OFFSET`/`Y_OFFSET`.
	 */
	public function syncToStrum():Void
	{
		if (strum == null || !visible) return;

		cameras = strum.lastDrawCameras;
		scrollFactor.set(strum.scrollFactor.x, strum.scrollFactor.y);

		// In downscroll the HUD camera MIRRORS every sprite's Y position
		// (unless it's blacklisted in `noFlip`). The cover follows its mirrored
		// strum, so its offset has to be mirrored too - otherwise the glow ends
		// up ABOVE the receptor instead of sitting on it. Upscroll never
		// mirrors, so this changes nothing there.
		var yOff:Float = Y_OFFSET;
		var playState = PlayState.instance;
		var hud = playState != null ? playState.camHUD : null;
		if (hud != null && hud.downscroll && (hud.noFlip == null || hud.noFlip.indexOf(strum) == -1))
			yOff = -Y_OFFSET;

		setPosition(strum.x + 0.5 * (strum.width - width) + X_OFFSET, strum.y + 0.5 * (strum.height - height) + yOff);
	}
}
