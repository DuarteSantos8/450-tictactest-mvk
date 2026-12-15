package ch.bbw.m450.tictactoe;

import java.util.Arrays;
import java.util.List;

import org.junitpioneer.jupiter.StdOut;

/**
 * Test helper: the lines of the captured console output that report an invalid input.
 */
public final class Outputs {

	private Outputs() {
		// only static helper methods
	}

	public static List<String> invalidInputMessages(StdOut out) {
		return Arrays.stream(out.capturedLines()).filter(line -> line.startsWith("invalid input")).toList();
	}
}
