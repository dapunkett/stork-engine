package funkin.menus;

import flixel.sound.FlxSoundData;
import flixel.sound.FlxSound;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.backend.chart.Chart;
import funkin.backend.chart.ChartData.ChartMetaData;
import funkin.backend.scripting.events.menu.MenuChangeEvent;
import funkin.backend.scripting.events.menu.freeplay.*;
import funkin.backend.system.Conductor;
import funkin.game.HealthIcon;
import funkin.savedata.FunkinSave;
import funkin.backend.system.Controls.Control;
import funkin.backend.TurboControls;

import funkin.backend.assets.ModsFolder;
import funkin.backend.assets.ModsFolderLibrary;
import funkin.backend.assets.IModsAssetLibrary;
import funkin.backend.assets.AssetSource;

using StringTools;

class FreeplayState extends MusicBeatState
{
	/**
	 * Array containing all of the songs' metadata.
	 */
	public var songs:Array<ChartMetaData> = [];

	/**
	 * Current song metadata
	 */
	public var curSong:Null<ChartMetaData>;

	/**
	 * Current song difficulties
	 */
	public var curDifficulties:Array<String>;

	/**
	 * songs[curSelected].metas.get(curDiffMetaIndices[curDifficulty])
	 */
	public var curDiffMetaKeys:Array<String> = [];

	/**
	 * Currently selected song
	 */
	public var curSelected:Int = 0;
	/**
	 * Currently selected difficulty
	 */
	public var curDifficulty:Int = 1;
	/**
	 * Currently selected coop/opponent mode
	 */
	public var curCoopMode:Int = 0;

	/**
	 * Official V-Slice animated back button (only added when touch controls are on).
	 */
	public var backButton:funkin.menus.ui.BackButton = null;

	/**
	 * Prevents double state switches while a transition/back animation is running.
	 */
	public var transitioning:Bool = false;

	/**
	 * Text containing the score info (PERSONAL BEST: 0)
	 */
	public var scoreText:FlxText;

	/**
	 * Text containing the current difficulty (< HARD >)
	 *
	 * Kept for scripts/events, but it is **not** added to the state anymore -
	 * the difficulty is shown by the Story-style arrow selector instead.
	 */
	public var diffText:FlxText;

	/**
	 * Text containing the current coop/opponent mode ([KEYBINDS] Co-Op mode)
	 */
	public var coopText:FlxText;

	// ---------------------------------------------------------------------
	// Story-menu style difficulty selector (same arrows + difficulty art)
	// ---------------------------------------------------------------------

	/** Red backdrop the difficulty art sits on. */
	public var diffBox:FlxSprite;
	/** Left arrow (Story's `menus/storymenu/assets` atlas). */
	public var diffLeftArrow:FlxSprite;
	/** Right arrow (Story's `menus/storymenu/assets` atlas). */
	public var diffRightArrow:FlxSprite;
	/** Sprite currently showing the difficulty art. */
	public var diffImageFront:FlxSprite;
	/** Sprite the incoming difficulty art animates into. */
	public var diffImageBack:FlxSprite;

	var __diffTweens:Array<FlxTween> = [];
	/** Difficulty name currently drawn by `diffImageFront`. */
	var __diffShownName:String = null;
	/** Seconds left before the pressed arrow returns to its idle frame. */
	var __diffArrowHold:Float = 0;
	/** Horizontal drag state for the difficulty selector. */
	var __diffDragX:Float = 0;
	var __diffDragY:Float = 0;
	var __diffDragActive:Bool = false;

	static inline var DIFF_BOX_WIDTH:Int = 240;
	static inline var DIFF_BOX_HEIGHT:Int = 116;
	static inline var DIFF_ARROW_GAP:Float = 10;
	static inline var DIFF_BOX_MARGIN:Int = 24;
	/** Never upscale the difficulty art past this (native art is small). */
	static inline var DIFF_IMAGE_MAX_SCALE:Float = 1.35;
	/** Seconds a difficulty change takes (official V-Slice value). */
	static inline var DIFF_TRANSITION_TIME:Float = 0.2;
	/**
	 * How far the art slides in/out, in pixels.
	 * Official FreeplayState uses 410 (90 -> 500 / -320).
	 */
	static inline var DIFF_SLIDE_DISTANCE:Float = 410;
	/** Seconds the press frame is held before going back to idle. */
	static inline var DIFF_ARROW_HOLD:Float = 0.15;
	/** Pixels of horizontal travel before a press counts as a swipe. */
	static inline var DIFF_SWIPE_THRESHOLD:Float = 40;

	/**
	 * Currently lerped score. Is updated to go towards `intendedScore`.
	 */
	public var lerpScore:Float = 0;
	/**
	 * Destination for the currently lerped score.
	 */
	public var intendedScore:Int = 0;

	/**
	 * Assigned FreeplaySonglist item.
	 */
	public var songList:FreeplaySonglist;
	/**
	 * Black background around the score, the difficulty text and the co-op text.
	 */
	public var scoreBG:FlxSprite;

	/**
	 * Background.
	 */
	public var bg:FlxSprite;

	/**
	 * Whenever the player can navigate and select
	 */
	public var canSelect:Bool = true;

	/**
	 * Group containing all of the alphabets
	 */
	public var grpSongs:FlxTypedGroup<Alphabet>;

	/**
	 * Whenever the currently selected song is playing.
	 */
	public var curPlaying:Bool = false;

	/**
	 * Array containing all of the icons.
	 */
	public var iconArray:Array<HealthIcon> = [];

	/**
	 * FlxInterpolateColor object for smooth transition between Freeplay colors.
	 */
	public var interpColor:FlxInterpolateColor;

	#if mobile
	/**
	 * Phones keep one fixed backdrop colour (BF's icon blue) instead of the
	 * per-song tint - the automatic colouring made the menu flash around.
	 */
	public static inline var MOBILE_BG_COLOR:FlxColor = 0xFF2FA9C9;
	#end

	public var upTurboControl:TurboControls;
	public var downTurboControl:TurboControls;
	public var turboBasics:Array<TurboBasic>;

	override function create()
	{
		CoolUtil.playMenuSong();
		songList = FreeplaySonglist.get();
		songs = songList.songs;

		for(k=>s in songs) {
			if (s.name == Options.freeplayLastSong) {
				curSelected = k;
			}
		}

		updateCurDifficulties();
		for(i=>diff in curDifficulties) {
			if (curDiffMetaKeys[i] == Options.freeplayLastVariation && diff == Options.freeplayLastDifficulty)
				curDifficulty = i;
		}

		updateCurSong();

		DiscordUtil.call("onMenuLoaded", ["Freeplay"]);

		upTurboControl = new TurboControls([Control.UP]);
		downTurboControl = new TurboControls([Control.DOWN]);
		turboBasics = [upTurboControl, downTurboControl];

		for (basic in turboBasics) {
			basic.delay = 0.6;
			basic.interval = 0.08;
		}

		super.create();

		// LOAD CHARACTERS

		bg = new FlxSprite(0, 0).loadAnimatedGraphic(Paths.image('menus/menuDesat'));
		#if mobile
		// fixed BF icon blue, no per-song tinting on phones
		bg.color = MOBILE_BG_COLOR;
		#else
		if (songs.length > 0)
			bg.color = songs[0].color;
		#end
		bg.antialiasing = true;
		// covers any screen aspect (the game follows the phone now)
		CoolUtil.coverScreen(bg);
		add(bg);

		grpSongs = new FlxTypedGroup<Alphabet>();
		add(grpSongs);

		for (i in 0...songs.length)
		{
			var songText:Alphabet = new Alphabet(0, (70 * i) + 30, songs[i].displayName, "bold");
			songText.isMenuItem = true;
			songText.targetY = i;
			grpSongs.add(songText);

			var icon:HealthIcon = new HealthIcon(songs[i].icon);
			icon.sprTracker = songText;
			if (Math.max(icon.width, icon.height) > 150) icon.setUnstretchedGraphicSize(150, 150);

			// using a FlxGroup is too much fuss!
			iconArray.push(icon);
			add(icon);

			// songText.x += 40;
			// DON'T PUT X IN THE FIRST PARAMETER OF new ALPHABET() !!
			// songText.screenCenter(X);
		}

		scoreText = new FlxText(FlxG.width * 0.7, 5, 0, "", 32);
		scoreText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, RIGHT);

		scoreBG = new FlxSprite(scoreText.x - 6, 0).makeGraphic(1, 1, 0xFF000000);
		scoreBG.alpha = 0.6;
		add(scoreBG);

		diffText = new FlxText(scoreText.x, scoreText.y + 36, 0, "", 24);
		diffText.font = scoreText.font;
		// NOTE: intentionally NOT added - the Story-style arrow selector below
		// is the only place the difficulty is shown now.

		coopText = new FlxText(diffText.x, diffText.y + diffText.height + 2, 0, "", 24);
		coopText.font = scoreText.font;
		add(coopText);

		add(scoreText);

		// Story difficulty selector, parked on the right under the score panel.
		buildDiffSelector();

		changeSelection(0, true);
		changeCoopMode(0, true);

		interpColor = new FlxInterpolateColor(bg.color);

		// Official V-Slice animated back button (touch screens only).
		backButton = addBackButton(goBack, -1, -1, null, 0.3);
	}

	function goBack():Void
	{
		if (transitioning)
			return;
		transitioning = true;
		CoolUtil.playMenuSFX(CANCEL, 0.7);
		FlxG.switchState(new MainMenuState());
	}

	#if PRELOAD_ALL
	/**
	 * How much time a song stays selected until it autoplays.
	 */
	public var timeUntilAutoplay:Float = 1;
	/**
	 * Whenever the song autoplays when hovered over.
	 */
	public var disableAutoPlay:Bool = false;
	/**
	 * Whenever the autoplayed song gets async loaded.
	 */
	public var disableAsyncLoading:Bool = #if desktop false #else true #end;
	/**
	 * Time elapsed since last autoplay. If this time exceeds `timeUntilAutoplay`, the currently selected song will play.
	 */
	public var autoplayElapsed:Float = 0;
	/**
	 * Whenever the currently selected song instrumental is playing.
	 */
	public var songInstPlaying:Bool = true;
	/**
	 * Path to the currently playing song instrumental.
	 */
	public var curPlayingInst:String = null;
	/**
	 * If it should play the song automatically.
	 */
	public var autoplayShouldPlay:Bool = true;
	#end

	private var TEXT_FREEPLAY_SCORE = TU.getRaw("freeplay.score");

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		__tapOnCurrentSong = false;
		if (__scrollSfxCooldown > 0)
			__scrollSfxCooldown -= elapsed;

		// The difficulty arrows only have a single press frame, so hold it for
		// a moment before dropping back to idle.
		if (__diffArrowHold > 0)
		{
			__diffArrowHold -= elapsed;
			if (__diffArrowHold <= 0)
			{
				if (diffLeftArrow != null && diffLeftArrow.animation != null && diffLeftArrow.animation.name == 'press')
					diffLeftArrow.animation.play('idle');
				if (diffRightArrow != null && diffRightArrow.animation != null && diffRightArrow.animation.name == 'press')
					diffRightArrow.animation.play('idle');
			}
		}

		if (FlxG.sound.music != null && FlxG.sound.music.volume < 0.7)
		{
			FlxG.sound.music.volume += 0.5 * elapsed;
		}

		lerpScore = lerp(lerpScore, intendedScore, 0.4);

		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;

		var selectedAnotherSong:Bool = false;
		if (canSelect) {
			for (basic in turboBasics) basic.update(elapsed);

			changeSelection((upTurboControl.activated ? -1 : 0) + (downTurboControl.activated ? 1 : 0) - FlxG.mouse.wheel);
			if (FlxG.keys.justPressed.HOME) changeSelection(-curSelected);
			if (FlxG.keys.justPressed.END) changeSelection(songs.length - 1 - curSelected);

			changeDiff((controls.LEFT_P ? -1 : 0) + (controls.RIGHT_P ? 1 : 0));
			changeCoopMode((controls.CHANGE_MODE ? 1 : 0)); // TODO: make this configurable
			// putting it before so that its actually smooth

			updateDiffSwipe();
			selectedAnotherSong = updateTouchDrag();

			updateOptionsAlpha();
		}

		scoreText.text = TEXT_FREEPLAY_SCORE.format([Math.round(lerpScore)]);
		// diffText is not on screen anymore, so it must not widen the panel.
		scoreBG.scale.set(MathUtil.maxSmart(scoreText.width, coopText.width) + 8, (coopText.visible ? coopText.y + coopText.height : 66));
		scoreBG.updateHitbox();
		scoreBG.x = FlxG.width - scoreBG.width;

		scoreText.x = coopText.x = scoreBG.x + 4;
		diffText.x = Std.int(scoreBG.x + ((scoreBG.width - diffText.width) / 2));

		#if !mobile
		interpColor.fpsLerpTo(curSong.color, 0.0625);
		bg.color = interpColor.color;
		#end

		#if PRELOAD_ALL
		var dontPlaySongThisFrame = false;
		autoplayElapsed += elapsed;
		if (!disableAutoPlay && !songInstPlaying && (autoplayElapsed > timeUntilAutoplay)) {
			if (curPlayingInst != (curPlayingInst = Paths.inst(curSong.name, curDifficulties[curDifficulty], curSong.instSuffix))) {
				var data = FlxSoundData.fromAssetKey(curPlayingInst, true);

				if (Options.streamedMusic || disableAsyncLoading) {
					if (data != null && autoplayShouldPlay) {
						if (!Options.streamedMusic && data.isStreamable) data.buffer.load();

						FlxG.sound.playMusic(data, 0);
						Conductor.changeBPM(curSong.bpm, curSong.beatsPerMeasure, curSong.stepsPerBeat);
					}
				}
				else if (data != null) {
					if (data.isStreamable) {
						data.buffer.loadAsync((_) -> {
							if (!autoplayShouldPlay) return;

							FlxG.sound.playMusic(data, 0);
							Conductor.changeBPM(curSong.bpm, curSong.beatsPerMeasure, curSong.stepsPerBeat);
						});
					}
					else if (autoplayShouldPlay) {
						FlxG.sound.playMusic(data, 0);
						Conductor.changeBPM(curSong.bpm, curSong.beatsPerMeasure, curSong.stepsPerBeat);
					}
				}
			}

			songInstPlaying = true;
			if (disableAsyncLoading && !Options.streamedMusic) dontPlaySongThisFrame = true;
		}
		#end

		if (!transitioning && (controls.BACK || FlxG.mouse.justPressedRight))
		{
			transitioning = true;
			CoolUtil.playMenuSFX(CANCEL, 0.7);
			FlxG.switchState(new MainMenuState());
		}

		#if sys
		if (FlxG.keys.justPressed.EIGHT && Sys.args().contains("-livereload"))
			convertChart();
		#end

		if ((controls.ACCEPT || (!selectedAnotherSong && __tapOnCurrentSong && grpSongs?.members[curSelected] != null)) #if PRELOAD_ALL && !dontPlaySongThisFrame #end)
		{
			select();
		}
	}

	override function destroy() {
		cancelDiffTweens();
		for (basic in turboBasics) basic.destroy();
		super.destroy();
	}

	var __opponentMode:Bool = false;
	var __coopMode:Bool = false;

	function updateCoopModes() {
		__opponentMode = false;
		__coopMode = false;
		if (curSong.coopAllowed && curSong.opponentModeAllowed) {
			__opponentMode = curCoopMode % 2 == 1;
			__coopMode = curCoopMode >= 2;
		} else if (curSong.coopAllowed) {
			__coopMode = curCoopMode == 1;
		} else if (curSong.opponentModeAllowed) {
			__opponentMode = curCoopMode == 1;
		}
	}

	/**
	 * Selects the current song.
	 */
	public function select() {
		if (transitioning) return;

		updateCoopModes();

		if (curDifficulties.length == 0) return;

		var event = event("onSelect", EventManager.get(FreeplaySongSelectEvent).recycle(curSong.name, curDifficulties[curDifficulty], curSong.variant, __opponentMode, __coopMode));

		if (event.cancelled) return;

		transitioning = true;

		#if PRELOAD_ALL
		autoplayShouldPlay = false;
		#end

		Options.freeplayLastSong = curSong.name;
		Options.freeplayLastDifficulty = curDifficulties[curDifficulty];
		Options.freeplayLastVariation = curSong.variant;

		PlayState.loadSong(event.song, event.difficulty, event.variant, event.opponentMode, event.coopMode);
		FlxG.switchState(new PlayState());
	}

	public function convertChart() {
		trace('Converting ${curSong.name} ${curDifficulties[curDifficulty]} ${curSong.variant} to Stork format...');
		var chart = Chart.parse(curSong.name, curDifficulties[curDifficulty], curSong.variant);
		Chart.save(chart, curDifficulties[curDifficulty], curSong.variant);
	}

	/**
	 * Changes the current difficulty
	 * @param change How much to change.
	 * @param force Force the change if `change` is equal to 0
	 */
	public function changeDiff(change:Int = 0, force:Bool = false) {
		if (change == 0 && !force) return;

		var validDifficulties = curDifficulties.length > 0;
		var event = event("onChangeDiff", EventManager.get(MenuChangeEvent).recycle(curDifficulty, validDifficulties ? FlxMath.wrap(curDifficulty + change, 0, curDifficulties.length-1) : 0, change));

		if (event.cancelled) {
			if (force) updateCurSong();
			return;
		}

		var prevSong = curSong;
		curDifficulty = event.value;
		updateCurSong();
		updateScore();

		#if PRELOAD_ALL
		if (curSong != prevSong) {
			autoplayElapsed = 0;
			songInstPlaying = false;
		}
		#end

		var text = validDifficulties ? curDifficulties[curDifficulty].toUpperCase() + (curSong != songs[curSelected] ? ' (${curSong.variant.toUpperCase()})' : '') : '-';
		diffText.text = curDifficulties.length > 1 ? '< $text >' : text;

		if (change != 0)
			pressDiffArrow(change < 0 ? diffLeftArrow : diffRightArrow);
		refreshDiffSelector(change);
	}

	// ---------------------------------------------------------------------
	// Story-style difficulty selector
	// ---------------------------------------------------------------------

	/**
	 * Builds the selector: Story's left/right arrows plus a red box holding the
	 * Story difficulty art. Positioned once, right aligned to the screen and
	 * parked roughly half way down, exactly where the old text used to point.
	 */
	function buildDiffSelector():Void
	{
		// Purely a layout/touch anchor - it is fully transparent so nothing
		// sits behind the difficulty art.
		diffBox = new FlxSprite().makeGraphic(DIFF_BOX_WIDTH, DIFF_BOX_HEIGHT, 0x00000000);

		diffImageBack = makeDiffImage();
		diffImageFront = makeDiffImage();
		diffLeftArrow = makeDiffArrow('left');
		diffRightArrow = makeDiffArrow('right');

		for (spr in [diffBox, diffImageBack, diffImageFront, diffLeftArrow, diffRightArrow])
		{
			spr.scrollFactor.set(0, 0);
			add(spr);
		}

		layoutDiffSelector();
	}

	function makeDiffImage():FlxSprite
	{
		var spr = new FlxSprite();
		spr.visible = false;
		spr.antialiasing = true;
		return spr;
	}

	function makeDiffArrow(dir:String):FlxSprite
	{
		var arrow = new FlxSprite();
		var frames = Paths.getFrames('menus/storymenu/assets');
		if (frames != null)
		{
			arrow.frames = frames;
			arrow.animation.addByPrefix('idle', 'arrow $dir');
			arrow.animation.addByPrefix('press', 'arrow push $dir', 24, false);
			arrow.animation.play('idle');
			arrow.updateHitbox();
		}
		arrow.antialiasing = true;
		return arrow;
	}

	/** Static layout - the box sits right of centre, under the score panel. */
	function layoutDiffSelector():Void
	{
		if (diffBox == null || diffLeftArrow == null || diffRightArrow == null) return;

		var arrowW = Math.max(diffLeftArrow.width, diffRightArrow.width);
		var arrowH = Math.max(diffLeftArrow.height, diffRightArrow.height);
		var totalW = arrowW + DIFF_ARROW_GAP + DIFF_BOX_WIDTH + DIFF_ARROW_GAP + arrowW;
		var totalH = Math.max(DIFF_BOX_HEIGHT, arrowH);

		var left = FlxG.width - DIFF_BOX_MARGIN - totalW;
		var top = FlxG.height * 0.43 - totalH * 0.5;

		diffLeftArrow.setPosition(left, top + (totalH - diffLeftArrow.height) * 0.5);
		diffBox.setPosition(left + arrowW + DIFF_ARROW_GAP, top + (totalH - DIFF_BOX_HEIGHT) * 0.5);
		diffRightArrow.setPosition(diffBox.x + diffBox.width + DIFF_ARROW_GAP, top + (totalH - diffRightArrow.height) * 0.5);

		centerDiffImage(diffImageFront);
		centerDiffImage(diffImageBack);
	}

	function centerDiffImage(sprite:FlxSprite):Void
	{
		if (sprite == null || diffBox == null) return;
		sprite.x = diffBox.x + (diffBox.width - sprite.width) * 0.5;
		sprite.y = diffBox.y + (diffBox.height - sprite.height) * 0.5;
	}

	function overlapsDiffSelector():Bool
	{
		if (diffBox == null || !diffBox.visible || diffLeftArrow == null || diffRightArrow == null) return false;
		return FlxG.mouse.overlaps(diffBox) || FlxG.mouse.overlaps(diffLeftArrow) || FlxG.mouse.overlaps(diffRightArrow);
	}

	function setDiffSelectorVisible(value:Bool):Void
	{
		if (diffBox == null) return;
		diffBox.visible = value;
		diffLeftArrow.visible = value;
		diffRightArrow.visible = value;
		if (!value)
		{
			if (diffImageFront != null) diffImageFront.visible = false;
			if (diffImageBack != null) diffImageBack.visible = false;
		}
	}

	function pressDiffArrow(arrow:FlxSprite):Void
	{
		if (arrow == null || arrow.animation == null || diffBox == null || !diffBox.visible) return;
		arrow.animation.play('press', true);
		__diffArrowHold = DIFF_ARROW_HOLD;
	}

	/** Loads a difficulty PNG into `sprite` and fits it inside the red box. */
	function loadDiffGraphic(sprite:FlxSprite, name:String):Bool
	{
		if (sprite == null) return false;

		var path = Paths.image('menus/storymenu/difficulties/${name.toLowerCase()}');
		if (path == null || !Assets.exists(path)) return false;

		sprite.loadGraphic(path);

		var fit = Math.min((DIFF_BOX_WIDTH - 24) / sprite.frameWidth, (DIFF_BOX_HEIGHT - 20) / sprite.frameHeight);
		if (fit > DIFF_IMAGE_MAX_SCALE) fit = DIFF_IMAGE_MAX_SCALE;
		sprite.scale.set(fit, fit);
		sprite.updateHitbox();
		return true;
	}

	function cancelDiffTweens():Void
	{
		for (tween in __diffTweens)
			if (tween != null) tween.cancel();
		__diffTweens.resize(0);
	}

	/**
	 * Swaps the difficulty art exactly like the official V-Slice Freeplay:
	 * the new art slides in from the side it belongs to while the old one
	 * slides out the other way - both over 0.2s with `FlxEase.circInOut`.
	 * The incoming art also starts at alpha 0.5 and pops to full after a
	 * single frame, just like the original. No rotation anywhere.
	 *
	 * `dir == 0` means the song changed instead of the difficulty, which
	 * swaps the art with no animation at all.
	 */
	function refreshDiffSelector(dir:Int):Void
	{
		if (diffBox == null) return;

		var name:String = null;
		if (curDifficulties != null && curDifficulty >= 0 && curDifficulty < curDifficulties.length)
			name = curDifficulties[curDifficulty];

		if (name == null || name == "")
		{
			cancelDiffTweens();
			setDiffSelectorVisible(false);
			__diffShownName = null;
			return;
		}

		if (name == __diffShownName)
		{
			setDiffSelectorVisible(true);
			return;
		}

		cancelDiffTweens();
		// A cancelled entry tween can leave the outgoing art half transparent.
		if (diffImageFront != null) diffImageFront.alpha = 1;

		var outgoing = diffImageFront;
		var incoming = diffImageBack;

		if (!loadDiffGraphic(incoming, name))
		{
			// No art for this difficulty - don't leave an empty box around.
			incoming.visible = false;
			setDiffSelectorVisible(false);
			__diffShownName = null;
			return;
		}

		setDiffSelectorVisible(true);

		var cx = diffBox.x + diffBox.width * 0.5;
		var cy = diffBox.y + diffBox.height * 0.5;
		var restX = cx - incoming.width * 0.5;
		var restY = cy - incoming.height * 0.5;

		incoming.y = restY;
		incoming.angle = 0;
		incoming.visible = true;

		var slide = dir != 0 && outgoing != null && outgoing != incoming && outgoing.visible;

		if (slide)
		{
			// Official FreeplayState: next -> the new art comes from the right
			// and the old one leaves to the left, prev -> the exact opposite.
			var slideBy = DIFF_SLIDE_DISTANCE * dir;

			incoming.x = restX + slideBy;
			incoming.alpha = 0.5;

			var outRestX = cx - outgoing.width * 0.5;
			__diffTweens.push(FlxTween.tween(outgoing, {x: outRestX - slideBy}, DIFF_TRANSITION_TIME, {
				ease: FlxEase.circInOut,
				onComplete: _ -> {
					outgoing.visible = false;
					outgoing.x = outRestX;
					outgoing.angle = 0;
				}
			}));
			__diffTweens.push(FlxTween.tween(incoming, {x: restX}, DIFF_TRANSITION_TIME, {ease: FlxEase.circInOut}));
			// Official: hold alpha at 0.5 for exactly one frame, then snap to 1.
			__diffTweens.push(FlxTween.tween(incoming, {alpha: 1}, 0.001, {startDelay: 1 / 24}));
		}
		else
		{
			// The song changed instead of the difficulty: plain swap.
			incoming.x = restX;
			incoming.alpha = 1;
			if (outgoing != null && outgoing != incoming) outgoing.visible = false;
		}

		diffImageFront = incoming;
		diffImageBack = outgoing;
		__diffShownName = name;
	}

	/**
	 * Touch/mouse handling for the selector: swipe left/right to change the
	 * difficulty, or tap an arrow. Runs before the song list drag so a gesture
	 * that starts here never scrolls the list.
	 */
	function updateDiffSwipe():Void
	{
		if (diffBox == null || !diffBox.visible)
		{
			__diffDragActive = false;
			return;
		}

		// The animated back button owns its own clicks.
		if (backButton != null && (backButton.holding || backButton.confirming))
		{
			__diffDragActive = false;
			return;
		}

		if (FlxG.mouse.justPressed)
		{
			__diffDragX = FlxG.mouse.x;
			__diffDragY = FlxG.mouse.y;
			__diffDragActive = overlapsDiffSelector();
		}

		if (!__diffDragActive) return;

		var dx = FlxG.mouse.x - __diffDragX;
		var dy = FlxG.mouse.y - __diffDragY;

		if (FlxG.mouse.pressed)
		{
			// Swipe left -> next difficulty, swipe right -> previous one.
			if (Math.abs(dx) >= DIFF_SWIPE_THRESHOLD && Math.abs(dx) > Math.abs(dy))
			{
				__diffDragActive = false;
				changeDiff(dx > 0 ? -1 : 1);
			}
			return;
		}

		// Released without dragging: treat it as a tap on one of the arrows.
		__diffDragActive = false;
		if (Math.abs(dx) < DIFF_SWIPE_THRESHOLD && Math.abs(dy) < DIFF_SWIPE_THRESHOLD)
		{
			if (FlxG.mouse.overlaps(diffLeftArrow)) changeDiff(-1);
			else if (FlxG.mouse.overlaps(diffRightArrow)) changeDiff(1);
		}
	}

	function updateScore() {
		if (curDifficulties.length == 0) {
			intendedScore = 0;
			return;
		}
		updateCoopModes();
		var changes:Array<HighscoreChange> = [];
		if (__coopMode) changes.push(CCoopMode);
		if (__opponentMode) changes.push(COpponentMode);
		var saveData = FunkinSave.getSongHighscore(curSong.name, curDifficulties[curDifficulty], curSong.variant, changes);
		intendedScore = saveData.score;
	}

	/**
	 * Array containing all labels for Co-Op / Opponent modes.
	 */
	public var coopLabels:Array<String> = [
		TU.translate("freeplay.solo"),
		TU.translate("freeplay.opponentMode"),
		TU.translate("freeplay.coopMode"),
		TU.translate("freeplay.coopModeSwitched")
	];

	/**
	 * Change the current coop mode context.
	 * @param change How much to change
	 * @param force Force the change, even if `change` is equal to 0.
	 */
	public function changeCoopMode(change:Int = 0, force:Bool = false) {
		if (change == 0 && !force) return;
		if (!curSong.coopAllowed && !curSong.opponentModeAllowed) return;

		var bothEnabled = curSong.coopAllowed && curSong.opponentModeAllowed;
		var event = event("onChangeCoopMode", EventManager.get(MenuChangeEvent).recycle(curCoopMode, FlxMath.wrap(curCoopMode + change, 0, bothEnabled ? 3 : 1), change));

		if (event.cancelled) return;

		curCoopMode = event.value;

		updateScore();

		var coopBinds = [CoolUtil.keyToString(Options.P1_CHANGE_MODE[0]), CoolUtil.keyToString(Options.P2_CHANGE_MODE[0])].filter(x -> x != "---");
		if (coopBinds.length == 2 && coopBinds[1] == coopBinds[0]) coopBinds.pop();
		else if (coopBinds.length == 0) coopBinds.push("---");

		var key = '[${coopBinds.join(" / ")}] ';

		if (bothEnabled) {
			coopText.text = key + coopLabels[curCoopMode];
		} else {
			coopText.text = key + coopLabels[curCoopMode * (curSong.coopAllowed ? 2 : 1)];
		}
	}

	/**
	 * Change the current selection.
	 * @param change How much to change
	 * @param force Force the change, even if `change` is equal to 0.
	 */
	/** Distance (px) a touch/mouse has to move before it counts as a list drag. */
	static inline var TOUCH_DRAG_THRESHOLD:Float = 24;
	/** Distance (px) of dragging that moves the song selection by one entry. */
	static inline var TOUCH_DRAG_STEP:Float = 156; // 1.3 * Alphabet.itemHeight

	var __dragOriginY:Float = -1;
	var __dragLastY:Float = 0;
	var __dragAccum:Float = 0;
	var __dragging:Bool = false;
	var __pendingClickSong:Int = -1;
	var __tapOnCurrentSong:Bool = false;

	/** Throttles the scroll SFX so dragging doesn't machine-gun the sound. */
	var __scrollSfxCooldown:Float = 0;

	/** A drag-driven selection change (throttled sound). */
	function dragChangeSelection(change:Int):Void
	{
		changeSelection(change);
		__scrollSfxCooldown = 0.15;
	}

	/**
	 * Touch/mouse scrolling for the song list (V-Slice style), plus tap-to-select.
	 *
	 * - dragging the list up/down changes the selection (one song per 156px)
	 * - a tap (press + release without dragging) selects the song under the finger
	 *
	 * @return `true` when a *different* song got selected by the tap, so the
	 *         regular accept handler must not fire that same frame.
	 */
	function updateTouchDrag():Bool
	{
		// The animated back button owns its own clicks.
		if (backButton != null && (backButton.holding || backButton.confirming))
		{
			resetDrag();
			return false;
		}

		if (FlxG.mouse.justPressed)
		{
			__dragOriginY = __dragLastY = FlxG.mouse.y;
			__dragAccum = 0;
			__dragging = false;
			__pendingClickSong = -1;

			// Anything that starts on the difficulty selector belongs to it.
			if (overlapsDiffSelector())
			{
				__dragOriginY = -1;
				return false;
			}

			if (grpSongs != null)
				for (index => sprite in grpSongs.members)
					if (sprite != null && FlxG.mouse.overlaps(sprite))
					{
						__pendingClickSong = index;
						break;
					}
		}

		if (FlxG.mouse.pressed && __dragOriginY >= 0)
		{
			if (!__dragging && Math.abs(FlxG.mouse.y - __dragOriginY) > TOUCH_DRAG_THRESHOLD)
				__dragging = true;

			if (__dragging)
			{
				var dy = FlxG.mouse.y - __dragLastY;
				__dragLastY = FlxG.mouse.y;
				__dragAccum += dy;

				// Finger moved down -> the list moves up (previous songs).
				// NOTE: consume the accumulator in the SAME direction it grew,
				// otherwise this loop never ends (it used to invert the sign).
				var steps:Int = 0;
				while (Math.abs(__dragAccum) >= TOUCH_DRAG_STEP && steps < 5)
				{
					steps++;
					if (__dragAccum > 0)
					{
						__dragAccum -= TOUCH_DRAG_STEP;
						dragChangeSelection(-1);
					}
					else
					{
						__dragAccum += TOUCH_DRAG_STEP;
						dragChangeSelection(1);
					}
				}
			}
		}

		if (__dragOriginY >= 0 && (FlxG.mouse.justReleased || !FlxG.mouse.pressed))
		{
			if (!__dragging && __pendingClickSong >= 0)
			{
				if (__pendingClickSong != curSelected)
				{
					changeSelection(__pendingClickSong - curSelected);
					resetDrag();
					return true;
				}
				__tapOnCurrentSong = true;
			}
			resetDrag();
		}

		return false;
	}

	function resetDrag():Void
	{
		__dragOriginY = -1;
		__dragLastY = 0;
		__dragAccum = 0;
		__dragging = false;
		__pendingClickSong = -1;
	}

	public function changeSelection(change:Int = 0, force:Bool = false) {
		if (change == 0 && !force) return;
		if (songs.length == 0) return;

		var event = event("onChangeSelection", EventManager.get(MenuChangeEvent).recycle(curSelected, FlxMath.wrap(curSelected + change, 0, songs.length-1), change));
		if (event.cancelled) return;

		curSelected = event.value;
		if (event.playMenuSFX && __scrollSfxCooldown <= 0) CoolUtil.playMenuSFX(SCROLL, 0.7);

		var prevDiff = curDifficulties[curDifficulty], prevVariant = curDiffMetaKeys[curDifficulty];
		updateCurDifficulties();

		for (i => diff in curDifficulties) if (diff == prevDiff && curDiffMetaKeys[i] == prevVariant) {
			curDifficulty = i;
			break;
		}

		changeDiff(0, true);
		changeCoopMode(0, true);

		#if PRELOAD_ALL
		autoplayElapsed = 0;
		songInstPlaying = false;
		#end

		coopText.visible = curSong.coopAllowed || curSong.opponentModeAllowed;
	}

	function updateOptionsAlpha() {
		var event = event("onUpdateOptionsAlpha", EventManager.get(FreeplayAlphaUpdateEvent).recycle(0.6, 0.45, 1, 1, 0.25));
		if (event.cancelled) return;

		final idleAlpha = #if PRELOAD_ALL songInstPlaying ? event.idlePlayingAlpha : #end event.idleAlpha;
		final selectedAlpha = #if PRELOAD_ALL songInstPlaying ? event.selectedPlayingAlpha : #end event.selectedAlpha;

		for (i in 0...iconArray.length)
			iconArray[i].alpha = lerp(iconArray[i].alpha, idleAlpha, event.lerp);

		iconArray[curSelected].alpha = selectedAlpha;

		for (i=>item in grpSongs.members)
		{
			item.targetY = i - curSelected;

			item.alpha = lerp(item.alpha, idleAlpha, event.lerp);

			if (item.targetY == 0)
				item.alpha = selectedAlpha;
		}
	}

	function updateCurDifficulties() {
		curDiffMetaKeys.resize(0);
		// the list can legitimately be empty (no readable song metadata yet) -
		// never index into it blindly, this used to be a Null Object Reference
		if (songs.length == 0 || curSelected < 0 || curSelected >= songs.length || songs[curSelected] == null) {
			curDifficulties = [];
			return;
		}
		curDifficulties = songs[curSelected].difficulties.copy();
		for (i in 0...curDifficulties.length) curDiffMetaKeys.push(null);
		
		if (songs[curSelected].variants != null) {
			var meta:ChartMetaData;
			for (variant in songs[curSelected].variants) if ((meta = songs[curSelected].metas.get(variant)) != null) {
				curDifficulties = curDifficulties.concat(meta.difficulties);
				for (i in 0...meta.difficulties.length) curDiffMetaKeys.push(variant);
			}
		}
	}

	function updateCurSong() {
		var song = songs[curSelected];
		if (song == null) curSong = null;
		else if ((curSong = song.metas.get(curDiffMetaKeys[curDifficulty])) == null)
			curSong = song;
	}
}

class FreeplaySonglist {
	public var songs:Array<ChartMetaData> = [];
	public static final EXCLUDE_SUBFOLDERS:Array<String> = ['charts', 'scripts', 'song'];

	public function new() {}

	public static function isSubSongDirectory(subs:Array<String>):Bool {
		for (i in EXCLUDE_SUBFOLDERS) {
			// that one guy that capitalizes their song and charts folder
			if (subs.contains(i.toLowerCase())) return false;
		}
		return true;
	}

	// todo: make this better
	public function getSongsFromSource(source:AssetSource = BOTH, useTxt:Bool = true, ?startDir:String = 'songs/', ?flatten:Bool = true) {
		var totalSongsFound:Array<String> = [];
		var mods:Array<IModsAssetLibrary> = ModsFolder.getLoadedModsLibs(true);
		// addon songs appear lower than the mod's main music now
		// (bounded rotation - the old unbounded loop spun forever whenever the
		// current mod folder wasn't in the list, which is the normal case on
		// Android where there are no mods at all)
		var rotate:Int = mods.length;
		while (rotate-- > 0 && mods.length > 0 && mods[0] != null
			&& mods[0].modName != (ModsFolder.currentModFolder ?? 'assets'))
			mods.insert(0, mods.pop());
		if (source != BOTH) {
			var i:Int = 0;
			while (i < mods.length) {
				final thisMod = mods[i];
				if (thisMod == null) {
					mods.remove(thisMod);
					continue;
				}
				if (
					((source == MODS) && (thisMod.modName == 'assets'))
					|| ((source == SOURCE) && (thisMod.modName != 'assets'))
				)
					mods.remove(thisMod);
				else i++;
			}
		}
		var i:Int = 0;
		while (i < mods.length) {
			final rawMod:IModsAssetLibrary = mods[i++];
			if (rawMod == null) continue;
			// `exists()` lives on AssetLibrary while `getFolders()` lives on the
			// interface. On Android the base library is an EmbeddedAssetsLibrary
			// instead of a ModsFolderLibrary, so the old downcast to that
			// concrete class dispatched through the wrong vtable and produced an
			// empty / one-entry song list.
			if (!(rawMod is lime.utils.AssetLibrary)) continue;
			final modLib:lime.utils.AssetLibrary = cast rawMod;
			final modsLib:IModsAssetLibrary = rawMod;

			final modName = modsLib.modName;
			var songsFound:Array<String> = [];

			if (useTxt) {
				var oldPath = Paths.txt('freeplaySonglist/LIB_$modName');
				var newPath = Paths.txt('config/freeplaySonglist/LIB_$modName');

				if (modLib.exists(newPath, "TEXT")) {
					for (i in CoolUtil.coolTextFile(newPath)) songsFound.push(i);
				} else if (modLib.exists(oldPath, "TEXT")) {
					Logs.warn("data/freeplaySonglist.txt is deprecated and will be removed in the future. Please move the file to data/config/", DARKYELLOW, "FreeplaySonglist");
					for (i in CoolUtil.coolTextFile(oldPath)) songsFound.push(i);
				}
				for (s in songsFound) totalSongsFound.push(s);
			}
			if (songsFound.length < 1 || !useTxt) {
				// only scan the songs folder in this library (assets/ is automatically replaced)
				var songDirs = modsLib.getFolders('assets/' + startDir);
				function scanForSongs(a:Array<Dynamic>, startDir:String, ?multiScan:Bool = false) {
					for (i in a) {
						var subs = modsLib.getFolders('$startDir$i/');
						if (isSubSongDirectory(subs)) {
							if (multiScan) scanForSongs(subs, '$startDir$i/');
							else songsFound.push(StringTools.trim(i + '/'));
						}
						else songsFound.push(StringTools.trim(i));
					}
				}
				scanForSongs(songDirs, 'assets/' + startDir, flatten);
				for (s in songsFound) if (totalSongsFound.indexOf(s) == -1) totalSongsFound.push(s); // dont allow any duplicates
			}
		}
		// put folders at the top (in chart editor)
		totalSongsFound = totalSongsFound.filter(a -> a.endsWith('/'))
			.concat(totalSongsFound.filter(a -> !a.endsWith('/')));
		if (totalSongsFound.length > 0) {
			var loadedAny:Bool = false;
			for (s in totalSongsFound) {
				final meta = Chart.loadChartMeta(startDir.substr('songs/'.length) + s, source == MODS);
				// a song without readable metadata must never end up as a null
				// entry - FreeplayState crashes on `songs[i].name` / `.difficulties`
				if (meta == null) {
					Logs.warn('Skipping freeplay song with no metadata: $s', "FreeplaySonglist");
					continue;
				}
				songs.push(meta);
				loadedAny = true;
			}
			return !loadedAny;
		}
		return true;
	}

	public static function get(useTxt:Bool = true, ?startDir:String = 'songs/', ?flatten:Bool = true) {
		var songList = new FreeplaySonglist();

		switch(Flags.SONGS_LIST_MOD_MODE) {
			case 'prepend':
				songList.getSongsFromSource(MODS, useTxt, startDir, flatten);
				songList.getSongsFromSource(SOURCE, useTxt, startDir, flatten);
			case 'append':
				songList.getSongsFromSource(SOURCE, useTxt, startDir, flatten);
				songList.getSongsFromSource(MODS, useTxt, startDir, flatten);
			default /*case 'override'*/:
				// appends addon songs after base game songs,
				// because old behavior would clear base game songs either way
				if (ModsFolder.currentModFolder == null) {
					songList.getSongsFromSource(SOURCE, useTxt, startDir, flatten);
					songList.getSongsFromSource(MODS, useTxt, startDir, flatten);
				} else if (songList.getSongsFromSource(MODS, useTxt, startDir, flatten))
					songList.getSongsFromSource(SOURCE, useTxt, startDir, flatten);
		}

		return songList;
	}
}
