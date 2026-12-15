# Changelog

Alle wichtigen Änderungen an TicTacTest. Die Versionsnummern folgen `MAJOR.MINOR.PATCH`
(siehe [RELEASE.md](RELEASE.md)). Der neuste Release steht immer zuoberst.

## 1.7.1 - 2026-12-15

### Fixed
- `PerfectPlayer` gewinnt sofort, wenn er kann, statt erst ein paar Züge später (F-07). Im Spiel selbst spielt
  weiterhin der `GreedyPlayer`.

## 1.7.0 - 2026-12-15

### Added
- Frontend: Link zum Quellcode in der Fusszeile.

### Fixed
- Enthält den Hotfix 1.5.1 (sehr lange Eingabezeile, F-05).

## 1.6.0 - 2026-12-14

### Changed
- Frontend: Übersicht der Feldnummern grösser (nur Frontend).

## 1.5.1 - 2026-12-15

### Fixed
- Spiel: Eine sehr lange Eingabezeile brachte die Web-Konsole zum Absturz (`OutOfMemoryError`, F-05). Eingaben
  werden jetzt nach 100 Zeichen abgeschnitten. Hotfix ab 1.5.0, mit Regressionstest E2E-10.

## 1.5.0 - 2026-12-14

### Fixed
- Spiel: Meldung bei ungültiger Eingabe nennt wieder die Felder 0-8 (Fehler aus dem abgelehnten Release 1.4.0),
  mit Regressionstest.

### Changed
- Frontend: Anleitung erklärt, dass das Spiel bei ungültiger Eingabe nochmals fragt.

## 1.4.0 - 2026-12-14 (abgelehnt)

### Changed
- Spiel: Meldung bei ungültiger Eingabe sagt jetzt auch, dass man Enter drücken muss (nur Backend).

## 1.3.0 - 2026-12-14

### Added
- Zwei Umgebungen staging und prod (OpenTofu-Modul, GitHub Environments).
- Frontend: Hinweis auf die Umgebung (z.B. „STAGING“), kommt aus `config.js`, auf prod keiner.
- Promotion nach prod mit Gates und Freigabe, Smoke-Tests und Umgebungsprüfungen nach jedem Deployment,
  Hotfix-Weg (siehe `docs/deployment.md`).

## 1.2.3 - 2026-11-24

### Changed
- Spiel: Begrüssung erklärt die Feldnummern 0-8.
- Frontend: Versionsanzeige ist blau (Release, der Backend und Frontend ändert).

## 1.2.2 - 2026-11-24

### Changed
- Spiel: Begrüssung beim Start („Welcome to TicTacTest!…“) (Release, der nur das Backend ändert).

## 1.2.1 - 2026-11-24

### Changed
- Frontend: Rahmen um das Terminal ist jetzt blau (Release, der nur das Frontend ändert).

## 1.2.0 - 2026-11-24

### Added
- Automatisches Deployment nach jedem Release, nur für die Teile, die sich seit dem letzten Release geändert haben
  (Backend und/oder Frontend), plus Workflow `deploy` für eine bestimmte Version (siehe `docs/deployment.md`).

## 1.1.1 - 2026-11-24

### Changed
- Frontend: Titel ist jetzt blau (sichtbare Änderung für den zweiten Deploy von Hand, siehe `docs/deployment.md`).

## 1.1.0 - 2026-11-24

### Added
- TicTacTest im Browser spielen: statisches Frontend (`frontend/`), das die Web-Konsole (ttyd) einbettet
  und die Backend- und Frontend-Version anzeigt (siehe `docs/webkonsole.md`).
- Der Release enthält zusätzlich das Frontend als Archiv `tictactest-frontend-X.Y.Z.zip` (mit Prüfsumme).

## 1.0.3 - 2026-10-25

### Fixed
- Endet die Eingabe mitten im Spiel (z.B. Ctrl+D), bricht das Spiel mit der Meldung
  „game aborted: no more input“ ab statt mit einem Stacktrace.
- Nach 5 ungültigen Eingaben für den gleichen Zug bricht das Spiel ab („game aborted: too many
  invalid inputs“). Vorher lief es bei endloser falscher Eingabe für immer weiter.

## 1.0.2 - 2026-10-25

### Fixed
- Ungültige Eingaben (keine Zahl, leer, ausserhalb von 0–8 oder ein besetztes Feld) bringen das
  Spiel nicht mehr zum Absturz. Das Spiel meldet „invalid input“ und fragt nochmals.

## 1.0.1 - 2026-10-25

### Fixed
- Tippfehler in der Frage an den Spieler korrigiert: aus „where to to put the next …“
  wird „where to put the next …“.

## 1.0.0 - 2026-10-25

Erste veröffentlichte Version von TicTacTest.

### Added
- Spielbares TicTacToe in der Konsole: ein Mensch spielt gegen den Computer (`GreedyPlayer`).
- Neuer `PerfectPlayer`, der mit dem Minimax-Algorithmus perfekt spielt und nie verliert.
- Ausführbares JAR: das Spiel startet mit `java -jar tictactest-1.0.0.jar`.
- Automatisierte Tests mit JUnit und AssertJ, inkl. Parameterized Tests, StdIn/StdOut-Tests
  (Pioneer), Property-based Tests (jqwik) und Mutation Testing (PITest).
- Coverage-Messung mit JaCoCo: der Build schlägt fehl, wenn die Branch-Coverage unter 90 % fällt.
- CI-Pipeline mit GitHub Actions, Coverage-Verlauf auf GitHub Pages und Coverage-Gate für Pull Requests.
- DevContainer mit Java 25, damit alle in der gleichen Umgebung entwickeln.
- Release-Prozess: ein Git-Tag `vX.Y.Z` erstellt automatisch einen GitHub Release mit dem JAR.

### Changed
- `./gradlew run` leitet die Tastatureingabe an das Spiel weiter, so kann man auch über Gradle spielen.

### Fixed
- Der Mensch-Spieler hat Eingaben verloren, wenn mehrere Züge auf einmal eingegeben wurden
  (z.B. per Pipe). Jetzt wird für alle Züge derselbe Scanner verwendet.
- Leerzeichen vor oder nach der eingegebenen Zahl führen nicht mehr zu einem Fehler.
