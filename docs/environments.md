# Umgebungskonzept – TicTacTest (Auftrag 324-1)

Heute gibt es nur eine Umgebung in AWS. Jeder Release geht direkt dorthin. Dieses Konzept legt fest, wie TicTacTest
künftig mit **dev**, **staging** und **prod** arbeitet. Gebaut wird es in Auftrag 324-2 (prod) und 324-3 (Pipeline).
Wann ein Release weiter darf und wer entscheidet, steht im Testkonzept: [TESTING.md, Kapitel 11–14](TESTING.md#11-quality-gates).

## 1. Wozu mehrere Umgebungen?

**Was gehört bei uns zur AWS-Umgebung?**

| Bestandteil | Bei TicTacTest |
|---|---|
| Infrastruktur | EC2-Instanz `t2.micro`, Elastic IP, Security Group, Key-Pair (`infra/`), darauf nginx, ttyd, Corretto 25 |
| Konfiguration | `config.js` (Pfade), systemd-Unit (`-m 5`, `-Xmx64m`), nginx-Konfiguration, GitHub Variables `INSTANCE_ID`, `APP_URL` |
| Artefakt | `tictactest-X.Y.Z.jar` und `tictactest-frontend-X.Y.Z.zip` aus dem GitHub-Release |
| Daten | heute keine (jede Partie ist ein eigener Prozess und weg, wenn er endet). Dazu kommt der OpenTofu-State. |
| Personen | ich (Entwickler, SSM, Lab-Credentials), die Pipeline (Secrets), alle Spielenden (nur Port 80) |

**Welche Probleme hätte eine zweite Umgebung verhindert?**
- Verhindert: Der Fehlerfall mit `1.0.3` ([deployment.md](deployment.md#nachweis-der-trennung-24112026)) hinterliess einen
  gemischten Stand (Backend 1.0.3, Frontend 1.1.0) direkt bei allen Spielenden. Auf staging hätte es niemand gemerkt.
- Verhindert: Jeder Release (z.B. der blaue Rahmen in 1.2.1) war sofort öffentlich, ohne dass jemand ihn im Browser
  angeschaut hat.
- Nicht verhindert: abgelaufene Lab-Credentials (betreffen beide Umgebungen gleich), die S3-Sperre vom Lab, Fehler im
  Code, die schon die CI findet.

**Warum genügt lokal/Devcontainer nicht?** Lokal fehlt alles rund um die App: nginx, ttyd als Dienst, Amazon Linux,
Security Group, `config.js` von der Infrastruktur, das Deployment-Skript. Genau dort lagen unsere Fehler.

**Warum nicht direkt auf prod testen?** Ein Fehler trifft sofort echte Spielende, laufende Partien brechen beim
Neustart ab, und Testdaten würden sich mit echten Daten mischen.

**Wer arbeitet wo?** dev: Entwickler. staging: Entwickler, Tester, Product Owner (Abnahme). prod: Spielende.
Einen Fehler auf staging merkt das Team (Smoke-Test, Abnahme), einen auf prod merken zuerst die Spielenden.

**Was wird komplizierter?**
1. Zwei Instanzen, zwei States, zwei Sätze GitHub Variables, die man verwechseln kann.
2. Es laufen verschiedene Versionen gleichzeitig. Die Änderungserkennung „gegen vorherigen Tag“ stimmt nicht mehr.
3. Hotfixes brauchen einen eigenen Weg, weil main schon weiter ist.
4. Doppelte Kosten im Lab-Budget und doppelte Pflege (Updates, Credentials).

**Genügt manchmal eine Umgebung?** Ja: bei einem Prototyp, einer Schulübung ohne echte Nutzende oder wenn ein Ausfall
niemandem schadet. Bisher war das bei TicTacTest so.

### Zusammenfassung

Die drei wichtigsten Gründe für mehrere Umgebungen:
1. **Fehler finden, bevor Spielende sie sehen:** Ein Release wird auf staging abgenommen, prod bleibt solange
   unverändert.
2. **Realistisch prüfen:** staging hat denselben Aufbau wie prod (Server, nginx, ttyd, Deployment). Fehler im
   Zusammenspiel fallen dort auf, lokal nicht.
3. **Sicher zurück:** Weil prod nur abgenommene Releases bekommt, gibt es immer eine bekannte gute Version für einen
   Rollback.

Was dadurch am meisten komplizierter wird: **verschiedene Versionen gleichzeitig.** Man muss jederzeit wissen,
welche Version wo läuft, und Hotfixes brauchen einen eigenen Weg (Szenario C).

## 2. Umgebungsmatrix

**U** = wird in diesem Projekt umgesetzt (324-2/324-3), **K** = gilt nur konzeptionell.

| Kriterium | dev | staging | prod |
|---|---|---|---|
| Zweck | entwickeln, ausprobieren | Release prüfen und abnehmen, bevor Spielende ihn sehen | Spielende spielen TicTacTest |
| Wer benutzt die Umgebung? | Entwickler | Entwickler, Tester, Product Owner, Beta-Tester | Spielerinnen und Spieler |
| Wo läuft sie? | Devcontainer, lokal | AWS (bestehende Instanz) | AWS (neu, eigene Instanz) **U** |
| Was wird deployt? | lokaler Build (`./gradlew`) oder ein Release-Asset | Release-Artefakt aus GitHub-Release | **dasselbe** Release-Artefakt wie auf staging **U** |
| Was löst ein Deployment aus? | Entwickler von Hand | ein Release (Tag `v*`), automatisch **U** | Workflow `deploy` (Umgebung prod) mit Gates und Freigabe **U** |
| Debug-Ausgaben, Log-Level | alles, Stacktraces sichtbar | wie prod, zusätzlich Logs per SSM lesbar | keine Stacktraces an Spielende, Logs nur über `journalctl` **K** |
| Daten (falls Rangliste) | Testdaten, dürfen verloren gehen | nur Testdaten, keine echten Daten, darf verloren gehen | echte Daten, tägliches Backup (EBS-Snapshot), Verlust nicht erlaubt **K** |
| Zugriff | Entwickler: alles | Team: App, Logs per SSM, kein SSH **U** (Port 22 zu) | Spielende: nur Port 80. SSM nur Pipeline/Betrieb, kein SSH **U** (Port 22 zu) |
| Grösse | Laptop | `t2.micro` | `t2.micro` **U** (im Lab gleich wie staging, konzeptionell grösser **K**) |
| Darf jederzeit abgebaut werden? | ja | ja, kann mit `tofu apply` + `deploy` neu aufgebaut werden | nein, nur geplant und angekündigt |
| Woran erkennt man die Umgebung? | `localhost`, Banner „DEV“ | Banner „STAGING“ im Frontend, eigener Name `tictactest-staging` in AWS **U** | kein Banner, Name `tictactest-prod` **U** |
| _eigene Zeile:_ Secrets / Variables | keine | GitHub Environment `staging` | GitHub Environment `prod` mit Required Reviewer **U** |
| _eigene Zeile:_ Wer merkt einen Ausfall? | Entwickler sofort | Smoke-Test nach Deployment, Team | Smoke-Test, Spielende; konzeptionell Monitoring/Alarm **K** |
| _eigene Zeile:_ Kosten / Laufzeit | keine | läuft nur während der Lab-Session nötig | soll immer laufen (im Lab nicht möglich, Session endet) **K** |

**Strittige Punkte und Entscheid:**
- _Gleiche Grösse für staging und prod?_ Für echte Produktionsnähe müsste staging gleich gross sein. Im Lab genügt
  `t2.micro` für beide, darum ist die Frage hier nur konzeptionell.
- _SSH auf staging?_ Nein (seit 15.12.2026). Zuerst war es erlaubt, um Fehler zu suchen, stand aber für alle IPs offen.
  Fehlersuche geht auf beiden Umgebungen über SSM und `journalctl`.
- _Darf staging jederzeit abgebaut werden?_ Ja, solange gerade keine Abnahme läuft. Ein Wiederaufbau dauert mit
  `tofu apply` und `deploy` wenige Minuten.

**Was muss auf staging und prod gleich sein?** Das Artefakt (gleiche SHA-256), Amazon Linux 2023, Corretto 25,
ttyd 1.7.7 mit Prüfsumme, nginx-Konfiguration, `setup.sh`, Ports und Security Group, Ablauf des Deployments.
Das ist weitgehend gesichert, weil beide aus **demselben** OpenTofu-Code entstehen. Ausnahme: Corretto und nginx
kommen ohne feste Patch-Version aus dem Paket-Repository. Werden die Instanzen zu verschiedenen Zeiten neu gebaut,
kann die Patch-Version abweichen (offenes Risiko, [TESTING.md, Kapitel 10](TESTING.md#10-offene-risiken-und-nicht-getestet)).

**Was darf sich unterscheiden?**

| Unterschied | kommt aus |
|---|---|
| IP/URL, Instanz-ID | Infrastruktur (`tofu output`) → GitHub Environment |
| Name in AWS (`tictactest-staging`/`-prod`), Löschschutz nur prod | Infrastruktur (Variable `environment`, eigener Ordner `infra/envs/…`) |
| Banner „STAGING“ | Konfiguration (`config.js` mit `environment: 'staging'`) |
| laufende Version | Deployment (zeitweise unterschiedlich, das ist gewollt) |

Aus dem **Artefakt** kommt nie ein Unterschied: Es wird nicht pro Umgebung gebaut.

**Damit niemand aus Versehen auf prod testet:** auffälliges Banner „STAGING“ auf staging, unterschiedliche Namen und
eigener Ordner und State pro Umgebung, prod-Deployment nur über `deploy` mit Gates und Freigabe, kein SSH.

## 3. Szenarien

### A – Normale Promotion

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.2.0 + 3 Commits | lokal | v1.2.0 | v1.2.0 |
| Release-PR, Tag `v1.3.0` auf main | v1.3.0 | lokal | v1.2.0 | v1.2.0 |
| `release.yml` → **G3** → Deployment staging | v1.3.0 | lokal | v1.3.0 | v1.2.0 |
| Abnahme ok → **G4** → `deploy 1.3.0 prod` | v1.3.0 | lokal | v1.3.0 | v1.3.0 |

- Befördert wird das **Release-Artefakt** (JAR + Frontend-Archiv) aus dem GitHub-Release. Für prod wird nicht neu
  gebaut, sonst wäre nicht sicher, dass prod genau das bekommt, was auf staging abgenommen wurde.
- Auslöser: Push → nur CI. Tag → Release + staging. prod → manueller Knopf mit Freigabe.
- Entscheidungspunkte: **G1** PR → main, **G2** main → Tag, **G3** Release → staging, **G4** staging → prod.

### B – Abgelehnter Release

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.2.0 | lokal | v1.2.0 | v1.2.0 |
| v1.3.0 (nur Backend) → staging | v1.3.0 | lokal | v1.3.0 | v1.2.0 |
| Abnahme fällt durch, v1.3.0 wird als abgelehnt markiert | v1.3.0 | lokal | v1.3.0 | v1.2.0 |
| Korrektur auf main, v1.4.0 (Frontend + Korrektur) → staging | v1.4.0 | lokal | v1.4.0 | v1.2.0 |
| Freigabe → `deploy 1.4.0 prod` | v1.4.0 | lokal | v1.4.0 | v1.4.0 |

- Nach prod müssen **beide** Teile: prod hat noch das Backend von 1.2.0, die Backend-Änderung aus 1.3.0 fehlt dort.
- Der Vergleich mit dem vorherigen Tag (`v1.3.0`) würde „nur Frontend“ melden. Das ist falsch. Man müsste mit der
  Version vergleichen, die **auf der Zielumgebung läuft** (`/backend/version.txt` und `/version.txt`). So ist es seit
  Auftrag 324-3 umgesetzt (`scripts/changes.sh`).

### C – Hotfix

Auf prod läuft v1.2.0, auf staging v1.3.0 (in Abnahme), main hat schon Commits für v1.4.0.

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | v1.3.0 + Commits (1.4) | lokal | v1.3.0 | v1.2.0 |
| Branch `hotfix/1.2.1` ab Tag `v1.2.0`, Fix per PR, Tag `v1.2.1` | v1.3.0 + … | Fix lokal | v1.3.0 | v1.2.0 |
| v1.2.1 kurz auf staging deployen, prüfen | v1.3.0 + … | lokal | **v1.2.1** | v1.2.0 |
| Freigabe → `deploy 1.2.1 prod` | v1.3.0 + … | lokal | v1.2.1 | **v1.2.1** |
| Fix per PR nach main; `hotfix/1.3.1` ab `v1.3.0` + Merge von `hotfix/1.2.1`, Tag `v1.3.1` → staging | + Fix | lokal | **v1.3.1** | v1.2.1 |

```mermaid
gitGraph
  commit id: "1.2.0" tag: "v1.2.0"
  branch hotfix/1.2.1
  checkout main
  commit id: "feat A"
  commit id: "1.3.0" tag: "v1.3.0"
  branch hotfix/1.3.1
  checkout main
  commit id: "feat B (1.4)"
  checkout hotfix/1.2.1
  commit id: "fix Absturz" tag: "v1.2.1"
  checkout main
  merge hotfix/1.2.1 id: "fix nach main"
  checkout hotfix/1.3.1
  merge hotfix/1.2.1 id: "1.3.1" tag: "v1.3.1"
```

- **Ausgangsstand:** der Tag, der auf prod läuft (`v1.2.0`). Ein Fix direkt auf main würde mit einem neuen Release
  auch die unfertigen 1.4-Commits und das nicht abgenommene 1.3.0 nach prod bringen.
- **Version:** PATCH erhöhen → `v1.2.1`. Der Tag liegt auf dem Branch `hotfix/1.2.1`, nicht auf main.
- **Wo testen?**

  | Möglichkeit | Vorteil | Nachteil |
  |---|---|---|
  | kurz auf staging (gewählt) | gleiche Umgebung wie prod, nichts Neues nötig | Abnahme von 1.3.0 wird unterbrochen |
  | eigene kurzlebige Umgebung (`tofu apply` mit `environment=hotfix`) | staging bleibt ungestört | dauert länger, kostet Budget |
  | nur CI, direkt nach prod | am schnellsten | nie in einer echten Umgebung geprüft |

  Danach kommt auf staging `v1.3.1` (1.3.0 + Fix), die Abnahme beginnt dort neu.
- **Zurück nach main:** PR `hotfix/1.2.1` → main (Merge). Vergisst man das, bringt die nächste Promotion (v1.4.0)
  den Fehler zurück nach prod (Regression).
- **v1.3.0 ohne Fix darf nicht nach prod.** Entweder `v1.3.1` (Merge des Hotfix-Branches, wie oben) oder warten auf v1.4.0.
  Prüfbar mit `git merge-base --is-ancestor v1.2.1 v1.3.0` (muss wahr sein, sonst fehlt der Fix).
- **Vermutungen zum heutigen Release-Prozess** (prüfen in 324-3):
  - `release.yml` bricht ab, weil er prüft, dass der Tag-Commit auf main liegt.
  - Der Abschnitt `## 1.2.1` steht nur im `CHANGELOG.md` vom Hotfix-Branch, auf main fehlt er bis zum Merge.
  - `changes.sh` nimmt mit `git describe` den nächsten Tag in der Vorgeschichte. Nach dem Merge ist das für v1.4.0
    eventuell `v1.2.1` statt `v1.3.0`.
  - GitHub markiert `v1.2.1` als „Latest release“, obwohl v1.3.0 neuer ist (`gh release create --latest=false`).

**Vergleich der Vorgehen:** _GitFlow_ (Hotfix-Branch ab Produktions-Tag, Merge zurück) passt, weil prod und main
auseinanderlaufen. _Trunk-based mit Fix forward_ (Fix auf main, sofort neuer Release) ist einfacher, geht aber nur,
wenn main immer releasebereit ist. Das ist bei uns nicht so (1.3.0 in Abnahme, 1.4 unfertig). **Gewählt:**
Hotfix-Branch ab dem prod-Tag, Merge zurück nach main, bei Bedarf Merge in einen offenen Release. Kein
Cherry-Pick: Er erzeugt einen neuen Commit, dann kann die Pipeline mit `git merge-base --is-ancestor` nicht mehr
prüfen, ob der Fix enthalten ist (Auftrag 324-3).

### D – Rollback oder Hotfix?

| | Rollback auf v1.3.x | Hotfix v1.4.1 |
|---|---|---|
| Wann | v1.3.x war ok, der Fehler kam neu mit v1.4.0, die alte Funktion reicht vorerst | die alte Version hat den Fehler auch, oder sie geht nicht mehr (z.B. Datenformat) |
| Schneller | ja, ca. 1 Minute (`deploy`) | nein, Fix + Release + staging |
| Riskanter | wenig: die Version lief schon auf prod | mehr: neuer Code unter Zeitdruck |

- **Technisch:** Workflow `deploy` mit der alten Version und Umgebung prod. Die Änderungserkennung vergleicht mit
  der Version auf prod und deployt nur die Teile, die sich zwischen den beiden Versionen unterscheiden.
- **Mit gespeicherten Spielständen:** Hätte v1.4.0 das Datenformat geändert, könnte v1.3.x die neuen Daten nicht
  lesen. Dann geht ein Rollback nur mit Backup vom Stand vor dem Update (Daten seither verloren) oder wenn
  v1.4.0 das alte Format weiter lesen und schreiben kann. Meist bleibt dann nur ein Hotfix.

## 4. Unser Ablauf (verbindlich)

### Promotion

```mermaid
flowchart LR
  PR[Feature-Branch + PR] -->|G1| M[main]
  M -->|G2: Release-PR + Tag vX.Y.Z| R[release.yml: Test, Build, GitHub-Release]
  R -->|G3: automatisch| S[staging]
  S -->|G4: Workflow deploy + Freigabe| P[prod]
  R -. "Artefakt: JAR + Frontend-Archiv (gleiche SHA-256)" .-> P
```

- Gebaut wird **einmal** im `release.yml`. staging und prod laden dasselbe Asset vom GitHub-Release.
- Was an G1–G4 geprüft wird und wer entscheidet: [TESTING.md, Kapitel 11](TESTING.md#11-quality-gates).

### Branching und Tagging

| Regel | |
|---|---|
| Normale Releases | Tag `vX.Y.Z` auf main (wie bisher, [RELEASE.md](../RELEASE.md)) |
| Hotfix-Branch | `hotfix/X.Y.Z` ab dem Tag, der auf prod läuft. Tag `vX.Y.Z` auf diesem Branch. |
| Rückführung | Hotfix-Branch per PR nach main mergen, bevor der nächste Release nach prod geht |
| Offener Release ohne Fix | darf nicht nach prod (die Pipeline prüft das): Hotfix-Branch in neuen PATCH-Release mergen oder nächsten Release abwarten |
| Abgelehnter Release | bekommt den Vermerk „abgelehnt“ ([TESTING.md, Kap. 13](TESTING.md#13-freigabe-nach-prod)), Tag bleibt (nie überschreiben) |

### Hotfix-Weg

```mermaid
flowchart TD
  F[Fehlerbericht von prod] --> K{Rollback auf letzte gute Version genügt?}
  K -->|ja| RB[deploy alte Version nach prod] --> H
  K -->|nein| B[hotfix/X.Y.Z ab prod-Tag]
  B --> T[Fix + Test, PR auf Hotfix-Branch, CI grün]
  T --> TAG[Tag vX.Y.Z → GitHub-Release]
  TAG --> S[kurz auf staging prüfen]
  S --> P[deploy nach prod mit Freigabe]
  P --> H[PR Hotfix → main, nächster Release enthält den Fix]
  H --> ST[staging wieder mit aktuellem Release-Kandidaten]
```

### Rollback

- Zurück auf die **letzte Version, die vorher auf prod lief und freigegeben war**. Nie auf einen abgelehnten Release.
- Mittel: Workflow `deploy` mit der alten Version und Umgebung prod.
- Danach Smoke-Test auf prod. Bedingungen und Rechte: [TESTING.md, Kapitel 14](TESTING.md#14-rollback).

## 5. Umsetzung staging und prod (Auftrag 324-2)

### Ansatz

| | Modul + Ordner pro Umgebung | `.tfvars` pro Umgebung | Workspaces |
|---|---|---|---|
| Aufbau | `infra/modules/tictactest` + `infra/envs/staging`, `infra/envs/prod` | ein Root-Modul, `tofu apply -var-file=prod.tfvars` | ein Root-Modul, `tofu workspace select prod` |
| State | eine Datei pro Ordner | nur getrennt, wenn man **zusätzlich** `-state=…` bzw. ein Backend pro Umgebung angibt. Sonst überschreibt prod den State von staging | automatisch pro Workspace |
| `tofu destroy` in der falschen Umgebung | man muss im falschen **Ordner** stehen, der Ordnername steht im Prompt und im Befehl | falsches `-var-file` → zerstört die falsche Umgebung, oder schlimmer: der State passt nicht zu den Variablen | der aktive Workspace ist unsichtbar, man vergisst leicht `workspace select` |
| Übernahme staging | State-Datei in den Ordner kopieren + `moved`-Blöcke | nichts verschieben, nur Namen | State in den neuen Workspace schieben (`tofu state push`) |
| Unterschiede (z.B. Löschschutz nur prod) | Variable im Modul-Aufruf der Umgebung | Variable in der `.tfvars` | Bedingung auf `terraform.workspace` |

**Entscheid: Modul + Ordner pro Umgebung.** Die Ressourcen sind nur einmal im Modul beschrieben, jede Umgebung hat
ihren eigenen State in ihrem eigenen Ordner. Man sieht immer, wo man ist (`infra/envs/prod`), und ein Fehler mit
einer vergessenen Option ist nicht möglich. Der Aufwand für die Übernahme ist klein (eine Datei kopieren, vier
`moved`-Blöcke).

```
infra/
├── modules/tictactest/   main.tf, variables.tf, outputs.tf, setup.sh  (alle Ressourcen, nur einmal)
└── envs/
    ├── staging/          main.tf (Provider, Modul-Aufruf, moved), outputs.tf, terraform.tfstate (lokal)
    └── prod/             main.tf (Provider, Modul-Aufruf), outputs.tf, terraform.tfstate (lokal)
```

| Was | Wie |
|---|---|
| getrennter State | eigener Ordner = eigene `terraform.tfstate`. State-Dateien sind in `.gitignore`. |
| eindeutige Namen | `tictactest-staging` / `tictactest-prod` für Key-Pair, Security Group, Instanz, Elastic IP |
| Tags | `default_tags` im Provider: `Project = tictactest`, `Environment = staging/prod` an jeder Ressource |
| gleiches Betriebssystem | AMI fest als Variable (`ami_id`), vorher wurde immer das neuste Image gesucht. Sonst bekäme prod ein anderes Image als staging, und staging würde bei jedem neuen Image ersetzt. |
| eigener SSH-Schlüssel | staging `~/.ssh/tictactest`, prod `~/.ssh/tictactest-prod` |
| Deployment erstellt nichts | unverändert: Pipeline und `deploy.yml` kennen nur `aws ssm send-command`, `tofu apply` läuft nur lokal |

### Bestehende Umgebung wird staging (07.12.2026)

1. State gesichert (Kopie ausserhalb vom Repository), dann `infra/terraform.tfstate` nach `infra/envs/staging/`
   verschoben.
2. Ressourcen ins Modul verschoben. Ohne `moved`-Blöcke hätte `tofu plan` alles unter der alten Adresse gelöscht und
   unter `module.tictactest.…` neu erstellt (neue Instanz, neue IP). Mit `moved` erkennt OpenTofu dieselben Ressourcen.
   `tofu state mv` wäre auch gegangen, `moved` steht aber im Code und ist im PR nachvollziehbar.
3. `tofu plan` → `Plan: 2 to add, 2 to change, 2 to destroy`:

| Ressource | Was passiert | Warum / Entscheid |
|---|---|---|
| Instanz `i-0d082e4bdbf45932d` | **in-place**: Tag `Name` → `tictactest-staging`, Tags `Environment`, `Project`, neue Security Group | Tags und Security Group lassen sich ohne Neustart ändern |
| Elastic IP `34.199.145.79` | **in-place**: Tags | IP bleibt, URL bleibt gleich |
| Security Group | **neu** `tictactest-staging`, alte `tictactest` gelöscht | AWS kann Namen nicht ändern. In Kauf genommen: mit `create_before_destroy` wird zuerst die neue zugewiesen, die Instanz merkt nichts. |
| Key-Pair | **neu** `tictactest-staging`, altes `tictactest` gelöscht | in Kauf genommen: gleicher Schlüssel, nur neuer Name. `ignore_changes = [key_name]` an der Instanz, sonst würde sie ersetzt (der Schlüssel wird nur beim ersten Start eingetragen). |

4. `tofu apply` → `2 added, 2 changed, 2 destroyed`. Danach gleiche Instanz-ID, gleiche IP, Backend und Frontend
   weiter `1.2.3`, `tofu plan` → `No changes`.

### prod aufbauen und Isolation (07.12.2026)

```bash
ssh-keygen -t ed25519 -f ~/.ssh/tictactest-prod   # eigener Schlüssel für prod
cd infra/envs/prod
tofu init && tofu apply                           # Plan: 4 to add
# Release 1.2.3 von Hand deployen (wie Web-App-Auftrag 2, Befehle in deployment.md mit I=$(tofu output -raw instance_id))
```

| | staging | prod |
|---|---|---|
| Ordner / State | `infra/envs/staging` | `infra/envs/prod` |
| Name (Instanz, SG, Key-Pair, EIP) | `tictactest-staging` | `tictactest-prod` |
| Tag `Environment` | `staging` | `prod` |
| URL | <http://54.172.249.226/> (nach dem Isolationstest neu) | <http://34.202.46.230/> |
| Version | 1.2.3 | 1.2.3 |

**Isolation:** Während `tofu destroy` und `tofu apply` in `infra/envs/staging` (11:35–11:40) wurde prod alle 5 Sekunden
abgefragt: **59 von 59 Abfragen `200` mit Version `1.2.3`.** Nach dem Destroy lief in AWS nur noch `tictactest-prod`.
Der State von prod wurde nie gelesen, weil er in einem anderen Ordner liegt.

Nach dem Wiederaufbau hat staging eine neue Instanz-ID und eine neue IP (die Elastic IP wurde mitgelöscht). Darum:
Release 1.2.3 neu deployt und die GitHub Variables `INSTANCE_ID` und `APP_URL` mit `tofu output` aktualisiert. Das
Release-Deployment geht damit weiterhin auf staging.

### GitHub Environments (Teil 4)

In GitHub gibt es die Environments `staging` und `prod`. Beide haben **dieselben Namen** für die Variablen, nur die
Werte unterscheiden sich. Darum ist der Deploy-Code für beide Umgebungen gleich, nur `environment:` ändert sich.

| Wert | Wo | Warum |
|---|---|---|
| `INSTANCE_ID`, `APP_URL` | **Environment Variable** in `staging` und `prod` | pro Umgebung verschieden, nicht geheim |
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | **Repository Secret** | im Lab liegen beide Umgebungen im selben Konto, also gleiche Credentials |
| SSH-Schlüssel | **nicht in GitHub** | die Pipeline deployt über SSM, SSH braucht nur der Mensch zur Fehlersuche |
| OpenTofu-State | **nicht in GitHub** | enthält alle Details der Infrastruktur, bleibt lokal (`.gitignore`) |

Die alten Repository-Variablen `INSTANCE_ID` und `APP_URL` sind gelöscht. Sonst würde ein Job ohne `environment:`
still die alten Werte bekommen, statt zu scheitern.

```bash
infra/update-github-env.sh staging   # legt das Environment an und setzt INSTANCE_ID + APP_URL aus "tofu output"
infra/update-github-env.sh prod
```

- Der Job `staging` in `release.yml` ruft `deploy-env.yml` mit `environment: staging` auf. Ein Release landet wie
  bisher automatisch auf staging, jetzt mit den Werten von staging. `deploy.yml` (von Hand) lässt die Umgebung
  wählen, für prod mit Gates und Freigabe (Auftrag 324-3). GitHub zeigt unter *Deployments*, welche Version wann
  nach staging ging, mit Link auf `APP_URL`.
- Der Workflow `environments` (*Run workflow*, Umgebung wählen) gibt `APP_URL` und `INSTANCE_ID` der gewählten
  Umgebung aus. Er gibt nur Variablen aus, keine Secrets.
- **Bekannte Grenzen:** Im Environment `prod` ist *Allow administrators to bypass* eingeschaltet (Standard von
  GitHub), ich als Admin könnte die Freigabe also umgehen. Und Tags `v*` sind nicht geschützt: Wer Schreibrechte hat,
  kann einen Tag setzen, der dann nach prod deployt werden darf. Die Gates (G3-Vermerk, Abnahmeprotokoll) gelten
  trotzdem. In einem Team würde man beides schliessen (Bypass aus, Tag-Ruleset für `v*`).
- **Nach `tofu destroy` + `tofu apply`** ändern sich `INSTANCE_ID` und `APP_URL` (neue Elastic IP). Bei einem
  `apply`, das nur die Instanz ersetzt, ändert sich `INSTANCE_ID`. Damit man keinen Wert vergisst und nichts ins
  falsche Environment schreibt, setzt man sie nie von Hand, sondern immer mit `infra/update-github-env.sh <umgebung>`.
  Das Skript liest die Werte aus dem State der richtigen Umgebung.

### Unterschiede zwischen staging und prod (Teil 5)

| Anforderung aus der Matrix | Umsetzung | kommt aus |
|---|---|---|
| Hinweis „STAGING“ im Frontend, auf prod keiner | `setup.sh` schreibt `environment: 'staging'` bzw. `'prod'` in `config.js`. `app.js` zeigt den Namen gross an, ausser auf prod. Lokal steht `'dev'`. | Konfiguration (`config.js`), nicht das Artefakt |
| kein SSH von aussen (zuerst nur prod, seit 15.12.2026 auch staging) | Modul-Variable `ssh_cidrs`, Default `[]`. Dann gibt es die Regel für Port 22 gar nicht. | Infrastruktur |
| prod kann nicht versehentlich gelöscht werden | Modul-Variable `termination_protection = true` auf prod → `disable_api_termination`. Ein `tofu destroy` auf prod scheitert, bis man sie bewusst auf `false` setzt. | Infrastruktur |
| keine internen Informationen nach aussen | nginx mit `server_tokens off` (keine Version im Header und auf Fehlerseiten). Gleich auf beiden Umgebungen, damit staging prod gleicht. | Infrastruktur |
| Instanzgrösse pro Umgebung | Variable `instance_type` im Modul (beide `t2.micro`) | Infrastruktur |

**`prevent_destroy` nur für prod?** Geht mit unserem Ansatz nicht: `lifecycle` akzeptiert keine Variablen, und die
Ressource ist nur einmal im Modul beschrieben. Man müsste das Modul kopieren, das widerspricht „keine
Copy-Paste-Infrastruktur“. Darum der Löschschutz von AWS über eine normale Variable.

Nicht umgesetzt: Wiederherstellen von Frontend-Dateien auf prod (das Frontend liegt auf der Instanz, nicht in S3 mit
Versionierung). Ein kaputtes Frontend stellt man mit dem Deployment des alten Release wieder her.

`config.js` und nginx stehen in `setup.sh` (`user_data`). Die Änderung ersetzt darum beide Instanzen (die Elastic IP
bleibt). Danach: `infra/update-github-env.sh` für beide Umgebungen und die laufende Version neu deployen.
