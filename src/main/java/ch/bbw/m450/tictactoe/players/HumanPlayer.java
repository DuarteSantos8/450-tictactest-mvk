package ch.bbw.m450.tictactoe.players;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.util.regex.Pattern;

import ch.bbw.m450.tictactoe.TicTacToeMain;
import ch.bbw.m450.tictactoe.TicTacToePlayer;

/**
 * Simple human-player taking input from stdin.
 */
public class HumanPlayer implements TicTacToePlayer {

	// at most this many inputs per move, if none is valid the player gives up (no endless loop with endless input)
	private static final int MAX_INPUTS = 5;

	// longer lines are cut: a valid input is one digit, and a huge line must not fill the memory (F-05)
	private static final int MAX_LINE_LENGTH = 100;

	// a valid input is exactly one digit 0-8
	private static final Pattern FIELD_NUMBER = Pattern.compile("[0-8]");

	// one shared reader: creating a new one per turn would drop input already buffered by the previous one
	private final BufferedReader in = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));

	@Override
	public int play(Stone[] board, Stone colorToPlay) {
		System.out.println(TicTacToeMain.toString(board) + "where to put the next " + colorToPlay + "? (0-8): ");
		for (var attempt = 1; attempt <= MAX_INPUTS; attempt++) {
			var input = readLine().trim();
			if (FIELD_NUMBER.matcher(input).matches() && board[Integer.parseInt(input)] == null) {
				return Integer.parseInt(input);
			}
			// the input is not printed again, so no strange characters end up in the terminal
			System.out.println("invalid input, please type the number of a free field (0-8) and press Enter: ");
		}
		throw new IllegalStateException("too many invalid inputs");
	}

	// reads one line but keeps at most MAX_LINE_LENGTH characters (the rest is read and dropped)
	private String readLine() {
		try {
			var c = in.read();
			if (c == -1) {
				throw new IllegalStateException("no more input");
			}
			var line = new StringBuilder();
			while (c != -1 && c != '\n') {
				if (line.length() < MAX_LINE_LENGTH) {
					line.append((char) c);
				}
				c = in.read();
			}
			return line.toString();
		} catch (IOException e) {
			throw new UncheckedIOException(e);
		}
	}
}
