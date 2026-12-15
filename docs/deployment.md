# Deployment von TicTacTest (EC2 im Learner Lab)

TicTacTest läuft als Web-App auf einer EC2-Instanz. OpenTofu (`infra/`) stellt bereit, **wohin und wie** deployt
wird. **Welche Version** läuft, entscheidet das Deployment. So kann man einen neuen Release deployen, ohne die
Infrastruktur neu zu erstellen.

```
Browser ── http://<IP>/ ── nginx ─┬─ /                     Frontend (aus tictactest-frontend-X.Y.Z.zip)
                                  ├─ /config.js            Konfiguration (von der Infrastruktur)
                                  ├─ /backend/version.txt  Versionsabfrage (aus dem Manifest im JAR)
                                  └─ /tty/  (WebSocket) ── ttyd ── java -jar tictactest.jar   (ein Prozess pro Spiel)
```

## Infrastruktur (`infra/`)

Seit Auftrag 324-2 gibt es zwei Umgebungen, staging und prod (siehe [environments.md](environments.md#5-umsetzung-staging-und-prod-auftrag-324-2)).

| Datei | Inhalt |
|---|---|
| `modules/tictactest/main.tf` | Instanz mit `LabInstanceProfile`, Elastic IP, Security Group, Key-Pair |
| `modules/tictactest/setup.sh` | `user_data`: Einrichtung beim ersten Start (Java, ttyd, nginx, Dienst, `config.js`, Deploy-Skript) |
| `modules/tictactest/variables.tf` | Umgebung, AMI, Instanztyp, ttyd-Version + Prüfsumme, GitHub-Repo |
| `modules/tictactest/outputs.tf` | URLs und Instanz-ID (siehe unten) |
| `envs/staging/`, `envs/prod/` | Provider und Aufruf des Moduls pro Umgebung, eigener State |

| Anforderung | Umsetzung |
|---|---|
| Feste öffentliche Adresse | `aws_eip`: die IP bleibt, auch wenn das Learner Lab die Instanz stoppt und startet |
| Zugriff auf AWS ohne Access Keys | vorhandenes `LabInstanceProfile` (eigene IAM-Rollen sind im Lab verboten). Damit nimmt die Instanz SSM-Befehle an. |
| Laufzeit reproduzierbar | Corretto 25 und nginx aus dem Amazon-Linux-Repo, ttyd mit fester Version **und** SHA-256-Prüfsumme |
| Dienst | systemd-Unit `ttyd.service`: startet beim Booten, läuft als Benutzer `tictactest` (nicht root, keine Login-Shell), `Restart=always`, startet **nur** das JAR |
| Speicher | `-m 5` (max. 5 Spiele gleichzeitig) und `-Xmx64m` pro JVM, damit die `t2.micro` (1 GB) nicht vollläuft |

**Security Group:**

| Port | Wer | Warum |
|---|---|---|
| 80 | alle | Frontend, Terminal und Versionsabfrage über nginx. ttyd selbst hört nur auf `127.0.0.1:7681`. |
| 22 | niemand (`var.ssh_cidrs` ist leer) | zu auf staging und prod. Deployment und Fehlersuche laufen über SSM. Für eine Ausnahme die eigene IP eintragen (`["1.2.3.4/32"]`). |

Raus ist alles erlaubt (Pakete, Download vom GitHub-Release, Verbindung zu SSM).

### Frontend: nginx statt S3

Geplant war ein S3-Bucket als Static Website. Im Learner Lab bricht `tofu apply` beim Bucket aber ab: Der AWS-Provider
liest bei jedem Bucket die Object-Lock-Konfiguration, und genau das verbietet eine Service Control Policy vom Lab
(`AccessDenied ... s3:GetBucketObjectLockConfiguration ... explicit deny in a service control policy`, auch mit
Provider 5.x). Darum liefert nginx auf der Instanz das Frontend aus.

Das Frontend bleibt trotzdem getrennt: eigenes Release-Asset, eigenes Deployment, eigener Ordner (`/var/www/tictactest`).
Vorteil: Frontend und Web-Konsole haben dieselbe Origin, CORS ist nicht nötig.

### config.js kommt von der Infrastruktur

`setup.sh` schreibt `/opt/tictactest/config.js`, nginx liefert sie unter `/config.js` aus. Weil Frontend und Terminal
auf demselben Server laufen, reichen relative Pfade (`/tty/`, `/backend/version.txt`), es steht keine IP im Code.
Die Datei liegt **ausserhalb** vom Frontend-Ordner, ein Frontend-Deployment kann sie also nicht löschen.

Öffentlich ausgeliefert wird nur, was im Frontend-Archiv steht. Dort darf nie etwas Geheimes landen (Credentials,
Schlüssel, `tfstate`), weil jeder die Dateien lesen kann.

### Wie kommt das JAR auf die Instanz?

Die Instanz lädt es **direkt vom GitHub-Release** und prüft die SHA-256-Prüfsumme. Das macht das Skript
`/usr/local/bin/tictactest-deploy` (aus `setup.sh`):

```bash
tictactest-deploy backend 1.1.0    # JAR holen, prüfen, version.txt aus dem Manifest schreiben, ttyd neu starten
tictactest-deploy frontend 1.1.0   # Archiv holen, prüfen, Frontend-Ordner komplett ersetzen
```

| Frage | Antwort |
|---|---|
| Warum GitHub-Release? | Einfachste Lösung: kein zusätzlicher Bucket, deployt wird genau das Release-Artefakt. |
| Repo privat? | Dann bräuchte die Instanz ein GitHub-Token. Besser wäre dann ein privater S3-Bucket, den die Instanz über das Instance Profile liest. |
| Welche Version nach einem Neustart? | Das JAR liegt auf der Disk (EBS) unter `/opt/tictactest/tictactest.jar`. systemd startet einfach wieder dieses. |
| Version wechseln? | `tictactest-deploy backend <neue Version>` per SSM, die Instanz bleibt. |
| Warum nicht in `user_data`? | `user_data` läuft nur beim ersten Start. Eine neue Version hätte eine neue Instanz gebraucht. Darum steht in `setup.sh` keine Version. |

`user_data_replace_on_change = true`: Ändert sich `setup.sh`, erstellt OpenTofu eine **neue** Instanz, sonst würde die
Änderung nie ausgeführt. Die Elastic IP wird umgehängt, die App muss danach neu deployt werden.

### Outputs

| Output | Wofür | Vertraulich? |
|---|---|---|
| `frontend_url` | hier spielen | nein |
| `terminal_url`, `version_url` | Web-Konsole, Versionsabfrage | nein |
| `instance_id` | Ziel für `aws ssm send-command` (Pipeline) | nein, ohne AWS-Zugang nutzlos |
| `public_ip`, `ssh_command` | Fehlersuche | nein, der private Schlüssel bleibt lokal |

Vertraulich sind nur die AWS-Credentials und der private SSH-Schlüssel. Sie stehen in keinem Output und nicht im Repo.

## Deploy von Hand

**SSM statt SSH:** `aws ssm send-command` braucht nur AWS-Credentials, die die Pipeline sowieso hat. Mit SSH bräuchte
GitHub zusätzlich den privaten Schlüssel, und Port 22 müsste für die (wechselnden) IPs von GitHub offen sein.
Nachteil von SSM: Der Befehl läuft asynchron, man muss auf das Ergebnis warten und es abholen.

```bash
# 0. Credentials aus dem Learner Lab (AWS Details → AWS CLI) nach ~/.aws/credentials kopieren
aws sts get-caller-identity

# 1. Infrastruktur (nur wenn sie sich ändert), hier staging
cd infra/envs/staging
tofu init
tofu apply
I=$(tofu output -raw instance_id)
IP=$(tofu output -raw public_ip)

# 2. Release deployen (hier 1.1.0): Backend und Frontend
C=$(aws ssm send-command --instance-ids $I --document-name AWS-RunShellScript \
  --parameters 'commands=["tictactest-deploy backend 1.1.0","tictactest-deploy frontend 1.1.0"]' \
  --query Command.CommandId --output text)
aws ssm wait command-executed --command-id $C --instance-id $I
aws ssm get-command-invocation --command-id $C --instance-id $I --query '[Status,StandardOutputContent]'

# 3. Prüfen
curl http://$IP/backend/version.txt   # 1.1.0
curl http://$IP/version.txt           # 1.1.0 (Frontend)
tofu plan                             # No changes: das Deployment hat die Infrastruktur nicht verändert
```

### Release A (1.1.0)

Deployt mit den Befehlen oben, im Browser gespielt, beide Versionen werden angezeigt:

![Release A im Browser](img/deployment-release-a.png)

### Release B (1.1.1)

Sichtbare Änderung im Frontend (blauer Titel) und neue Version. Deployt mit denselben Befehlen wie oben, nur mit
`1.1.1`, **ohne** `tofu apply` und ohne neue Instanz (gleiche Instanz-ID `i-0d082e4bdbf45932d`).
Ergebnis: Backend und Frontend melden `1.1.1`, `tofu plan` zeigt `No changes. Your infrastructure matches the configuration.`

![Release B im Browser](img/deployment-release-b.png)

## Robustheit (24.11.2026)

| Experiment | Ergebnis |
|---|---|
| Instanz stoppen und starten (wie Ende einer Lab-Session) | IP gleich (Elastic IP), ttyd und nginx starten von selbst, es läuft wieder **1.1.0**. Nichts zu tun. |
| Einrichtung ändern (neue `Environment=`-Zeile in der Unit) | `tofu plan`: `aws_instance.tictactest must be replaced` (`user_data # forces replacement`), Elastic IP `updated in-place`. Die IP bleibt, aber die neue Instanz ist leer: die App muss neu deployt werden. |
| `tofu destroy` + `tofu apply` | Neue Instanz-ID **und neue IP** (`100.30.10.114` → `34.199.145.79`), weil auch die Elastic IP neu ist. Terminal leer, Versionsabfrage 404, Frontend 403. Nötig: Release neu deployen (Schritt 2). Danach läuft 1.1.0 und `tofu plan` zeigt keine Änderung. |

## Automatisches Deployment (Auftrag 3)

```
git tag vX.Y.Z ──► release.yml
                     ├─ Job release: Tests, JAR + Frontend-Archiv bauen, GitHub-Release erstellen
                     └─ Job deploy (needs: release)
                          ├─ scripts/changes.sh: Vergleich mit dem vorherigen Release-Tag
                          ├─ AWS-Zugang prüfen (abgelaufene Credentials?)
                          ├─ backend geändert?  → scripts/deploy.sh backend X.Y.Z   → SSM → tictactest-deploy → Prüfung
                          └─ frontend geändert? → scripts/deploy.sh frontend X.Y.Z  → SSM → tictactest-deploy → Prüfung

Actions → deploy → "Run workflow" (Version eingeben) ──► deploy.yml: Backend + Frontend dieser Version
```

- **Nur bei einem Release:** Der Deploy-Job hängt im `release.yml`, und der startet nur bei einem Tag `v*`.
  Ein Push auf `main` startet nur `build.yml`, dort gibt es keinen Deploy-Schritt.
- **Release-Artefakte, nicht neu gebaut:** Die Instanz lädt JAR bzw. Archiv vom GitHub-Release und prüft die Prüfsumme.
- **Keine neue Infrastruktur:** Die Pipeline kennt nur `aws ssm send-command`. `tofu apply` läuft weiterhin nur lokal.
- **Nie zwei gleichzeitig:** Beide Workflows nutzen `concurrency: group: deploy`. Ein zweites Deployment wartet.
- Warum ein Job im `release.yml` und kein eigener Workflow mit `on: release`? Ein Release, der mit dem `GITHUB_TOKEN`
  erstellt wird, löst keine weiteren Workflows aus. Mit `needs: release` läuft das Deployment auch erst, wenn der
  Release wirklich existiert.

### Secrets-Konzept

Seit Auftrag 324-2 stehen die Werte pro Umgebung in den GitHub Environments `staging` und `prod`
(siehe [environments.md](environments.md#github-environments-teil-4)). Die AWS-Credentials bleiben Repository-Secrets,
weil beide Umgebungen im selben Lab-Konto liegen.


| Wert | Wo | Warum |
|---|---|---|
| `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | **GitHub Secrets** | Zugang zum AWS-Konto, geheim |
| `INSTANCE_ID` | **Environment Variable** (`staging`, `prod`) | aus `tofu output instance_id`, nicht geheim (ohne AWS-Zugang nutzlos) |
| `APP_URL` | **Environment Variable** (`staging`, `prod`) | `http://<public_ip>`, ist sowieso öffentlich |
| SSH-Schlüssel (pro Umgebung einer) | **nicht in GitHub** | nur lokal zur Fehlersuche, die Pipeline braucht ihn nicht (SSM) |
| `GITHUB_TOKEN` | automatisch | für `gh release view`, gilt nur während des Laufs |

**Secrets vs. Variables:** Secrets sind verschlüsselt, man kann sie nach dem Speichern nicht mehr ansehen, und in Logs
werden sie als `***` ausgeblendet. Variables sind normaler Text, sichtbar für alle mit Zugriff auf die Einstellungen,
und erscheinen im Log. Faustregel: Alles, was Zugriff gibt, ist ein Secret. Alles, was nur eine Adresse oder ID ist,
ist eine Variable.

**Woher, wie lange gültig?** Learner Lab → *AWS Details* → *AWS CLI*. Das sind temporäre Credentials der Rolle
`voclabs` mit Session Token, gültig nur für die laufende Lab-Session (ca. 4 h).

**Nach jeder neuen Session** (bzw. vor einem Release) die drei Secrets erneuern:

```bash
# Credentials zuerst lokal in ~/.aws/credentials, dann ohne Anzeige in GitHub übernehmen
aws configure get aws_access_key_id     | gh secret set AWS_ACCESS_KEY_ID
aws configure get aws_secret_access_key | gh secret set AWS_SECRET_ACCESS_KEY
aws configure get aws_session_token     | gh secret set AWS_SESSION_TOKEN
```

**Release mit abgelaufenen Credentials:** Der Release selbst wird erstellt (braucht kein AWS). Im Deploy-Job schlägt der
Schritt *AWS-Zugang pruefen* fehl, der Lauf ist rot und nichts wird deployt. Nachholen: Lab starten, Secrets erneuern,
dann *Actions → deploy → Run workflow* mit der Version.

**Getestet (24.11.2026, neue Lab-Session, Secrets noch alt):** Der [deploy-Lauf](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45474107000)
wurde rot, aber erst bei `ssm:SendCommand`:
`AccessDeniedException ... with an explicit deny in an identity-based policy: .../voc-cancel-cred`.
Die alten Credentials sind also nicht einfach ungültig, das Lab hängt eine Sperr-Policy an. `aws sts get-caller-identity`
(unsere erste Prüfung) geht damit noch durch. Darum prüft der Schritt jetzt mit einer echten SSM-Abfrage
(`aws ssm describe-instance-information`), die gleich gesperrt ist wie das Deployment. Nach dem Erneuern der Secrets
lief der Deploy wieder grün (siehe Tabelle unten). Die Instanz lief nach dem Lab-Neustart mit derselben IP und
derselben Version weiter.

**Wer sieht oder benutzt die Secrets?**
- Sehen: niemand, auch Admins können sie nur überschreiben.
- Benutzen: jeder Workflow im Repo, also jeder mit Schreibrechten (kann einen Workflow ändern).
- Logs: GitHub maskiert die Werte. Trotzdem nie `echo $AWS_SECRET_ACCESS_KEY` oder `set -x` mit Secrets. Die Logs
  der Läufe wurden kontrolliert, es erscheinen nur `***`.
- Forks und Pull Requests aus Forks bekommen **keine** Secrets. Darum deployt bei uns auch nur ein Tag, kein PR.

**Schaden, wenn ein Secret öffentlich wird:** Jemand könnte im Lab-Konto Instanzen starten (Budget weg, Krypto-Mining),
unsere Instanz per SSM übernehmen oder alles löschen. Reaktion: Lab-Session beenden bzw. *Reset* (macht die Credentials
ungültig), neue Credentials setzen, im Konto nach fremden Ressourcen suchen, Lehrperson informieren. Dass die Tokens
nach ein paar Stunden sowieso ablaufen, begrenzt den Schaden.

**In einem echten Unternehmen: OIDC.** GitHub Actions bekommt bei jedem Lauf ein kurzlebiges, signiertes Token
(OpenID Connect). AWS vertraut GitHub als Identity Provider und gibt dafür über `sts:AssumeRoleWithWebIdentity`
temporäre Credentials für eine Rolle mit genau den nötigen Rechten (z.B. nur `ssm:SendCommand` auf diese Instanz).
Die Rolle kann man auf ein Repo und einen Branch/Tag oder ein Environment einschränken. Es gibt dann **kein
gespeichertes Secret** mehr, das ablaufen oder geleakt werden kann. Im Learner Lab geht das nicht, weil wir keine IAM-Rollen
und keinen Identity Provider anlegen dürfen.

### Änderungen zwischen Releases erkennen

> Stand Auftrag 3. Seit Auftrag 324-3 vergleicht `scripts/changes.sh` mit der Version, die **in der Zielumgebung
> läuft**, nicht mehr mit dem vorherigen Tag (siehe [Promotion](#promotion-nach-prod-und-hotfix-auftrag-324-3)).
> Die Pfade unten gelten weiterhin.

`scripts/changes.sh <tag>` vergleicht den Tag mit dem **vorherigen Release-Tag**
(`git describe --tags --abbrev=0 --match 'v*' <tag>^`):

| Pfad | zählt als |
|---|---|
| `src/main/`, `settings.gradle`, `gradle/` | Backend (kommt ins JAR) |
| `build.gradle` | Backend, aber nur wenn sich **mehr als** die Zeile `version = …` ändert (die ändert sich bei jedem Release) |
| `frontend/` | Frontend |
| `src/test/`, `docs/`, `*.md`, `.github/`, `scripts/`, `infra/` | weder noch (Tests, Doku, Betrieb). `infra/` wird mit `tofu apply` ausgerollt, nicht mit einem Release. |

- **Warum mit dem vorherigen Tag und nicht mit dem letzten Commit?** Zwischen zwei Releases liegen oft viele Commits
  (mehrere PRs). Der letzte Commit ist z.B. nur „Version erhöhen“. Laufen tut aber die Version vom letzten Release,
  darum muss alles seit diesem Release betrachtet werden.
- **Erster Release:** Es gibt keinen vorherigen Tag, also wird alles deployt.
- **Warum nicht `paths:` im Workflow?** Der `paths`-Filter wirkt nur bei Push/PR auf Branches und vergleicht mit dem
  vorherigen Push. Bei einem Tag-Push wird er ignoriert, und er kann nicht zwei Tags vergleichen.
- Getestet mit den alten Tags: `v1.0.0` → beides (erster Release), `v1.0.1` → Backend, `v1.1.0` und `v1.1.1` → nur Frontend.

### Backend und Frontend deployen

`scripts/deploy.sh backend|frontend <version>` macht:

1. `aws ssm send-command` → auf der Instanz `tictactest-deploy …` (Download, Prüfsumme, ersetzen, Neustart)
2. Beim Backend zusätzlich ein Smoke-Test auf der Instanz: Startet das JAR und fragt nach dem ersten Zug?
3. Auf das Ergebnis warten. Status nicht `Success` → Workflow schlägt fehl.
4. Von aussen per HTTP prüfen (`/backend/version.txt` bzw. `/version.txt`), dass **genau** die neue Version
   ausgeliefert wird. Nach 60 Sekunden ohne Erfolg schlägt der Workflow fehl.

**Frontend:** Der Ordner `/var/www/tictactest` wird komplett durch den Inhalt des Archivs ersetzt, gelöschte Dateien
verschwinden. `config.js` liegt in `/opt/tictactest` und wird darum nicht angefasst. Würde ein Frontend-Deployment die
Konfiguration löschen, fände `app.js` keine `TICTACTEST_CONFIG`: das Terminal bliebe leer und es stünde „config.js
fehlt“. Darum ist `config.js` nicht im Archiv und liegt nicht im Frontend-Ordner. Schlägt der Download fehl, bleibt das
alte Frontend stehen (ersetzt wird erst am Schluss).

**Spieler während des Neustarts:** `systemctl restart ttyd` beendet alle laufenden Java-Prozesse, laufende Partien
brechen ab. Verhindern könnte man das z.B. so: neue Version auf einem zweiten Port starten, nginx auf den neuen Port
umstellen (`nginx -s reload` trennt keine bestehenden Verbindungen) und die alte Version erst beenden, wenn keine
Partie mehr läuft (Blue/Green). Oder nur deployen, wenn niemand spielt.

**Welche Version nach einem Neustart im Lab?** Die zuletzt deployte: Das JAR liegt auf der Disk der Instanz, systemd
startet es beim Booten wieder.

### Gezielt eine Version deployen

*Actions → deploy → Run workflow*, Version z.B. `1.1.0` eingeben und seit Auftrag 324-3 die Umgebung wählen.
Deployt die Teile, die sich gegenüber der laufenden Version unterscheiden.
Die Eingabe wird geprüft (Format `X.Y.Z`, Release muss existieren) und nur über eine Umgebungsvariable verwendet,
damit man keine Befehle einschleusen kann.

| Fall | Vorgehen |
|---|---|
| Rollback | `deploy` mit der alten Version starten |
| Kaputter Release | Die Prüfung schlägt fehl (Smoke-Test oder Versionsprüfung), der Lauf ist rot. Danach `deploy` mit der letzten guten Version, das dauert ca. 1 Minute. |
| Nach `tofu destroy` + `tofu apply` | `infra/update-github-env.sh <umgebung>` (neue `INSTANCE_ID` und `APP_URL`), dann `deploy` mit der aktuellen Version. Die README-URL ändert sich, weil die Elastic IP neu ist. |

```bash
infra/update-github-env.sh staging
gh workflow run deploy -f version=1.1.1 -f environment=staging
```

## Nachweis der Trennung (24.11.2026)

Live-Versionen jeweils danach mit `curl <APP_URL>/backend/version.txt` und `curl <APP_URL>/version.txt` geprüft.

| Fall | Lauf | Deploy-Job | Backend / Frontend danach |
|---|---|---|---|
| nur Pipeline/Doku (`v1.2.0`) | [release v1.2.0](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45424617429) | `backend=false`, `frontend=false`, nichts deployt | 1.1.1 / 1.1.1 (unverändert) |
| nur Frontend (`v1.2.1`, Terminal-Rahmen blau) | [release v1.2.1](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45428032000) | nur *Frontend deployen* | **1.1.1** / 1.2.1 |
| nur Backend (`v1.2.2`, Begrüssung im Spiel) | [release v1.2.2](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45428487025) | nur *Backend deployen* | 1.2.2 / **1.2.1** |
| beides (`v1.2.3`) | [release v1.2.3](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45428820513) | *Backend* und *Frontend deployen* | 1.2.3 / 1.2.3 |
| Push auf `main` ohne Tag (Merge von #23) | [build](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45428812297) | es laufen nur `build` und `coverage-pages`, **kein** `release`/`deploy` | unverändert |
| Rollback auf 1.1.0 | [deploy 1.1.0](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45429101717) | grün nach 18 s | 1.1.0 / 1.1.0 |
| Fehlerfall: 1.0.3 (hat kein Frontend-Archiv) | [deploy 1.0.3](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45429203310) | **rot**: Backend deployt, Frontend `curl: (22) … 404`, Lauf schlägt fehl | 1.0.3 / 1.1.0 (gemischt!) |
| wieder auf aktuelle Version | [deploy 1.2.3](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45429301484) | grün nach 23 s | 1.2.3 / 1.2.3 |
| neue Lab-Session, Secrets noch alt | [deploy 1.2.3](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45474107000) | **rot**: `AccessDenied ... voc-cancel-cred` | 1.2.3 / 1.2.3 (lief nach Lab-Neustart weiter) |
| Secrets erneuert, nachgeholt | [deploy 1.2.3](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/45476089874) | grün | 1.2.3 / 1.2.3 |

**Erkenntnisse:**
- Die Änderungserkennung funktioniert: Bei 1.2.1 blieb das Backend auf 1.1.1, bei 1.2.2 das Frontend auf 1.2.1.
- Der Fehlerfall wird erkannt (roter Lauf), aber er hinterlässt einen gemischten Zustand, weil das Backend schon
  deployt war. Das Frontend blieb wenigstens auf der alten Version stehen. Wieder eine funktionierende Version laufen
  zu haben, dauerte mit `deploy` weniger als eine halbe Minute. Besser wäre: zuerst prüfen, ob **alle** Assets der
  Version existieren, erst dann deployen.
- Ein JAR, das nicht startet, würde der Smoke-Test (`where to put` muss erscheinen) erkennen. Das alte JAR ist dann
  aber schon ersetzt, also gleich wie oben: rot und mit `deploy` die letzte gute Version nachschieben.
- In den Logs erscheinen die Secrets nur als `***` (kontrolliert mit `gh run view --log`).

## Reflexion: Umgebungen und Promotion

### Weg einer Änderung

```
Backend-Änderung (z.B. src/main/…/TicTacToeMain.java)
  Branch → PR (build.yml: Tests, Coverage-Gate) → Merge auf main (nichts wird deployt)
  → Version + CHANGELOG erhöhen → Tag vX.Y.Z
  → release.yml: Tests, JAR bauen, Smoke-Test, GitHub-Release mit JAR
  → deploy: changes.sh = backend → SSM → Instanz lädt JAR vom Release → ttyd neu starten
  → Smoke-Test + /backend/version.txt == X.Y.Z → grün

Frontend-Änderung (z.B. frontend/style.css)
  Branch → PR → Merge auf main (nichts wird deployt)
  → Version + CHANGELOG → Tag vX.Y.Z
  → release.yml: Frontend-Archiv (ohne config.js, mit version.txt) im GitHub-Release
  → deploy: changes.sh = frontend → SSM → Instanz ersetzt /var/www/tictactest (config.js bleibt)
  → /version.txt == X.Y.Z → grün
```

| Automatisch | Noch manuell |
|---|---|
| Tests, Build, Release, Änderungserkennung, Deployment, Versionsprüfung | Tag setzen (bewusste Entscheidung) |
| | `tofu apply` bei Änderungen an `infra/` |
| | Learner-Lab-Credentials in die Secrets kopieren (jede Session) |
| | `INSTANCE_ID`/`APP_URL` anpassen nach `tofu destroy` |

### Mehrere Umgebungen (dev, staging, prod)

Die OpenTofu-Konfiguration bräuchte eine Variable `environment`, die in Namen und Tags vorkommt
(`tictactest-${var.environment}`), sonst kollidieren z.B. Key-Pair und Security Group. Jede Umgebung bekommt einen
**eigenen State** (z.B. `tofu workspace` oder ein eigener State-Pfad pro Umgebung) und eine eigene `.tfvars`-Datei.

| Gleich in allen Umgebungen | Unterschiedlich |
|---|---|
| Code (`*.tf`, `setup.sh`), Betriebssystem, Java- und ttyd-Version | Instanztyp (dev klein, prod grösser), Anzahl Spiele (`-m`) |
| Ablauf des Deployments | IP/URL, Instanz-ID → eigene GitHub Variables pro Environment |
| die Release-Artefakte | SSH offen (dev) oder zu (prod), evtl. AWS-Konto |

### Promotion-Strategie

```
Tag vX.Y.Z ──► dev (automatisch) ──► staging (automatisch, wenn dev grün) ──► prod (Knopf + Freigabe)
                 Smoke-Test            E2E-Test im Browser                     Required Reviewer
```

- **Dasselbe Artefakt** wird weitergereicht, es wird **nicht** pro Umgebung neu gebaut. Nur so ist das, was in prod
  läuft, genau das, was in dev und staging getestet wurde (gleiche Prüfsumme). Ein neuer Build könnte andere
  Abhängigkeiten oder einen anderen Commit enthalten. Bei uns passt das schon: Deployt wird immer das Release-Asset.
- **Auslöser:** Push auf `main` → nur Tests (oder höchstens dev). Tag → Release und dev. Erfolgreicher Test in dev →
  staging. prod nur per manuellem Knopf (`workflow_dispatch` bzw. Freigabe).
- **Prüfung vor der nächsten Umgebung:** Smoke-Test (startet das JAR, läuft die richtige Version?) für dev. Für
  staging ein End-to-End-Test über die echte URL: Seite laden, im Terminal eine Partie spielen (z.B. mit Playwright),
  beide Versionen kontrollieren.
- **Wer darf nach prod?** GitHub Environments `dev`, `staging`, `prod` mit eigenen Secrets/Variables. `prod` mit
  *Required Reviewers* (z.B. Lehrperson/Teamleitung) und nur von Tags aus. Der Job wartet, bis jemand freigibt.
- **Änderungserkennung bei mehreren Umgebungen:** Der Vergleich „Tag gegen vorherigen Tag“ reicht dann nicht mehr. Wenn
  prod noch auf 1.1.0 ist und staging schon auf 1.3.0, darf man für prod nicht mit 1.2.0 vergleichen, sonst fehlt
  eine Änderung aus 1.2.0. Man muss mit der Version vergleichen, die **in dieser Umgebung läuft** (z.B. aus
  `/backend/version.txt` und `/version.txt` gelesen). Oder einfacher und sicherer: bei einer Promotion immer Backend
  **und** Frontend deployen (wie unser `deploy.yml`). Unveränderte Teile neu zu deployen schadet nicht, weil es
  dasselbe Artefakt ist.

## Promotion nach prod und Hotfix (Auftrag 324-3)

### Ablauf

```
git tag vX.Y.Z ──► release.yml
                     ├─ Job release: Tests, JAR + Frontend-Archiv bauen (nur hier!), GitHub-Release
                     └─ Job staging ──► deploy-env.yml (staging)
                                          ├─ gate:   Release vollständig?
                                          └─ deploy: nur Geändertes → Smoke-Tests → Umgebungsprüfungen
                                                     → Vermerk „G3 bestanden“ im Release
Abnahme auf staging → docs/abnahme/X.Y.Z.md (Entscheid: freigegeben / abgelehnt)

Actions → deploy → Version + prod ──► deploy-env.yml (prod)
                                          ├─ gate:   Release vollständig, nicht abgelehnt, „G3 bestanden“,
                                          │          Abnahmeprotokoll freigegeben (Link im Lauf)
                                          └─ deploy: ⏸ Freigabe (Required Reviewer)
                                                     → Hotfixes enthalten? / Rollback erlaubt?
                                                     → nur Geändertes → Smoke-Tests → Umgebungsprüfungen
                                                     → Vermerk „auf prod deployt“ im Release
```

| Regel | Umsetzung |
|---|---|
| Push auf main deployt nichts | Nur `release.yml` (Tag `v*`) und `deploy.yml` (von Hand) rufen `deploy-env.yml` auf. `build.yml` deployt nie. |
| Jeder Release landet automatisch auf staging | Job `staging` in `release.yml` |
| prod nur nach den Gates und der Freigabe | Job `gate` (vor der Freigabe) und Environment `prod` mit Required Reviewer. Ist ein Gate rot, wird die Freigabe gar nicht erst angefragt. Gates im Detail: [TESTING.md, Kapitel 11](TESTING.md#11-quality-gates). |
| prod erhält dieselben Artefakte | Gebaut wird nur im Job `release`. Beide Umgebungen laden dasselbe Asset vom GitHub-Release und prüfen dieselbe `.sha256`. |
| nichts fest verdrahtet | `INSTANCE_ID` und `APP_URL` aus dem Environment, der Job wählt nur `environment: <name>` |
| Änderungserkennung pro Umgebung | `scripts/changes.sh backend\|frontend <läuft> <neu>`: die laufende Version kommt aus `APP_URL/backend/version.txt` bzw. `APP_URL/version.txt`. Unbekannte Version (neue Instanz) → alles deployen. |
| keine parallelen Deployments in dieselbe Umgebung | `concurrency: deploy-<umgebung>`: staging und prod dürfen gleichzeitig, zweimal prod wartet |
| Wiederverwendung | Ein Workflow `deploy-env.yml` (`workflow_call`) für beide Umgebungen und beide Auslöser. So sind staging und prod garantiert gleich geprüft. |

**Schutz der Umgebung prod** (Settings → Environments):

| Einstellung | staging | prod |
|---|---|---|
| Required Reviewers | – | `DuarteSantos8` (als Einzelperson ist *Prevent self-review* aus, siehe TESTING.md Kap. 13) |
| Deployment branches and tags | Branch `main`, Tags `v*` | Branch `main`, Tags `v*` |

Tags `v*` statt nur `main`: Ein Hotfix-Tag (z.B. `v1.5.1`) liegt auf `hotfix/1.5.1`, nicht auf main. Sein
`release.yml` deployt nach staging. Würde nur `main` gelten, wäre das blockiert. Ein Feature-Branch kann nie deployen.

**Smoke-Tests** (`scripts/smoke.sh`, nach jedem Deployment, liest nur): Backend und Frontend melden die erwartete
Version (max. 60 s warten), Frontend (`/`), `config.js` und Web-Konsole (`/tty/`) antworten. Danach die
Umgebungsprüfungen `./gradlew environmentTest` (TZ-U01–U05), Report als Artifact `environment-test-<umgebung>-<version>`.
Jeder Fehler macht den Lauf rot.

**Testprotokoll für die freigebende Person:** Der Job `gate` schreibt den Link auf `docs/abnahme/X.Y.Z.md` und auf
den Release in die Zusammenfassung des Laufs. Wer freigibt, sieht ihn auf derselben Seite wie den Knopf
*Review deployments*. Im Release selbst steht der Link auf den G3-Lauf.

### Freigabe erst nach Stunden oder Tagen (abgelaufene Credentials)

Die Freigabe kann lange nach dem staging-Deployment kommen. Die Learner-Lab-Credentials gelten nur ca. 4 Stunden.
Deshalb:

1. Der Schritt *AWS-Zugang pruefen* läuft **nach** der Freigabe und vor dem ersten Zugriff auf AWS. Sind die
   Credentials abgelaufen, wird der Lauf mit einer klaren Meldung rot, bevor irgendetwas deployt ist.
2. Lab starten, Secrets erneuern (siehe [Secrets-Konzept](#secrets-konzept)), im Lauf *Re-run failed jobs*.
   Die Gates laufen dabei nochmals, die Freigabe muss nochmals erteilt werden.
3. Besser: vor dem Freigeben das Lab starten und die Secrets erneuern.

Die Gates selbst brauchen kein AWS (nur GitHub). Ein abgelaufenes Lab kann also nie eine falsche Freigabe auslösen,
nur ein Deployment verzögern. In einer Firma löst OIDC das Problem (kurzlebige Credentials pro Lauf).

### Vermutungen aus Auftrag 324-1 geprüft

| Vermutung | Ergebnis | Anpassung |
|---|---|---|
| `release.yml` bricht ab, wenn der Tag nicht auf main liegt | stimmt (`git merge-base --is-ancestor … origin/main`) | Tag auf `main` **oder** auf einem Branch `hotfix/*` erlaubt |
| Änderungserkennung vergleicht bei einem Hotfix-Tag mit dem falschen Tag | stimmt: `git describe` nimmt den nächsten Tag in der Vorgeschichte, nicht die Version auf der Umgebung | `changes.sh` vergleicht mit der laufenden Version der Zielumgebung |
| Hotfix wird auf GitHub „Latest“ | stimmt (die Release-Action macht jeden neuen Release zu „Latest“) | `make_latest: false`, wenn der Tag nicht auf main liegt. Für das Deployment spielt „Latest“ keine Rolle: Die Instanz lädt immer eine bestimmte Version, auch nach einem Neustart läuft das JAR von der Disk. |
| Changelog | Abschnitt `## X.Y.Z` steht zuerst nur auf dem Hotfix-Branch | beim Merge nach main bleibt er als eigener Abschnitt, nach Version sortiert |

### Hotfix: Anleitung für den Notfall

Beispiel: Auf prod läuft `1.5.0`, staging hat `1.6.0` in der Abnahme, main hat weitere Commits.

1. **Rollback genügt?** Wenn eine ältere Version, die schon auf prod lief, den Fehler nicht hat: *Actions → deploy*,
   Version eingeben, `prod`, freigeben. Fertig (siehe Rollback unten).
2. **Laufende Version auf prod nachsehen:** `curl <prod-URL>/backend/version.txt` und `/version.txt` → `1.5.0`.
3. **Hotfix-Branch ab genau diesem Tag:**
   ```bash
   git fetch --tags
   git checkout -b hotfix/1.5.1 v1.5.0
   git push -u origin hotfix/1.5.1
   ```
4. **Zuerst der Test, der den Fehler zeigt** (Regressionstest), auf einem Arbeitsbranch committen und pushen:
   die CI muss **rot** werden. Dann der Fix im nächsten Commit, CI grün.
5. **Version erhöhen** (PATCH): `version = '1.5.1'` in `build.gradle`, Abschnitt `## 1.5.1 - Datum` in `CHANGELOG.md`.
6. **PR auf `hotfix/1.5.1`** (nicht auf main), CI grün, mergen.
7. **Tag auf dem Hotfix-Branch:**
   ```bash
   git checkout hotfix/1.5.1 && git pull
   git tag -a v1.5.1 -m "Hotfix v1.5.1" && git push origin v1.5.1
   ```
   `release.yml` erstellt den Release (nicht „Latest“) und deployt ihn nach staging (die Abnahme von 1.6.0 wird
   unterbrochen). Smoke-Tests und Umgebungsprüfungen müssen grün sein → Vermerk „G3 bestanden“.
8. **Kurze Abnahme auf staging:** Fehler nicht mehr reproduzierbar, eine Partie spielen → `docs/abnahme/1.5.1.md`
   mit `**Entscheid:** freigegeben` per PR auf main.
9. **Nach prod:** *Actions → deploy*, `1.5.1`, `prod`, freigeben. prod bekommt nur die Teile, die sich seit `1.5.0`
   geändert haben, also nur den Fix.
10. **Fix zurück nach main:** PR `hotfix/1.5.1` → `main` (Merge, kein Cherry-Pick). Vergisst man das, blockiert die
    Pipeline den nächsten Release für prod (`v1.5.1` ist nicht in seiner Vorgeschichte).
11. **staging wieder auf den Kandidaten:** Ein offener Release ohne Fix (`1.6.0`) darf nicht nach prod. Neuer Release
    von main (enthält den Fix) → automatisch auf staging, Abnahme beginnt neu.

### Rollback

*Actions → deploy*, ältere Version, `prod`. Erlaubt sind nur Versionen mit dem Vermerk „auf prod deployt“ im Release
(liefen schon auf prod, waren also freigegeben). Ein abgelehnter Release scheitert schon am Gate. Die Freigabe
braucht es technisch trotzdem (ein Klick, keine neue Abnahme). Deployt wird nur, was sich zwischen den beiden
Versionen unterscheidet, danach laufen Smoke-Tests und Umgebungsprüfungen.

### Nachweis (14./15.12.2026)

Versionen jeweils als *Backend / Frontend*, gelesen von `/backend/version.txt` und `/version.txt`.
Abnahmeprotokolle: [docs/abnahme/](abnahme/).

**Vorbereitung (324-2, Teil 5 angewendet):** `tofu apply` in `infra/envs/staging` und `infra/envs/prod` ersetzte
beide Instanzen (`user_data` geändert, Elastic IPs blieben), prod bekam Löschschutz und keinen Port 22 mehr.
Danach `infra/update-github-env.sh` für beide Umgebungen und staging mit [deploy 1.2.3 staging](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49386863141)
neu deployt. prod blieb leer bis zur ersten Promotion (ein Deployment von Hand an den Gates vorbei war nicht
gewollt). Der erste Versuch [deploy 1.2.3 staging](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49386019312) scheiterte an `429 Too Many Requests` von
Maven Central bei den Umgebungsprüfungen, behoben mit dem Gradle-Cache (PR #32).
Demo der Environments: [environments staging](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49382434209) und [environments prod](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49382444236) geben
verschiedene `APP_URL`/`INSTANCE_ID` aus.

| Fall | Läufe | staging vorher → nachher | prod vorher → nachher |
|---|---|---|---|
| **1 Normale Promotion** | [release v1.3.0](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49387622960) → Abnahme [1.3.0](abnahme/1.3.0.md) → [deploy 1.3.0 prod](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49388912539) (Freigabe) | 1.2.3 / 1.2.3 → 1.3.0 / 1.3.0 | leer → 1.3.0 / 1.3.0 |
| **2 Abgelehnt + Überspringen** | [release v1.4.0](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49405753117) (nur Backend) → Abnahme [1.4.0](abnahme/1.4.0.md) **abgelehnt** → [deploy 1.4.0 prod](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49406716388) **rot** am Gate („als abgelehnt markiert“, keine Freigabe angefragt). Regressionstest zuerst [rot](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49406846018), dann Fix → v1.5.0 → Abnahme [1.5.0](abnahme/1.5.0.md) → [deploy 1.5.0 prod](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49409067808) | 1.3.0 / 1.3.0 → 1.4.0 / 1.3.0 → 1.5.0 / 1.5.0 | 1.3.0 / 1.3.0 (bleibt bei 1.4.0) → 1.5.0 / 1.5.0: `backend=true frontend=true`, prod bekam auch die Backend-Änderung, die nur in 1.4.0 lag |
| **3 Fehlgeschlagenes Gate** | `APP_URL` von staging absichtlich auf die prod-URL gesetzt, dann [release v1.5.0](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49407639153): Smoke-Test **rot** („Backend meldet 1.5.0 (ist: 1.3.0)“). [deploy 1.5.0 prod](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49408229975) **rot** am Gate „G3 auf staging nicht bestanden“, keine Freigabe möglich. Nach `infra/update-github-env.sh staging`: [deploy 1.5.0 staging](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49408329484) grün | 1.4.0 / 1.3.0 → 1.5.0 / 1.5.0 (deployt, aber nicht bestanden) | 1.3.0 / 1.3.0 (unverändert) |
| **4 Hotfix** | Ausgangslage: [release v1.6.0](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49412543838) auf staging in Abnahme, auf main zusätzlich PR #40 (Quellcode-Link, unreleased). `hotfix/1.5.1` ab `v1.5.0`, Regressionstest E2E-10 zuerst [rot](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49414276560) (`OutOfMemoryError` mit `-Xmx32m`), Fix per PR #41 → [release v1.5.1](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49490105386) (nicht „Latest“) → Abnahme [1.5.1](abnahme/1.5.1.md) → [deploy 1.5.1 prod](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49490878463). Danach PR „Merge hotfix/1.5.1 nach main“, [release v1.7.0](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49494037247) → Abnahme [1.7.0](abnahme/1.7.0.md) → [deploy 1.7.0 prod](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49494796553) | 1.5.0 / 1.6.0 → 1.5.1 / 1.5.1 (Abnahme 1.6.0 unterbrochen) → 1.5.1 / 1.7.0 | 1.5.0 / 1.5.0 → **1.5.1 / 1.5.0** (`backend=true frontend=false`: nur der Fix) → 1.5.1 / 1.7.0 |
| **5 Rollback** | [deploy 1.5.1 prod](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49497012666) (Rollback, erlaubt weil 1.5.1 schon auf prod lief) → [deploy 1.7.0 prod](https://github.com/DuarteSantos8/450-tictactest-mvk/actions/runs/49497281914) | 1.5.1 / 1.7.0 (unverändert) | 1.5.1 / 1.7.0 → 1.5.1 / 1.5.1 → 1.5.1 / 1.7.0 |

**Gleiche Datei auf staging und prod (Fall 1):** SHA-256 per SSM gelesen (`sha256sum /opt/tictactest/tictactest.jar`):

| | SHA-256 von `tictactest.jar` |
|---|---|
| staging `i-05de9101b38ba6d88` | `a525cad836ef37fc0377c4b39ff75e54720f27815a7238d212d5bfa04454fde7` |
| prod `i-08fb8f60a44a35a92` | `a525cad836ef37fc0377c4b39ff75e54720f27815a7238d212d5bfa04454fde7` |
| `tictactest-1.3.0.jar.sha256` im Release | `a525cad836ef37fc0377c4b39ff75e54720f27815a7238d212d5bfa04454fde7` |

Das Frontend (`index.html`, `app.js`, `style.css`, `version.txt`) hatte von aussen auf beiden Umgebungen dieselbe
Prüfsumme, nur `config.js` unterscheidet sich (kommt von der Infrastruktur, `environment: 'staging'` bzw. `'prod'`).

**Hotfix ohne unfertige Änderungen:** `git diff --stat v1.5.0 v1.5.1` zeigt nur `HumanPlayer.java`, die Tests,
`build.gradle` (Version) und `CHANGELOG.md`. `git merge-base --is-ancestor v1.5.1 main` ist wahr (Fix auf main),
`git merge-base --is-ancestor v1.5.1 v1.6.0` falsch: 1.6.0 hätte die Pipeline nach dem Hotfix nicht mehr nach prod
gelassen (Schritt *Hotfixes enthalten*).

**Erkenntnisse:**
- Die Änderungserkennung gegen die **laufende** Version war entscheidend: In Fall 2 hätte ein Vergleich mit dem
  vorherigen Tag (`v1.4.0`) nur das Frontend nach prod gebracht.
- Die Gates vor der Freigabe sparen dem Release Manager Arbeit: Ein abgelehnter oder nicht geprüfter Release
  erscheint gar nicht erst als „Review deployments“.
- Die Lab-Session lief zwischen Fall 4 und dem Hotfix-Tag ab. Nichts ging kaputt: Die Instanzen starteten mit
  denselben IPs und Versionen, nach dem Erneuern der Secrets ging es weiter.
- Ein Regressionstest muss die Bedingungen der Umgebung nachbilden: F-05 trat mit viel Speicher (Test-JVM) gar
  nicht auf, erst mit `-Xmx32m` wie auf dem Server.
