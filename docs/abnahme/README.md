# Abnahmeprotokolle

Pro Release ein Protokoll `X.Y.Z.md` (Auftrag 450-2). Der Workflow `deploy` lässt eine Version nur nach prod, wenn
ihr Protokoll auf `main` liegt und die Zeile `**Entscheid:** freigegeben` enthält
(siehe [TESTING.md, Kapitel 11](../TESTING.md#11-quality-gates)).

Jede Abnahme hat zwei Teile (Abnahme-Testsuite in [TESTING.md, Kapitel 13](../TESTING.md#abnahme-testsuite)):
Playwright prüft die Fälle mit klarem Soll, Duarte prüft von Hand, was ein Urteil braucht (A-03 verständlich?,
A-06, A-07). Im Protokoll hat jeder Fall die Spalte **Wer** (Playwright / von Hand).
