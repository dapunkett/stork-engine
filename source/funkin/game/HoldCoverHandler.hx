package funkin.game;

import funkin.backend.system.Conductor;

/**
 * Handles the Hold Note Covers (the glow that appears on the receptors
 * while a sustain note is being held).
 *
 * Creates one `NoteHoldCover` per strum, and keeps them in sync with the
 * strums: shows the cover while a sustain is being held on that strum,
 * hides it instantly if the player releases early (no end splash), and
 * plays the end animation once the sustain has FULLY finished, after
 * `NoteHoldCover.END_DELAY` ms.
 */
class HoldCoverHandler extends FlxTypedGroup<NoteHoldCover>
{
	/**
	 * Whenever the covers have been created for the current strumlines.
	 */
	var initialized:Bool = false;

	public function new()
	{
		super();
	}

	public override function update(elapsed:Float)
	{
		super.update(elapsed);

		var playState = PlayState.instance;
		if (playState == null || playState.strumLines == null) return;

		// the strums are created after this handler, so we create the covers on the first update
		if (!initialized)
		{
			initialized = true;
			for (strumLine in playState.strumLines.members)
			{
				if (strumLine == null) continue;
				for (strum in strumLine.members)
				{
					if (strum == null) continue;

					var cover = new NoteHoldCover();
					cover.strum = strum;
					add(cover);
				}
			}
		}

		for (cover in members)
		{
			if (cover == null || cover.strum == null) continue;

			var strum = cover.strum;
			var strumLine = strum.strumLine;
			if (strumLine == null || strumLine.notes == null) continue;

			// mini mode (official mobile "Arrows" layout): the opponent only
			// shows its small receptors up top, so its covers stay hidden too
			if (strumLine.miniMode)
			{
				if (cover.state != HoldCoverState.IDLE) cover.hide();
				continue;
			}

			// if the strumline got hidden, hide the cover immediately
			if (!strumLine.visible || !strum.exists || !strum.visible)
			{
				if (cover.state != HoldCoverState.IDLE) cover.hide();
				continue;
			}

			// check if there's a sustain being held on this strum right now
			var pressed = strumLine.cpu || strum.__getPressed(strumLine);
			var sustainActive = false;
			var direction = 0;

			// only scan the notes when the cover could show (input held) or is
			// currently visible (so we can tell WHY it has to end)
			if (pressed || cover.state != HoldCoverState.IDLE)
			{
				var songPos = Conductor.songPosition;
				for (note in strumLine.notes.members)
				{
					if (note == null || !note.alive || !note.exists) continue;
					if (note.strumID != strum.ID || !note.isSustainNote) continue;
					if (note.sustainParent == null || !note.sustainParent.wasGoodHit) continue;
					// END_EARLY makes the cover start its end sequence a bit before the note fully ends
					if (note.strumTime + note.sustainLength - NoteHoldCover.END_EARLY <= songPos) continue;

					sustainActive = true;
					direction = note.strumID % 4;
					break;
				}
			}

			if (sustainActive && pressed)
			{
				// a hold is active (again): cancel any pending end sequence
				cover.endTimer = -1;
				// (re)show the cover if it isn't already looping the hold animation
				if (cover.state == HoldCoverState.IDLE || cover.state == HoldCoverState.END)
					cover.show(strum, direction);

				// tick the score by 1 point at a time while holding (player side only)
				if (!strumLine.cpu)
				{
					cover.scoreTimer += elapsed * 1000;
					while (cover.scoreTimer >= NoteHoldCover.SCORE_TICK)
					{
						cover.scoreTimer -= NoteHoldCover.SCORE_TICK;
						playState.songScore++;
					}
				}
			}
			else
			{
				cover.scoreTimer = 0;

				if (cover.state == HoldCoverState.START || cover.state == HoldCoverState.HOLD)
				{
					if (sustainActive)
					{
						// the player released in the middle of the note:
						// NO end splash, the cover just disappears
						cover.hide();
					}
					else if (cover.endTimer < 0)
					{
						// the hold note has FULLY finished: start the end sequence
						// after END_DELAY ms (tunable in NoteHoldCover.hx, keep < 1000)
						cover.endTimer = NoteHoldCover.END_DELAY;
					}
				}
			}

			// tick the pending end sequence (only while it's actually waiting)
			if (cover.endTimer >= 0 && (cover.state == HoldCoverState.START || cover.state == HoldCoverState.HOLD))
			{
				cover.endTimer -= elapsed * 1000;
				if (cover.endTimer <= 0)
				{
					cover.endTimer = -1;
					// just before the end splash plays, drop the strum
					// from its frozen confirm frame back to the pressed state
					// (player side only, the opponent never does this)
					if (!strumLine.cpu && strum.getAnim() == "confirm") strum.playAnim("pressed");
					// the opponent never plays the end "splash" animation, the cover just disappears
					if (strumLine.cpu) cover.hide();
					else cover.playEnd();
				}
			}

			cover.syncToStrum();
		}
	}
}
