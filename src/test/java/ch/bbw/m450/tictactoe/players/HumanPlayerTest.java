package ch.bbw.m450.tictactoe.players;

import static ch.bbw.m450.tictactoe.Boards.emptyBoard;
import static ch.bbw.m450.tictactoe.Boards.toBoard;
import static ch.bbw.m450.tictactoe.Outputs.invalidInputMessages;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;

import org.assertj.core.api.WithAssertions;
import org.junit.jupiter.api.Test;
import org.junitpioneer.jupiter.StdIo;
import org.junitpioneer.jupiter.StdOut;

import ch.bbw.m450.tictactoe.TicTacToePlayer.Stone;

/**
 * StdIn/StdOut tests with Pioneer: {@code @StdIo} replaces the keyboard input and catches the
 * console output.
 */
class HumanPlayerTest implements WithAssertions {

	@Test
	@StdIo(" 4 ") // spaces around the number are ignored
	void readsTheNumberAndIgnoresSpaces(StdOut out) {
		var player = new HumanPlayer();

		var move = player.play(emptyBoard(), Stone.CROSS);

		assertThat(move).isEqualTo(4);
		assertThat(out.capturedString()).contains("where to put the next CROSS? (0-8): ");
	}

	@Test
	@StdIo({ "2", "7" })
	void readsOneLinePerMove() {
		var player = new HumanPlayer();
		var board = emptyBoard();

		var firstMove = player.play(board, Stone.CIRCLE);
		var secondMove = player.play(board, Stone.CIRCLE);

		assertThat(firstMove).isEqualTo(2);
		assertThat(secondMove).isEqualTo(7);
	}

	@Test
	@StdIo({ "abc", "", "9", "-1", "4" }) // no number, empty, outside the board, outside the board, valid
	void asksAgainUntilTheInputIsAFieldOnTheBoard(StdOut out) {
		var player = new HumanPlayer();

		assertThat(player.play(emptyBoard(), Stone.CROSS)).isEqualTo(4);
		assertThat(invalidInputMessages(out)).hasSize(4);
	}

	// regression test for the rejected release 1.4.0: the message named the fields 1-9 instead of 0-8
	@Test
	@StdIo({ "9", "4" })
	void invalidInputMessageNamesTheFieldsOnTheBoard(StdOut out) {
		new HumanPlayer().play(emptyBoard(), Stone.CROSS);

		assertThat(invalidInputMessages(out)).singleElement(as(STRING)).contains("(0-8)");
	}

	@Test
	@StdIo({ "a", "b", "c", "d", "e" })
	void givesUpAfterFiveInvalidInputs() {
		var player = new HumanPlayer();
		var board = emptyBoard();

		assertThatThrownBy(() -> player.play(board, Stone.CROSS))
				.isInstanceOf(IllegalStateException.class)
				.hasMessage("too many invalid inputs");
	}

	@Test
	@StdIo({ "abc" }) // after "abc" the input ends (like Ctrl+D)
	void stopsWhenTheInputEnds() {
		var player = new HumanPlayer();
		var board = emptyBoard();

		assertThatThrownBy(() -> player.play(board, Stone.CROSS))
				.isInstanceOf(IllegalStateException.class)
				.hasMessage("no more input");
	}

	@Test
	@StdIo({ "0", "1" })
	void asksAgainWhenTheFieldIsAlreadyTaken() {
		var player = new HumanPlayer();

		assertThat(player.play(toBoard("X.. ... ..."), Stone.CIRCLE)).isEqualTo(1);
	}

	// F-05: a line longer than 100 characters is cut, so it is simply an invalid input
	@Test
	@StdIo
	void tooLongLineIsAnInvalidInput(StdOut out) {
		System.setIn(new ByteArrayInputStream(("1".repeat(150) + "\n4\n").getBytes(StandardCharsets.UTF_8)));

		assertThat(new HumanPlayer().play(emptyBoard(), Stone.CROSS)).isEqualTo(4);
		assertThat(invalidInputMessages(out)).hasSize(1);
	}

	// exactly 100 characters are kept: 100 spaces and a "4" stay invalid, the "4" is cut off
	@Test
	@StdIo
	void keepsAtMostOneHundredCharacters(StdOut out) {
		System.setIn(new ByteArrayInputStream((" ".repeat(100) + "4\n5\n").getBytes(StandardCharsets.UTF_8)));

		assertThat(new HumanPlayer().play(emptyBoard(), Stone.CROSS)).isEqualTo(5);
		assertThat(invalidInputMessages(out)).hasSize(1);
	}

	@Test
	@StdIo
	void lastLineWithoutLineBreakCounts(StdOut out) {
		System.setIn(new ByteArrayInputStream("4".getBytes(StandardCharsets.UTF_8)));

		assertThat(new HumanPlayer().play(emptyBoard(), Stone.CROSS)).isEqualTo(4);
		assertThat(out.capturedString()).contains("where to put the next CROSS? (0-8): ");
	}

	@Test
	@StdIo
	void brokenInputIsReported(StdOut out) {
		System.setIn(new InputStream() {
			@Override
			public int read() throws IOException {
				throw new IOException("broken");
			}
		});
		var player = new HumanPlayer();
		var board = emptyBoard();

		assertThatThrownBy(() -> player.play(board, Stone.CROSS))
				.isInstanceOf(UncheckedIOException.class);
		assertThat(out.capturedString()).contains("where to put the next CROSS? (0-8): ");
	}
}
