package ch.bbw.m450.tictactoe.environment;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;

import org.assertj.core.api.WithAssertions;
import org.junit.jupiter.api.Assumptions;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

/**
 * Environment checks: is a deployed environment configured like the environment matrix says
 * (docs/environments.md)? Only reads, changes nothing. Runs in its own Gradle task:
 * {@code TARGET_ENV=staging APP_URL=http://1.2.3.4 ./gradlew environmentTest}.
 */
@Tag("environment")
@Timeout(20) // an unreachable environment fails the test instead of hanging the build
class EnvironmentTest implements WithAssertions {

	private static final String ENVIRONMENT = System.getenv("TARGET_ENV");

	private static final String APP_URL = System.getenv("APP_URL");

	private static final HttpClient HTTP = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();

	private static HttpResponse<String> get(String path) throws IOException, InterruptedException {
		var request = HttpRequest.newBuilder(URI.create(APP_URL + path)).timeout(Duration.ofSeconds(10)).build();
		return HTTP.send(request, HttpResponse.BodyHandlers.ofString());
	}

	@Test
	@DisplayName("TZ-U01: Frontend verwendet die Web-Konsole und das Backend derselben Umgebung (nur relative Pfade)")
	void frontendUsesOwnBackend() throws Exception {
		var config = get("/config.js").body();

		assertThat(config).contains("terminalUrl: '/tty/'", "versionUrl: '/backend/version.txt'")
				.doesNotContain("http");
	}

	@Test
	@DisplayName("TZ-U02: staging zeigt den Hinweis STAGING")
	void stagingShowsHint() throws Exception {
		Assumptions.assumeTrue("staging".equals(ENVIRONMENT), "gilt nur fuer staging");

		assertThat(get("/config.js").body()).contains("environment: 'staging'");
	}

	@Test
	@DisplayName("TZ-U03: prod zeigt keinen Hinweis auf staging")
	void prodShowsNoHint() throws Exception {
		Assumptions.assumeTrue("prod".equals(ENVIRONMENT), "gilt nur fuer prod");

		assertThat(get("/config.js").body()).contains("environment: 'prod'").doesNotContain("staging");
	}

	@Test
	@DisplayName("TZ-U04: Port 22 (SSH) ist von aussen nicht erreichbar")
	void noSshFromOutside() {
		var host = URI.create(APP_URL).getHost();

		assertThatThrownBy(() -> connect(host, 22)).isInstanceOf(IOException.class);
	}

	// opens a connection and closes it again right away, fails after 3 seconds
	private static void connect(String host, int port) throws IOException {
		try (var socket = new Socket()) {
			socket.connect(new InetSocketAddress(host, port), 3000);
		}
	}

	@Test
	@DisplayName("TZ-U05: Keine internen Informationen (keine Server-Version in Header und Fehlerseite)")
	void noInternalInformation() throws Exception {
		var notFound = get("/gibt-es-nicht");

		assertThat(notFound.statusCode()).isEqualTo(404);
		assertThat(notFound.headers().firstValue("Server").orElse("")).doesNotContainPattern("[0-9]");
		assertThat(notFound.body()).doesNotContainPattern("nginx/[0-9]");
	}
}
