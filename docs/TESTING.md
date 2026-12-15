# Testkonzept – TicTacTest (Modul 450)

**Projekt:** TicTacTest (TicTacToe-Spiel-Engine in Java)
**Dokument-Version:** 1.6
**Autor / Rolle:** Duarte Santos – Entwickler = Tester (bewertete Einzelarbeit),
Kontakt: duarte.lavouras@lernende.bbw.ch
**Auftraggeber / Projektleitung:** Dominik Berner (BBW, Modul 450)
**Repository:** `DuarteSantos8/450-tictactest-mvk`

Kapitel 1–10 beschreiben die Test-Suite (IST-Zustand), Abschnitt 6.1 und Kapitel 11–15 die Tests pro Umgebung,
die Quality Gates, Freigabe und Rollback. Umgebungen und Promotion-Ablauf stehen in
[environments.md](environments.md), die Pipeline in [deployment.md](deployment.md).

**Änderungshistorie**

| Version | Datum | Änderung |
|---|---|---|
| 0.8 | 25.10.2026 | E2E-Testfälle, gefundene Fehler F-01 bis F-05, offene Risiken |
| 0.9 | 02.12.2026 | Tests pro Umgebung (6.1), TZ-10 bis TZ-13, Quality Gates G1–G4, Fehlerklassifikation, Freigabe nach prod, Rollback, Kapazität (Auftrag 450-1) |
| 1.0 | 14.12.2026 | Umgebungsprüfungen TZ-U01–U05, Spalte *Umsetzung in der Pipeline* in G1–G4, Abnahmeprotokolle unter `docs/abnahme/` (Auftrag 324-3) |
| 1.1 | 15.12.2026 | Zahlen aus `./gradlew clean check pitest` nachgeführt, F-05 behoben (E2E-10), F-06 aus dem abgelehnten Release 1.4.0, Freigabe- und Rollback-Regeln an die Pipeline angepasst |
| 1.2 | 15.12.2026 | Abnahme-Testsuite, von aussen nicht prüfbare Anforderungen, Reflexion, TZ-U04 für alle Umgebungen (Auftrag 450-2) |
| 1.3 | 15.12.2026 | Testduplikate entfernt, Grenztest 100 Zeichen (Mutation Score 100 %) |
| 1.4 | 15.12.2026 | Gradle 9.9.4, JaCoCo 0.8.16, PITest 1.31.0 (neuste stabile Versionen), Zahlen erneut geprüft |
| 1.5 | 15.12.2026 | Widerspruch Java-Version (Corretto auf der Instanz) behoben, TZ-11 präzisiert, TZ-14 für Release und Freigabe, jedes Gate-Kriterium mit Testziel, Hinweis zu den älteren Abnahmeprotokollen korrigiert |
| 1.6 | 15.12.2026 | PerfectPlayer gewinnt sofort (TC-20, test-first), E2E-08 als Performance-Test zu den Unit-Tests, Abbruchbedingungen, Abnahme mit Playwright **und** von Hand, offene Risiken (Leerlauf-DoS, Java-Patch-Version), G4-Kriterium „G3 bestanden“ genauer beschrieben |

## 1. Einleitung

Getestet wird das ganze Spiel: die Spiel-Engine `TicTacToeMain` und alle Player.

- **`isWin(Stone[] board, Stone color)`** – Sieg-Erkennung: hat eine Farbe drei in einer
  Linie? Eine reine Funktion über ein beliebiges Brett und Herzstück der Test-Suite.
- **`play(TicTacToePlayer xPlayer, TicTacToePlayer oPlayer)`** – der Spielablauf: eine
  komplette Partie, Sieg, Unentschieden, ungültige Züge und die Vorbedingung, dass beide
  Spieler verschieden sein müssen.
- **`toString(...)`** und **`main(...)`** – Bildschirmausgabe und Programmstart.
- **`HumanPlayer`** (liest von der Tastatur), **`GreedyPlayer`** und der neue, perfekt
  spielende **`PerfectPlayer`** (Minimax-Algorithmus).

## 2. Testziele

Die Ziele sind nummeriert, damit die Testfälle (Abschnitt 7) darauf verweisen können.

- **TZ-01:** `isWin` erkennt alle acht möglichen Siegeslinien für die richtige Farbe.
- **TZ-02:** `isWin` meldet für Bretter ohne Linie (oder für die falsche Farbe) korrekt „kein Sieg".
- **TZ-03:** `play` spielt eine vollständige Partie zweier `GreedyPlayer`; der Startspieler X gewinnt.
- **TZ-04:** `play` weist zwei identische Spieler-Instanzen mit einer `IllegalArgumentException` ab.
- **TZ-05:** `play` erkennt ein Unentschieden und bricht bei ungültigen Zügen mit einer
  `IllegalStateException` ab.
- **TZ-06:** Ein-/Ausgabe funktioniert: `HumanPlayer` liest die Eingabe, `toString` und `main`
  geben das Brett richtig aus (StdIn/StdOut-Tests mit Pioneer).
- **TZ-07:** Der `PerfectPlayer` verliert nie (als X und als O), blockt, wenn der Gegner gewinnen
  könnte, gewinnt sofort, wenn er kann, und braucht für ein ganzes Spiel weniger als 1 s.
- **TZ-08:** Mindestens 90 % Branch-Coverage (wird im Build erzwungen).
- **TZ-09:** Ein ganzes Spiel über `main()` funktioniert von der ersten Eingabe bis zum Resultat;
  ungültige oder böswillige Eingaben bringen das Spiel nicht zum Absturz oder Hängen (E2E).
- **TZ-10:** Nach jedem Deployment ist die Umgebung erreichbar und liefert genau die deployte
  Version von Backend und Frontend aus (Smoke-Test).
- **TZ-11:** Die Umgebung erfüllt die Anforderungen aus der Umgebungsmatrix (Ports, Hinweis
  „STAGING“, Konfiguration, interne Informationen), siehe [environments.md](environments.md#2-umgebungsmatrix). Automatisch von aussen
  geprüft mit `./gradlew environmentTest` (`EnvironmentTest`, nach jedem Deployment in der Pipeline):
  - **TZ-U01:** Das Frontend verwendet Web-Konsole und Backend derselben Umgebung (`config.js` nur mit relativen Pfaden).
  - **TZ-U02:** Auf staging ist der Hinweis „STAGING“ eingeschaltet (nur staging).
  - **TZ-U03:** Auf prod gibt es keinen staging-Hinweis (nur prod).
  - **TZ-U04:** Port 22 (SSH) ist von aussen nicht erreichbar (staging und prod, Zugriff nur über SSM).
  - **TZ-U05:** Keine internen Informationen: keine Server-Version im Header und auf der Fehlerseite.

  **Nachweis, dass eine verletzte Anforderung erkannt wird:** Auf staging war Port 22 für alle offen. Nachdem TZ-U04
  auf alle Umgebungen erweitert war, wurde der [Lauf gegen staging](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49503963757)
  rot, genau mit TZ-U04 („5 tests completed, 1 failed“). Nach dem Schliessen von Port 22 (`ssh_cidrs = []`) war
  derselbe Lauf [grün](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49504687498).
- **TZ-12:** Neue Funktionen sind im Browser so bedienbar, wie sie gewünscht waren (Abnahme, Validierung).
- **TZ-13:** prod verträgt die geforderte Anzahl gleichzeitiger Partien (Kapitel 15).
- **TZ-14:** Nach prod kommt nur ein nachvollziehbarer Release (Tag = Version, Changelog, Commit auf main oder
  `hotfix/*`), der auf staging bestanden hat, nicht abgelehnt ist und von einer berechtigten Person freigegeben wurde.

## 3. Teststrategie und Teststufen

**Teststufen (Testpyramide):**

| Stufe | Was | Wo | Anzahl |
|---|---|---|---|
| Unit-Tests (Basis) | einzelne Methoden und Player, schnell | `./gradlew test` | 55 |
| Integration | `play(...)` mit echten Playern (ganze Spiele in `TicTacToeMainTest`, jqwik) | `./gradlew test` | in den 55 enthalten |
| Performance | zwei `PerfectPlayer` spielen ein ganzes Spiel in < 1 s (`PerfectPlayerTest`, `@Timeout`) | `./gradlew test` | in den 55 enthalten |
| End-to-End / System (Spitze) | ganzes Spiel über `main()` mit Tastatureingabe und Ausgabe. E2E-01–07 und E2E-09 in derselben JVM, E2E-10 als eigener Prozess mit `-Xmx32m` | `./gradlew e2eTest` | 9 |
| Release-Smoke-Test | das fertige JAR wird mit `java -jar` als eigener Prozess gestartet | `release.yml` | 1 |

Von Hand gespielt wird bei der Abnahme auf staging (Kapitel 13, Protokolle in `docs/abnahme/`). Dazu kommen:

- **StdIn/StdOut-Tests mit Pioneer:** `@StdIo` ersetzt die Tastatur-Eingabe und fängt die
  Konsolen-Ausgabe ab (`HumanPlayerTest`, `main` und `play` in `TicTacToeMainTest`).
- **Property-based Tests mit jqwik** (zusätzliches Testframework): jqwik erzeugt viele
  zufällige Eingaben und prüft, dass eine Regel immer stimmt (`PerfectPlayerPropertiesTest`).
- **Mutation Testing mit PITest:** PITest baut absichtlich Fehler in den Code ein (z.B. `<`
  statt `<=`) und schaut, ob ein Test rot wird. Wird kein Test rot, ist der Test zu schwach.
  Der Build schlägt fehl, wenn weniger als 90 % der Mutanten erkannt werden (`mutationThreshold`).
- **Coverage-Verification mit JaCoCo:** der Build schlägt fehl, wenn die Branch-Coverage
  unter 90 % fällt.

Angewendete Prinzipien:

- **Sprechende Testnamen in camelCase**, die das erwartete Verhalten beschreiben, z.B.
  `playRejectsTheSamePlayerTwice` (Java-Konvention, keine Sonar-Warnung wegen `_`). Wo es
  geht, sind Tests Einzeiler; sonst sind Vorbereitung, Aktion und Prüfung durch Leerzeilen getrennt.
- **AssertJ fluent-Assertions** statt roher `assertTrue(...)`: die Testklasse implementiert
  `WithAssertions`, damit `assertThat(...)` und `assertThatThrownBy(...)` direkt verfügbar sind.
- **Fixtures für Isolation:** benannte Board-Konstanten statt magischer Strings und vor jeder
  Testmethode frische Spieler-Instanzen (`@BeforeEach`).
- **Parameterized Test gegen Coderepetition:** gleiche Testlogik mit anderen Daten läuft immer
  über *eine* Methode: Siegeslinien (`@MethodSource`), ganze Spiele (`@MethodSource`), ungültige
  Züge und Muster (`@ValueSource`), `opponent()` und Spielzüge (`@CsvSource`) und der Test
  „volles Brett“ für alle Computer-Player (`@MethodSource`).

### Fixtures und Helper

**Board-Fixtures** – benannte Konstanten. Ein Brett wird als Muster geschrieben, `X` = Kreuz,
`O` = Kreis, `.` = leeres Feld; die Leerzeichen trennen nur die drei Zeilen:

```java
private static final String DIAGONAL_X_WINS = "XOO OX. XOX";
private static final String DRAW_BOARD = "XOX XXO OXO";
```

**Spieler-Fixture** – `@BeforeEach setUp()` legt in `TicTacToeMainTest` vor *jeder*
Testmethode einen frischen `GreedyPlayer` als X an, damit kein Test ein Objekt eines anderen Tests verwendet.

**Helper** – `Boards.toBoard(...)` übersetzt so ein Muster in das `Stone[]` mit neun Feldern,
das das Spiel erwartet, `Boards.emptyBoard()` liefert ein leeres Brett. Er liegt in einer eigenen Klasse, damit alle Testklassen ihn benutzen
können (keine Coderepetition). Bei falscher Länge oder unbekanntem Zeichen wirft er eine
`IllegalArgumentException`.

**Test-Player als Lambda** – `TicTacToePlayer` hat nur eine Methode, darum kann man einen
Test-Player einfach als Lambda schreiben, z.B. einen „schummelnden“ Player, der immer auf
Feld `-1` spielt. So braucht es kein Mocking-Framework.

### Parameterized Test

Die Sieg-Erkennung (TZ-01 / TZ-02) wird mit *einer* Methode über viele Konstellationen geprüft:

```java
@ParameterizedTest(name = "{1} on \"{0}\" -> {2}")
@MethodSource("boardConstellations")
void isWinDetectsALineOnlyForItsOwnColor(String pattern, Stone color, boolean expectedToWin) {
    assertThat(TicTacToeMain.isWin(toBoard(pattern), color)).isEqualTo(expectedToWin);
}
```

## 4. Testobjekte und Testabdeckung

| Testobjekt | Abgedeckt? | Testklasse | Bemerkung |
|---|---|---|---|
| `TicTacToeMain.isWin(...)` | ja | `TicTacToeMainTest` | alle acht Siegeslinien + Nicht-Sieg-Fälle |
| `TicTacToeMain.play(...)` | ja | `TicTacToeMainTest` | 4 ganze Spiele (Sieg X, Sieg O, Unentschieden), ungültige Züge, gleiche Spieler |
| `TicTacToeMain.toString(...)` | ja | `TicTacToeMainTest` | Ausgabe ohne Farbcodes verglichen |
| `TicTacToeMain.main(...)` | ja | `TicTacToeMainTest` | mit Pioneer: Eingabe `3, 4, 5` → Mensch gewinnt |
| `HumanPlayer` | ja | `HumanPlayerTest` | mit Pioneer: Eingabe lesen, ungültige Eingabe / besetztes Feld → nochmals fragen, zu lange Zeile, Eingabeende, kaputte Eingabe |
| ganzes Spiel über `main()` | ja | `GameEndToEndTest` | E2E: Sieg X, Sieg O, Unentschieden, ungültige/böswillige Eingaben, DoS, lange Zeile mit wenig Speicher (Abschnitt 7.1) |
| `GreedyPlayer` | ja | `ComputerPlayersTest` | nimmt das erste freie Feld; volles Brett → Exception |
| `PerfectPlayer` | ja | `PerfectPlayerTest`, `PerfectPlayerPropertiesTest`, `ComputerPlayersTest`, `TicTacToeMainTest` | blockt, gewinnt sofort wenn möglich, gewinnt gegen Greedy, verliert nie als X und als O (jqwik), volles Brett → Exception, ganzes Spiel < 1 s |
| `Stone.opponent()` | ja | `TicTacToeMainTest` | beide Farben |

**Gemessene Abdeckung (JaCoCo):**

| Metrik | Wert | Ziel |
|---|---|---|
| Branch-Coverage | **100 %** (108 von 108) | min. 90 % (im Build erzwungen) |
| Line-Coverage | **98.9 %** (88 von 89) | – |
| Mutation Score (PITest) | **100 %** (88 von 88 Mutanten gekillt) | min. 90 % (im Build erzwungen) |

Stand 15.12.2026, `./gradlew clean check pitest` auf `main`. Die eine nicht abgedeckte Zeile ist der unsichtbare
Standard-Konstruktor von `TicTacToeMain` (nur statische Methoden). Die Grenze `line.length() < MAX_LINE_LENGTH`
in `HumanPlayer.readLine()` prüft `keepsAtMostOneHundredCharacters` (100 Leerzeichen + „4“ bleibt ungültig).

## 5. Testrahmen und Erfolgskriterien

- **Wer testet:** der Entwickler selbst (Einzelarbeit).
- **Wann wird getestet:** lokal bei jeder Änderung und automatisch bei jedem Push und Pull-Request
  über GitHub Actions.
- **Pass-/Fail-Kriterien:** siehe Gate G1 in Kapitel 11 (alle Tests grün, Branch-Coverage und Mutation Score
  ≥ 90 %, sonst kein Merge auf `main`).
- **Abbruchbedingungen:** Ein Testlauf wird abgebrochen und gilt als nicht bestanden, wenn
  - der Build nicht kompiliert (dann laufen gar keine Tests),
  - ein Test länger als sein Timeout braucht (E2E 5 s bzw. 30 s, Performance 1 s, Umgebungsprüfung 20 s),
  - die Umgebung für Smoke-Test oder Umgebungsprüfung nicht erreichbar ist oder die AWS-Credentials abgelaufen sind
    (Lauf rot, nichts wird deployt),
  - bei der Abnahme ein Fehler der Klasse kritisch auftaucht (Kapitel 12): Die restlichen Fälle werden nicht mehr
    durchgeführt, der Release ist abgelehnt.

## 6. Testumgebung und Testinfrastruktur

- **Sprache / Runtime:** Java 25 (Azul Zulu, bereitgestellt über den DevContainer). Auf den Instanzen (staging, prod) läuft
  Amazon Corretto 25 (siehe [environments.md](environments.md#2-umgebungsmatrix)).
- **Build-Tool:** Gradle 9.9.4 (über den `./gradlew`-Wrapper, mit Prüfsumme der Distribution).
- **Testframeworks (neuste stabile Versionen, geprüft am 15.12.2026 auf Maven Central und gradle.org):** JUnit 6.1.3 (`junit-bom`), AssertJ 3.27.7,
  JUnit Pioneer 2.3.0, jqwik 1.10.2, JaCoCo 0.8.16, PITest 1.31.0. Vorabversionen (z.B. JUnit 6.2.0-M1, AssertJ 4.0.0-M1) bewusst nicht.
- **Lokale Ausführung:**
  - `./gradlew test` → Test-Report unter `build/reports/tests/test/index.html`,
    Coverage-Report unter `build/reports/jacoco/test/html/index.html`
  - `./gradlew e2eTest` → nur die E2E-Tests (`@Tag("e2e")`), Report unter `build/reports/tests/e2eTest/`
  - `./gradlew check` → Unit-Tests, E2E-Tests und Coverage-Verification (min. 90 % Branch)
  - `./gradlew pitest` → Mutation-Report unter `build/reports/pitest/index.html`
  - `TARGET_ENV=staging APP_URL=http://… ./gradlew environmentTest` → Umgebungsprüfungen gegen eine deployte Umgebung
- **CI:** `.github/workflows/build.yml` (Schritte `build` und `test`, im DevContainer-Image).
  Der Test-Job führt `./gradlew check pitest` aus (also auch die E2E-Tests) und speichert
  Test- (Unit + E2E), Coverage- und PITest-Report bei jedem Commit als Artifacts.
- **Release:** `.github/workflows/release.yml` läuft nur bei einem Tag `vX.Y.Z`. Er führt
  `./gradlew check` aus und startet danach das gebaute JAR als Smoke-Test (Eingabe `3, 4, 5`
  → X gewinnt). Schlägt etwas fehl, wird kein Release erstellt (siehe `RELEASE.md`).

### 6.1 Tests pro Umgebung

| | lokal / dev | CI | staging | prod |
|---|---|---|---|---|
| Teststufen | Unit, Integration, E2E, PIT, von Hand spielen | Unit, Integration, E2E, Coverage, PIT, Release-Smoke-Test (JAR) | Smoke-Test, Umgebungsprüfung, Abnahme im Browser, Lasttest (Kap. 15, nur geplant) | Smoke-Test und Umgebungsprüfung nach jedem Deployment/Rollback |
| bewusst nicht | Umgebungsprüfung (lokal gibt es kein nginx/EC2) | nichts gegen echte Umgebung (keine) | Unit-Tests (Artefakt ist schon getestet, wird nicht neu gebaut) | Abnahme, Lasttest, Ausprobieren: trifft echte Spielende |
| wer | Entwickler, manuell + automatisch | Pipeline, automatisch | Pipeline (Smoke, Umgebungsprüfung), Tester/PO manuell (Abnahme) | Pipeline, automatisch |
| Werkzeuge | Gradle, JUnit, Pioneer, jqwik, PIT | GitHub Actions, gleiche Werkzeuge | `scripts/smoke.sh` (curl), `./gradlew environmentTest` (JUnit), Browser, k6 | `scripts/smoke.sh`, `./gradlew environmentTest` |
| Testdaten (falls Rangliste) | beliebige Testdaten | nur erzeugte Testdaten, nach dem Lauf weg | nur Testdaten, **keine** echten Daten (Datenschutz) | **keine** Testdaten. Smoke-Test und Umgebungsprüfung lesen nur, spielen keine Partie |

**Von aussen nicht prüfbar:** Die Umgebungsprüfungen sehen nur, was über HTTP und offene Ports sichtbar ist.

| Anforderung | Warum nicht von aussen | Trotzdem abgesichert durch |
|---|---|---|
| das Spiel läuft als Benutzer `tictactest`, nicht als root | Prozess-Benutzer ist nicht sichtbar | `User=tictactest` in `setup.sh`, Review im PR. Bei Bedarf per SSM: `ps -o user= -C java` |
| `-Xmx64m` und höchstens 5 Partien (`-m 5`) | Speicherlimit ist nicht sichtbar | `setup.sh`, Review. E2E-10 prüft das Verhalten mit wenig Speicher |
| keine AWS-Keys auf der Instanz | Dateien auf der Instanz sind nicht sichtbar | `LabInstanceProfile` statt Keys, `setup.sh` enthält keine Secrets, Review |
| gleiche Java- und ttyd-Version auf staging und prod | nach aussen nicht sichtbar | dasselbe Modul, feste ttyd-Version mit Prüfsumme, festes AMI. Corretto 25 kommt aber ohne feste Patch-Version aus dem Paket-Repository (siehe Kapitel 10). Prüfen per SSM: `rpm -q java-25-amazon-corretto-headless` |
| Löschschutz auf prod | nur über die AWS-API sichtbar | `tofu plan` zeigt `disable_api_termination = true` |
| State und Secrets nicht im Repository | betrifft das Repo, nicht die Umgebung | `.gitignore` (`*.tfstate`, `*.tfvars`), Review vor jedem Commit |

**Fehler, die erst auf staging auffallen** (CI findet sie nicht, weil dort nur der Code getestet wird):
1. `config.js` fehlt oder ist falsch → das Terminal bleibt leer („config.js fehlt“).
2. nginx leitet den WebSocket `/tty/` nicht richtig weiter → die Seite lädt, aber man kann nicht spielen.
3. Ein Release hat ein Asset nicht (wie `1.0.3` ohne Frontend-Archiv) → gemischter Stand Backend/Frontend.
4. `-Xmx64m` ist zu klein für eine neue Version, die JVM startet auf der Instanz nicht (lokal hat man mehr Speicher).
5. Fehlende oder andere Java-Version auf der Instanz (z.B. Corretto 25 nicht installiert) oder fehlendes
   Ausführungsrecht für den Benutzer `tictactest`. Lokal und in der CI läuft Zulu, darum fällt das dort nicht auf.

## 7. Testfallbeschreibungen

| ID | Zielbezug | Voraussetzung | Schritt | Erwartetes Ergebnis |
|---|---|---|---|---|
| TC-01 | TZ-01 | Brett `XXX ... ...` | `isWin(board, CROSS)` | `true` (oberste Reihe) |
| TC-02 | TZ-01 | Brett `..O ..O ..O` | `isWin(board, CIRCLE)` | `true` (rechte Spalte) |
| TC-03 | TZ-01 | Brett `XOO OX. XOX` | `isWin(board, CROSS)` | `true` (Diagonale 0-4-8) |
| TC-04 | TZ-02 | leeres Brett `... ... ...` | `isWin(board, CROSS)` | `false` |
| TC-05 | TZ-02 | Brett `OOO XX. .X.` | `isWin(board, CROSS)` | `false` (Linie gehört O, nicht X) |
| TC-06 | TZ-03 | zwei `GreedyPlayer` | `play(greedy, greedy)` | Rückgabe `CROSS`, Ausgabe „...and the winner is: CROSS“ |
| TC-07 | TZ-04 | dieselbe Spieler-Instanz als X und O | `play(xPlayer, xPlayer)` | `IllegalArgumentException` |
| TC-08 | TZ-05 | zwei `PerfectPlayer` | `play(...)` | Rückgabe `null`, Ausgabe „it's a draw!“ |
| TC-09 | TZ-05 | O spielt auf `-1`, `9` oder das besetzte Feld `0` | `play(greedy, cheater)` | `IllegalStateException`, vorher wird das Brett ausgegeben |
| TC-10 | TZ-06 | Eingabe `" 4 "` | `HumanPlayer.play(...)` | Rückgabe `4`, Frage „where to put…“ wird ausgegeben |
| TC-11 | TZ-06 | Eingaben `abc`, leer, `9`, `-1`, dann `4` | `HumanPlayer.play(...)` | 4 × „invalid input“, dann Rückgabe `4` |
| TC-12 | TZ-06 | Brett `X.. .O. ...` | `toString(board)` | `X  1  2` / `3  O  5` / `6  7  8` |
| TC-13 | TZ-06 | Eingabe `3, 4, 5` | `main(...)` | Ausgabe „...and the winner is: CROSS“ |
| TC-14 | TZ-07 | `GreedyPlayer` gegen `PerfectPlayer` (beide Reihenfolgen) | `play(...)` | `PerfectPlayer` gewinnt |
| TC-15 | TZ-07 | Brett `XX. .O. ...`, O ist dran | `PerfectPlayer.play(...)` | `2` (blockt) |
| TC-16 | TZ-07 | Gegner spielt die Felder in zufälliger Reihenfolge, PerfectPlayer als X oder O (100 Spiele, jqwik) | `play(...)` | der Gegner gewinnt nie |
| TC-17 | TZ-07 | Brett `X.. OO. XX.`, O ist dran | `PerfectPlayer.play(...)` | `5` (gewinnt sofort statt nur zu blocken) |
| TC-18 | TZ-08 | – | `./gradlew check` | Build grün, Branch-Coverage ≥ 90 % |
| TC-19 | TZ-06 | Eingabe `9`, dann `4` | `HumanPlayer.play(...)` | Meldung nennt „(0-8)“ (Regressionstest F-06) |
| TC-20 | TZ-07 | Brett `XOX .O. X..`, O ist dran (O kann auf 7 sofort gewinnen, X droht auf 3) | `PerfectPlayer.play(...)` | `7` (sofort gewinnen statt zuerst blocken), Regressionstest F-07 |
| TC-21 | TZ-07 | zwei `PerfectPlayer` | `play(...)` mit `@Timeout(1 s)` | Unentschieden in weniger als 1 s (Performance, war E2E-08) |

TC-01 bis TC-05 sind Beispiele aus den 12 Konstellationen des Parameterized Tests
(`boardConstellations`); die vollständige Liste steht in `TicTacToeMainTest.java`.

### 7.1 End-to-End-Testfälle

Klasse `e2e/GameEndToEndTest` (Tag `e2e`, eigener Task `e2eTest`). Das Spiel wird über `main()`
gestartet (Mensch = X, GreedyPlayer = O), Pioneer `@StdIo` ersetzt Tastatur und Konsole. Jeder
Test hat ein Timeout in einem eigenen Thread (5 s, E2E-10 30 s), damit ein hängendes Spiel abgebrochen wird.

| ID | Zielbezug | Eingabe | Erwartetes Verhalten | Tatsächliches Verhalten |
|---|---|---|---|---|
| E2E-01 | TZ-09 | `3, 4, 5` | „...and the winner is: CROSS“ | wie erwartet |
| E2E-02 | TZ-09 | `8, 7, 3` | O füllt 0, 1, 2: „...and the winner is: CIRCLE“ | wie erwartet |
| E2E-03 | TZ-09 | `1, 3, 4, 6, 8` | Brett voll: „it's a draw!“ | wie erwartet |
| E2E-04 | TZ-09 | `abc`, `3`, leer, `4`, `-1`, `99999999999999999999`, `5` | 4 × „invalid input“, Spiel läuft weiter, X gewinnt | vor dem Fix: Absturz mit `NumberFormatException` (F-01); jetzt wie erwartet |
| E2E-05 | TZ-09 | `3`, `0` (von O besetzt), `3` (eigenes), `4`, `5` | 2 × „invalid input“, X gewinnt | vor dem Fix: Absturz mit `IllegalStateException` (F-02); jetzt wie erwartet |
| E2E-06 | TZ-09 | Steuerzeichen `ESC[2J`, `4; rm -rf /`, `%s%n`, dann `3, 4, 5` | abgelehnt und **nicht** wieder ausgegeben, X gewinnt | wie erwartet |
| E2E-07 | TZ-09 | `abc`, dann Ende der Eingabe (Ctrl+D) | Meldung „game aborted: no more input“, kein Stacktrace | vor dem Fix: Absturz mit `NoSuchElementException` (F-03); jetzt wie erwartet |
| E2E-08 | – | verschoben: ruft `play()` direkt auf und nicht `main()`, ist also kein E2E-Test. Jetzt TC-21 in `PerfectPlayerTest` | – | – |
| E2E-09 | TZ-09 | 7 ungültige Eingaben (wie endlose Eingabe `yes abc \| java -jar …`) | nach 5 × „invalid input“: „game aborted: too many invalid inputs“ | vor dem Fix: Endlosschleife (F-04); jetzt wie erwartet |
| E2E-10 | TZ-09 | eine Zeile mit 50 Mio. Zeichen ohne Umbruch, dann `3, 4, 5`. Spiel als eigener Prozess mit `-Xmx32m` (wie auf dem Server) | kein `OutOfMemoryError`, X gewinnt | vor dem Fix: `OutOfMemoryError` (F-05, [roter Lauf](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49414276560)); jetzt wie erwartet |

### 7.2 Gefundene Fehler

| ID | Fehler | Gefunden | Status |
|---|---|---|---|
| F-01 | Eingabe ohne Zahl (`abc`, leer, zu grosse Zahl) bringt das Spiel mit `NumberFormatException` zum Absturz | von Hand beim Planen der E2E-Fälle, abgesichert mit E2E-04 | **behoben test-first** (v1.0.2): zuerst `HumanPlayerTest.asksAgainUntilTheInputIsAFieldOnTheBoard` (rot), dann Fix im `HumanPlayer` (grün) |
| F-02 | Zahl ausserhalb 0–8 oder besetztes Feld beendet das Spiel mit `IllegalStateException` | wie F-01, abgesichert mit E2E-05 | **behoben** mit dem gleichen Fix (v1.0.2) |
| F-03 | Endet die Eingabe mitten im Spiel, stürzt das Programm mit Stacktrace ab | E2E-07 | **behoben test-first** (v1.0.3): `HumanPlayerTest.stopsWhenTheInputEnds` (rot), dann Fix |
| F-04 | Endlose ungültige Eingabe hält das Spiel für immer beschäftigt (DoS) | Review mit `yes abc \| java -jar …`, abgesichert mit E2E-09 | **behoben test-first** (v1.0.3): `HumanPlayerTest.givesUpAfterFiveInvalidInputs` (rot), dann max. 5 Eingaben pro Zug |
| F-05 | Eine extrem lange Zeile (z.B. 50 MB ohne Zeilenumbruch) führt zu `OutOfMemoryError`, die Web-Konsole stürzt ab | Review (Test mit 50-MB-Zeile) | **behoben test-first** (Hotfix v1.5.1): zuerst E2E-10 ([rot](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49414276560)), dann Fix `1c37f1d`: `HumanPlayer` liest die Zeile selbst und behält nur 100 Zeichen |
| F-06 | Meldung bei ungültiger Eingabe nennt die Felder „1-9“ statt „0-8“ | Abnahme 1.4.0 ([abgelehnt](abnahme/1.4.0.md)), die Tests prüften nur „invalid input“ | **behoben test-first** (v1.5.0): `HumanPlayerTest.invalidInputMessageNamesTheFieldsOnTheBoard` ([rot](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49406846018)), dann Fix |
| F-07 | `PerfectPlayer` lässt einen Sofortsieg aus und gewinnt erst später (jeder Sieg zählte 1, egal wann). Betroffen: 392 von 2358 Stellungen mit möglichem Sofortsieg | Review (alle Stellungen durchgerechnet) | **behoben test-first** (PR #56): zuerst `PerfectPlayerTest.winsAtOnceInsteadOfLater` ([rot](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49518630071)), dann Bewertung `10 - Tiefe` im Minimax |

## 8. Testplan und Zuständigkeiten

- **Zuständig:** Duarte Santos (Erstellung, Ausführung und Wartung der Tests).
- **Ausführung:** automatisiert bei jedem Push / Pull-Request über GitHub Actions; zusätzlich
  lokal vor jedem Commit.
- **Ergebnisdokumentation:** Test-Report und JaCoCo-Coverage werden in der CI als Artifact
  gespeichert; die Coverage-Entwicklung ist als Time-Series auf GitHub Pages sichtbar.

## 9. Testumfang

**Gesamt: 64 Tests** (55 Unit + 9 E2E), am 15.12.2026 lokal mit `./gradlew clean check pitest` ausgeführt: **0 Fehler**.
Dazu kommen 5 Umgebungsprüfungen (`environmentTest`), die nur gegen eine deployte Umgebung laufen.

| Testklasse | Anzahl | Inhalt |
|---|---|---|
| `TicTacToeMainTest` | 27 | 12 × `isWin`, 4 ganze Spiele, 3 × ungültiger Zug, 2 × falsches Muster, 2 × `opponent()`, 4 Einzeltests |
| `ComputerPlayersTest` | 5 | 2 × volles Brett (Greedy + Perfect), 3 × Zug des GreedyPlayer |
| `PerfectPlayerTest` | 10 | 3 × blocken und 2 × gewinnen (ein Parameterized Test), 3 × sofort gewinnen statt später, 1 × erstes von gleich guten Feldern, 1 × Performance (ganzes Spiel < 1 s) |
| `HumanPlayerTest` | 11 | StdIn/StdOut mit Pioneer, ungültige Eingabe, besetztes Feld, Eingabeende, zu viele Fehleingaben, Meldung „(0-8)“ (F-06), zu lange Zeile, Grenze genau 100 Zeichen, letzte Zeile ohne Umbruch, kaputte Eingabe |
| `PerfectPlayerPropertiesTest` | 2 | jqwik-Properties (100 bzw. 50 Durchläufe) |
| `GameEndToEndTest` | 9 | E2E-01 bis E2E-10 ohne E2E-08 (eigener Task `e2eTest`) |

Parameterized Tests zählen pro Datensatz als eigener Test.

## 10. Offene Risiken und nicht getestet

| Risiko / Lücke | Warum offen | Mögliches neues Requirement |
|---|---|---|
| Nur Linux (CI) und macOS (lokal) getestet, Windows-Terminal nicht | keine Windows-Umgebung | CI zusätzlich auf `windows-latest` |
| „Verliert nie“ prüft jqwik nur mit zufälligen Gegnern (100 Spiele), nicht alle möglichen Spiele | Stichprobe reicht als Beispiel für Property-based Testing | vollständige Suche über alle Spielverläufe |
| E2E-01–07 und E2E-09 laufen in derselben JVM wie die Tests (`main()` direkt aufgerufen) | einfacher und schnell; einen eigenen Prozess starten nur E2E-10 und der Release-Smoke-Test | E2E-Tests gegen das gebaute JAR |
| Leerlauf-DoS: Das Spiel wartet ohne Zeitlimit auf die nächste Eingabe, ttyd erlaubt 5 Partien (`-m 5`). Wer 5 Tabs öffnet und nichts tippt, sperrt das Spiel für alle | nicht getestet, nur im Review gefunden | Zeitlimit pro Zug oder Partie (z.B. ttyd-Option oder `timeout` im Dienst), Meldung „Server voll“ (Kapitel 15) |
| Java-Patch-Version: `setup.sh` installiert Corretto 25 ohne feste Version. Werden staging und prod zu verschiedenen Zeiten neu gebaut, können sie eine andere Patch-Version haben | im Lab nicht geprüft | Version in `setup.sh` fest eintragen (z.B. `java-25-amazon-corretto-headless-25.0.x`); ersetzt beim nächsten `tofu apply` beide Instanzen |
| `main()` fängt jede `IllegalStateException` ab, also auch einen Programmierfehler eines Computer-Players („cannot play to position 9“) | gewollt einfach: der Spieler sieht keinen Stacktrace | eigene Exception für „Eingabe zu Ende“ und nur diese abfangen |

## 11. Quality Gates

Die Gates G1–G4 sind die Entscheidungspunkte aus dem Promotion-Ablauf in
[environments.md](environments.md#promotion). **A** = automatisch, **M** = Mensch.
*Umsetzung in der Pipeline* (Auftrag 324-3): **technisch** = die Pipeline oder GitHub verhindert den nächsten Schritt,
**organisatorisch** = man muss sich daran halten, nichts erzwingt es.

### G1 – Commit → main (Pull Request)

| Kriterium | TZ | A/M | Wer prüft, wo dokumentiert | Umsetzung in der Pipeline |
|---|---|---|---|---|
| Build grün (`./gradlew assemble`) | alle | A | `build.yml`, Check `build` im PR | technisch: Branch Protection, Pflicht-Check `build` |
| alle Unit- und E2E-Tests grün (0 failures, 0 errors) | TZ-01–07, TZ-09 | A | `build.yml`, Check `test`, Test-Report als Artifact | technisch: Pflicht-Check `test` |
| Branch-Coverage ≥ 90 % | TZ-08 | A | Check `gate`, JaCoCo-Report | technisch: Pflicht-Check `gate` und `check` im Check `test` |
| Mutation Score ≥ 90 % | TZ-01–07 | A | `./gradlew pitest` im Check `test`, PIT-Report | technisch: `mutationThreshold = 90` im Check `test` |
| 1 Review mit „Approve“ von einer anderen Person | alle | M | Reviewer im PR. Mensch, weil Verständlichkeit und sinnvolle Tests kein Werkzeug beurteilen kann | organisatorisch: als Einzelperson 0 Reviews eingestellt (sonst könnte ich nie mergen) |

Nicht erfüllt: Branch Protection verhindert den Merge. Ausnahme: keine.

### G2 – main → Release (Tag)

| Kriterium | TZ | A/M | Wer prüft, wo dokumentiert | Umsetzung in der Pipeline |
|---|---|---|---|---|
| CI auf dem Tag-Commit grün (G1 erfüllt) | alle | A | `release.yml`, Lauf in Actions | technisch: `release.yml` führt `./gradlew check` aus |
| Tag-Commit liegt auf main (oder auf `hotfix/X.Y.Z`) | TZ-14 | A | `release.yml` | technisch: Schritt *Release-Bedingungen pruefen* |
| `version` in `build.gradle` = Tag, `CHANGELOG.md` hat Abschnitt `## X.Y.Z` | TZ-14 | A | `release.yml` | technisch: Schritt *Release-Bedingungen pruefen* |
| Release-Smoke-Test: JAR mit `java -jar`, Eingabe `3, 4, 5` → „winner is: CROSS“ | TZ-06, TZ-09 | A | `release.yml` | technisch: Schritt *JAR testen* |
| keine offenen Fehler der Klasse kritisch/hoch (Kap. 12) | alle | M | Entwickler vor dem Tag, GitHub Issues. Mensch, weil die Einstufung ein Urteil ist | organisatorisch |

Nicht erfüllt: kein GitHub-Release. Tag löschen, Fehler beheben, neu taggen ([RELEASE.md](../RELEASE.md)).

### G3 – Release → staging

| Kriterium | TZ | A/M | Wer prüft, wo dokumentiert | Umsetzung in der Pipeline |
|---|---|---|---|---|
| Release hat **alle** Assets (JAR, `.sha256`, Frontend-Archiv), geprüft **vor** dem Deployment | TZ-10 | A | Deploy-Job (Lehre aus dem Fehlerfall 1.0.3) | technisch: `deploy-env.yml`, Job `gate`, Schritt *Release vollstaendig?* |
| Prüfsumme der Assets stimmt | TZ-10 | A | `tictactest-deploy` auf der Instanz, SSM-Ausgabe | technisch: `sha256sum -c` auf der Instanz, `scripts/deploy.sh` scheitert sonst |
| Smoke-Test: JAR startet auf der Instanz („where to put“), Backend- und Frontend-Version wie erwartet innerhalb 60 s, Frontend, `config.js` und Web-Konsole erreichbar | TZ-10 | A | `scripts/deploy.sh`, `scripts/smoke.sh`, Log im Lauf | technisch: Schritt *Smoke-Tests* |
| Umgebungsprüfungen grün (TZ-U01–U05: eigene Web-Konsole, Hinweis „STAGING“, kein SSH, keine Server-Version) | TZ-11 | A | `./gradlew environmentTest`, Report als Artifact | technisch: Schritt *Umgebungspruefungen*, Artifact `environment-test-staging-X.Y.Z` |

Nicht erfüllt: Lauf rot, die Version bekommt im GitHub-Release **keinen** Vermerk „G3 bestanden“ und ist damit kein
Kandidat für prod. staging mit `deploy` zurück auf den letzten Kandidaten.

### G4 – staging → prod

| Kriterium | TZ | A/M | V/V | Wer prüft, wo dokumentiert | Umsetzung in der Pipeline |
|---|---|---|---|---|---|
| G3 war für genau diese Version grün (gleiche SHA-256) | TZ-10, 11 | A | Verifikation | Pipeline, Lauf von G3 | technisch: Job `gate` verlangt den Vermerk „G3 bestanden“ im Release-Text. Diesen schreibt nur der staging-Lauf, wer Schreibrechte hat, könnte ihn aber auch von Hand einfügen (in einem Team: Release-Text schützen). Gleiche Datei: technisch, prod lädt dasselbe Release-Asset und prüft dieselbe `.sha256` |
| Version ist nicht als „abgelehnt“ markiert und enthält alle Hotfixes, die schon auf prod liefen (`git merge-base --is-ancestor`) | TZ-14 | A | Verifikation | Pipeline | technisch: Job `gate` (Titel des Releases) und Schritt *Hotfixes enthalten bzw. Rollback erlaubt* (vor dem Deployment) |
| Abnahme-Testprotokoll: alle Abnahmefälle bestanden (mind. eine Partie mit Sieg, eine mit Unentschieden, ungültige Eingabe, beide Versionen sichtbar) | TZ-09, TZ-12 | M | Verifikation | Tester, Protokoll `docs/abnahme/X.Y.Z.md` | technisch: Job `gate` verlangt die Datei auf main mit `**Entscheid:** freigegeben` und verlinkt sie im Lauf. Den Inhalt prüft ein Mensch |
| neue Funktionen entsprechen dem Wunsch (Abnahme durch PO) | TZ-12 | M | Validierung | Product Owner, im Abnahmeprotokoll | organisatorisch |
| Rückmeldungen der Beta-Tester ausgewertet, kein ungelöster Punkt „unbrauchbar/verwirrend“ | TZ-12 | M | Validierung | PO, im Abnahmeprotokoll | organisatorisch |
| keine offenen Fehler kritisch/hoch | alle | M | Verifikation | Tester, GitHub Issues | organisatorisch |
| Freigabe in GitHub Environment `prod` durch Required Reviewer, **nicht** die Person, die den Release erstellt hat | TZ-14 | M | – | Release Manager, Freigabe im Workflow-Lauf | technisch: Environment `prod` mit Required Reviewer, nur von `main` und Tags `v*`. Vier-Augen nur organisatorisch (als Einzelperson ist *prevent self-review* aus) |

Die menschlichen Kriterien lassen sich nicht automatisieren: Ob eine Bedienung verständlich ist oder eine Funktion
das Gewünschte tut, ist eine Einschätzung und kein „richtig/falsch“. Nicht erfüllt: keine Promotion, der Release wird
als „abgelehnt“ markiert (Kap. 13). Ausnahme: nur der PO darf einen Release mit offenem Fehler der Klasse *mittel*
freigeben, schriftlich im Abnahmeprotokoll.

## 12. Fehlerklassifikation

| Klasse | Bedeutung | Beispiel TicTacTest | Freigabe nach prod |
|---|---|---|---|
| kritisch | Spiel unbenutzbar oder Sicherheitslücke | Terminal bleibt leer (`config.js` fehlt), Absturz bei Eingabe (F-01, F-05), Befehle einschleusbar | **blockiert** |
| hoch | wichtige Funktion falsch, kein Ausweg | Sieg wird nicht erkannt, `PerfectPlayer` verliert, falsche Anleitung in der Meldung (F-06) | **blockiert** |
| mittel | Fehler mit Ausweg oder seltenem Auslöser | falsche Version angezeigt | erlaubt mit Entscheid PO + Issue |
| gering | kosmetisch | Tippfehler, Farbe vom Rahmen | erlaubt |

## 13. Freigabe nach prod

**Rollen (gedachtes Team von 5–8 Personen):**

| Rolle | Aufgabe bei der Promotion |
|---|---|
| Entwickler/in | Fix und Release erstellen, G1/G2 grün halten |
| Tester/in | Abnahmetest auf staging, Testprotokoll, Fehler einstufen |
| Product Owner | Validierung: ist es das Gewünschte? Entscheidet bei Konflikten |
| Release Manager (z.B. Teamleitung) | erteilt die Freigabe in GitHub (Required Reviewer) |
| Betrieb | überwacht prod nach der Promotion, löst Rollback aus |
| Beta-Tester/innen | spielen auf staging, geben Rückmeldung |

**Validierung auf staging:**

| Validierung | Wer | Dauer | Rückmeldung |
|---|---|---|---|
| Abnahme neuer Funktionen | Product Owner | ca. 30 min | im Abnahmeprotokoll |
| Dogfooding: Team spielt selbst | ganzes Team | 1–2 Tage | Issues mit Label `staging` |
| Beta-Test: 3–5 Personen spielen die neue Version | Beta-Tester | 2–3 Tage | kurzes Formular, PO fasst im Abnahmeprotokoll zusammen |

**Freigabe:** nur der Release Manager. Wer den Release erstellt oder abgenommen hat, darf ihn **nicht** freigeben
(Vier-Augen-Prinzip). Die Freigabe stützt sich auf: G3-Lauf, Abnahme-Testprotokoll, Validierung im Abnahmeprotokoll.

**Konflikt** (Verifikation grün, Beta-Tester finden die Bedienung verwirrend): Der PO entscheidet. Verwirrend ist
kein Fehler im Sinn der Spezifikation, aber ein Validierungsproblem. Ist es eine neue Funktion, die man auch später
verbessern kann → freigeben und Issue. Behindert es das Spielen → nicht freigeben.

**Abgelehnter Release:** Er bekommt im Titel des GitHub-Release den Vermerk „abgelehnt“
(`gh release edit vX.Y.Z --title "TicTacTest vX.Y.Z (abgelehnt)"`), und das Abnahmeprotokoll hat
`**Entscheid:** abgelehnt`. Der Workflow `deploy` prüft beides für prod und bricht ab, auch bei einem manuellen Start. Der Tag bleibt, der Fix kommt mit einer
neuen Version (Szenario B in [environments.md](environments.md#b--abgelehnter-release)).

### Abnahme-Testsuite

Diese Fälle laufen bei **jeder** Abnahme auf staging, im Browser. Sie decken ab, was die automatischen Tests nicht
sehen: die Seite im Browser, das Spielen über den WebSocket und ob Texte verständlich sind.

Jede Abnahme hat **zwei Teile**:
- **Playwright** (Browser-Automatisierung) führt die Fälle mit klarem Soll aus und macht die Screenshots. Das ist
  Verifikation: schnell, jedes Mal gleich.
- **Duarte von Hand** spielt selbst im Browser und beurteilt, was kein Werkzeug beurteilen kann: Ist der Text
  verständlich? Ist die neue Funktion das, was gewünscht war? Sieht die Seite richtig aus? Das ist Validierung.

Im Protokoll steht pro Fall, wer ihn geprüft hat. Freigegeben wird erst, wenn beide Teile bestanden sind.

| ID | Testziel | Fall | Erwartet | Wer | Warum bei jeder Abnahme |
|---|---|---|---|---|---|
| A-01 | TZ-11, TZ-12 | Seite laden | Hinweis „STAGING“ sichtbar | Playwright | verhindert Verwechslung mit prod |
| A-02 | TZ-10 | Fusszeile lesen | Backend- und Frontend-Version wie erwartet | Playwright | `smoke.sh` prüft nur die Dateien, nicht die Anzeige im Browser (JavaScript) |
| A-03 | TZ-09, TZ-12 | `abc`, dann `9` eingeben | Meldung nennt „(0-8)“, ist verständlich, Spiel läuft weiter | Playwright (Meldung) + **von Hand** (verständlich?) | Verständlichkeit prüft nur ein Mensch (F-06 war für die Tests unsichtbar) |
| A-04 | TZ-09 | Partie `3, 4, 5` | „winner is: CROSS“ | Playwright | ganzes Spiel über nginx, ttyd und WebSocket |
| A-05 | TZ-09 | Partie `1, 3, 4, 6, 8` | „it's a draw!“ | Playwright | zweites Spielende, Brett voll |
| A-06 | TZ-12 | neue Funktion laut `CHANGELOG.md` | entspricht dem Wunsch | **von Hand** | Validierung, der einzige Fall, der pro Release anders ist |
| A-07 | TZ-12 | eine eigene Partie frei spielen, Seite anschauen | Darstellung ok, Bedienung ohne Anleitung klar | **von Hand** | was ein Mensch sieht, prüft kein Skript |

Nicht in der Suite: was CI und Pipeline schon automatisch prüfen (Spiel-Logik, Versionen per HTTP, Ports) und der
Lasttest (Kapitel 15). Die Protokolle 1.3.0–1.7.0 entstanden vor dieser Festlegung: Sie wurden nur mit Playwright
durchgeführt und nummerieren die Fälle noch anders (bei 1.5.1 fehlen A-01 und A-05, bei 1.7.0 A-01 und A-04).
Für 1.7.0 (läuft auf prod) ist der Teil von Hand nachgeholt ([Protokoll](abnahme/1.7.0.md)). Ab dem nächsten Release
gilt die Suite vollständig, mit beiden Teilen.

**Meine Realität als Einzelperson:** Ich bin alle Rollen. Umsetzbar: alle automatischen Kriterien, Testprotokoll,
Environment `prod` mit Freigabe-Knopf. Nicht umsetzbar: echte Vier-Augen-Freigabe, Beta-Test, unabhängige
Abnahme. Verloren geht der fremde Blick: Ich teste, was ich mir gedacht habe, nicht was andere tun. Umgang: Ich
halte mich trotzdem an das Testprotokoll und gebe erst frei, wenn die Abnahme auf staging bestanden und das Protokoll
auf main ist (das erzwingt der Job `gate`). Bei grösseren Änderungen lasse ich eine Kollegin oder einen Kollegen aus
der Klasse kurz auf staging spielen.

### Reflexion zur Abnahme

- **Dauer:** Playwright ca. 2 Minuten, der Teil von Hand ca. 10 Minuten (eigene Partie, Texte lesen, neue Funktion
  anschauen, Protokoll). Automatisiert sind A-01, A-02, A-04, A-05 und der feste Teil von A-03. Von Hand bleiben
  A-03 (verständlich?), A-06 und A-07: Ob ein Text verständlich ist oder eine Funktion dem Wunsch entspricht, ist ein
  Urteil. Die ersten Abnahmen (1.3.0–1.7.0) liefen nur mit Playwright, damit war genau diese Validierung nicht
  abgedeckt.
- **Wer nimmt ab?** Besser jemand anderes als die Person, die den Release gebaut hat. Wer den Code geschrieben hat,
  prüft, was er sich gedacht hat, und übersieht eigene Denkfehler (wie „1-9“ in F-06). Als Einzelperson fehlt dieser
  fremde Blick, dazu siehe oben.
- **Tests auf prod:** Smoke-Tests und Umgebungsprüfungen lesen nur (HTTP-GET, Verbindungsversuch auf Port 22). Sie
  öffnen keinen WebSocket, starten also keine Partie und belegen keinen der 5 Plätze. Das Risiko ist klein: kurze
  Timeouts, keine Last, keine Daten. Die Grenze: auf prod nichts schreiben, nicht spielen, keine Last (Lasttest nur
  auf staging), keine Fehler provozieren.

## 14. Rollback

- **Bedingungen:** Ein Rollback braucht **keine** neue Abnahme, weil Zeit wichtiger ist und die Zielversion schon
  einmal freigegeben war. Technisch geht er aber auch über das Environment `prod` und braucht darum einen Klick auf
  die Freigabe (GitHub kennt keine Ausnahme pro Lauf). Auslösen dürfen Betrieb und Release Manager (in meinem
  Projekt: ich). Dokumentiert wird er danach im Release.
- **Erlaubte Versionen:** nur Versionen, die schon auf prod liefen und freigegeben waren (technisch: Vermerk
  „auf prod deployt“ im Release, sonst bricht `deploy` ab, ein abgelehnter Release scheitert schon am Gate).
  Nie eine Version, der ein später ausgelieferter Hotfix fehlt, ausser der Hotfix verursacht den Fehler: Diese
  Regel gilt **nur organisatorisch**, die Pipeline prüft beim Rollback die Hotfixes nicht.
- **Prüfung danach:** automatisch die gleichen Smoke-Tests und Umgebungsprüfungen wie bei jedem Deployment, danach
  eine Partie im Browser von Hand.

## 15. Kapazität (theoretisch)

**Anforderung (TZ-13):** prod verträgt **5 gleichzeitige Partien**. Bei jeder davon erscheint die Frage „where to
put“ **innerhalb von 3 s** nach dem Laden der Seite. Begründung: Das ist heute die Grenze von ttyd (`-m 5`) auf einer
`t2.micro`. Für ein Schulprojekt mit wenigen Spielenden reicht das, 3 s fühlen sich noch nicht „kaputt“ an.

**Abschätzung:** `t2.micro` hat 1 GB. Betriebssystem, nginx, ttyd, SSM-Agent brauchen ca. 300 MB. Eine JVM mit
`-Xmx64m` braucht mit Metaspace, Threads usw. geschätzt ca. 100 MB. → (1000 − 300) / 100 ≈ **7 Partien**, mit
Reserve 5. Die genauen Werte bekommt man auf staging mit `free -m` und `ps -o rss -C java` bei offenen Partien.

**Lasttest:**

| | |
|---|---|
| Umgebung | staging, nie prod (würde echte Spielende stören und die Instanz zum Absturz bringen) |
| Werkzeug | **k6** (kann WebSockets, Skript in JavaScript); Alternative Artillery |
| Szenario | 1 → 5 Verbindungen auf `/tty/` in 2 min, jede schickt einen Zug, 5 min halten, danach auf 8 erhöhen |
| Messen | Zeit bis „where to put“, freier Speicher, abgelehnte Verbindungen, OOM-Meldungen im Journal |
| Bestanden | alle 5 Partien starten in ≤ 3 s, kein OOM-Kill, mind. 100 MB frei |
| Abbruch | weniger als 50 MB frei oder Instanz reagiert nicht mehr |

**Aussagekraft:** Bei uns sind staging und prod gleich gross, das Resultat gilt also für prod. Wäre staging kleiner,
zeigt der Test nur den Speicher pro Partie. Daraus kann man für prod hochrechnen, aber nicht genau messen.

**Überlast:** ttyd nimmt die 6. Verbindung nicht an, das Terminal bleibt leer, ohne Erklärung. Ohne `-m` würde der
Speicher volllaufen und der Kernel Prozesse beenden, auch laufende Partien. Wünschenswert: Meldung „Server voll,
bitte später nochmals versuchen“ im Frontend, laufende Partien bleiben unberührt.
