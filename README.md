# TicTacTest

TicTacToe-Spiel in Java, das im Modul 450 (Applikationen testen) mit Tests abgesichert wird.

**Im Browser spielen:** <http://34.202.46.230/> (prod, Vorabversion auf staging: <http://54.172.249.226/>. Läuft auf EC2 im AWS Learner Lab und ist nur erreichbar, solange eine Lab-Session läuft. Nachweis mit Screenshots und Workflow-Läufen in [docs/deployment.md](docs/deployment.md))

## Voraussetzungen

- Java 25 (am einfachsten über den DevContainer, siehe [docs/devcontainer.md](docs/devcontainer.md))
- Gradle muss nicht installiert sein, der `./gradlew`-Wrapper lädt die richtige Version.

## Wichtige Befehle

| Befehl | Was passiert |
|---|---|
| `./gradlew run` | Spiel starten (Mensch gegen GreedyPlayer) |
| `./gradlew test` | Unit-Tests ausführen + JaCoCo-Report |
| `./gradlew e2eTest` | End-to-End-Tests (ganzes Spiel über Tastatureingabe) |
| `./gradlew check` | Unit- und E2E-Tests + Coverage-Verification (min. 90 % Branch-Coverage) |
| `./gradlew pitest` | Mutation Testing mit PITest |

Reports liegen danach unter `build/reports/` (`tests/`, `jacoco/`, `pitest/`).

## Release herunterladen und spielen

Fertige Versionen gibt es unter [Releases](https://github.com/DuarteSantos8/450-tictactest-mvk/releases).
JAR herunterladen und mit Java 25 starten:

```bash
java -jar tictactest-<version>.jar
```

Selbst bauen: `./gradlew jar` → `build/libs/tictactest-<version>.jar`.

## Dokumentation

- [docs/TESTING.md](docs/TESTING.md) – Testkonzept
- [RELEASE.md](RELEASE.md) – Release-Prozess, [CHANGELOG.md](CHANGELOG.md) – Änderungen pro Version
- [docs/coverage-design.md](docs/coverage-design.md) – Coverage Time-Series auf GitHub Pages
- [docs/devcontainer.md](docs/devcontainer.md) – DevContainer und Image-Deployment
- [docs/webkonsole.md](docs/webkonsole.md) – Im Browser spielen (Web-Konsole ttyd + Frontend)
- [docs/iac.md](docs/iac.md) – Infrastruktur mit OpenTofu (EC2 im AWS Learner Lab)
- [docs/deployment.md](docs/deployment.md) – Deployment der Web-App auf EC2
