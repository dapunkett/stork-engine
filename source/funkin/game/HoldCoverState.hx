package funkin.game;

/**
 * The state a `NoteHoldCover` is in.
 */
enum abstract HoldCoverState(Int)
{
	/** Not showing anything. */
	var IDLE;
	/** Playing the `holdCoverStart` animation. */
	var START;
	/** Looping the `holdCover` animation. */
	var HOLD;
	/** Playing the `holdCoverEnd` animation. */
	var END;
}
