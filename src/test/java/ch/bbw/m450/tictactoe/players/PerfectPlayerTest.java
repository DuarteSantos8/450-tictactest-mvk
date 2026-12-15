package ch.bbw.m450.tictactoe.players;

import static ch.bbw.m450.tictactoe.Boards.emptyBoard;
import static ch.bbw.m450.tictactoe.Boards.toBoard;

import org.assertj.core.api.WithAssertions;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.Timeout.ThreadMode;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junitpioneer.jupiter.StdIo;
import org.junitpioneer.jupiter.StdOut;

import ch.bbw.m450.tictactoe.TicTacToeMain;
import ch.bbw.m450.tictactoe.TicTacToePlayer.Stone;

/**
 * Single moves of the perfect player. Complete games are in {@code TicTacToeMainTest} and
 * {@link PerfectPlayerPropertiesTest}.
 */
class PerfectPlayerTest implements WithAssertions {

	private final PerfectPlayer perfectPlayer = new PerfectPlayer();

	// the first three: X has two in a line, O must block the third field.
	// the last two: O can win right now, winning is better than blocking X
	@ParameterizedTest(name = "\"{0}\" -> O plays {1}")
	@CsvSource({
			"XX. .O. ..., 2",
			"X.. .O. X.., 3",
			"..X .O. ..X, 5",
			"OO. XX. X.., 2",
			"X.. OO. XX., 5" })
	void blocksOrWins(String pattern, int expectedMove) {
		assertThat(perfectPlayer.play(toBoard(pattern), Stone.CIRCLE)).isEqualTo(expectedMove);
	}

	// O could also block X and win later, but a win right now is better than a win later
	@ParameterizedTest(name = "\"{0}\" -> O wins at once with {1}")
	@CsvSource({
			"XOX .O. X.., 7",
			"XO. XOX ..., 7",
			"XXO .O. .X., 6" })
	void winsAtOnceInsteadOfLater(String pattern, int expectedMove) {
		assertThat(perfectPlayer.play(toBoard(pattern), Stone.CIRCLE)).isEqualTo(expectedMove);
	}

	@Test
	void takesTheFirstFieldWhenAllMovesAreEquallyGood() {
		// on an empty board every move leads to a draw, so the first free field is chosen
		assertThat(perfectPlayer.play(emptyBoard(), Stone.CROSS)).isZero();
	}

	// performance test: the perfect player calculates all possible games (minimax), that must not
	// block the game. A complete game of two perfect players has to be finished within one second.
	@Test
	@StdIo
	@Timeout(value = 1, threadMode = ThreadMode.SEPARATE_THREAD)
	void twoPerfectPlayersFinishWithinOneSecond(StdOut out) {
		assertThat(TicTacToeMain.play(new PerfectPlayer(), new PerfectPlayer())).isNull();
		assertThat(out.capturedString()).endsWith("it's a draw!\n");
	}
}
