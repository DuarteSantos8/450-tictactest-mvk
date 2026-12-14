# Modul: alle Ressourcen einer TicTacTest-Umgebung. Sie sind nur hier beschrieben, staging und prod
# (infra/envs/*) rufen dieses Modul mit eigenem Namen auf.
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Im Learner Lab darf man keine eigenen IAM-Rollen anlegen, darum das vorhandene Profil verwenden.
# Damit darf die Instanz z.B. SSM-Befehle empfangen, ohne dass Access Keys auf der Instanz liegen.
data "aws_iam_instance_profile" "lab" {
  name = "LabInstanceProfile"
}

# Nur der oeffentliche Schluessel geht zu AWS, der private bleibt auf dem eigenen Rechner
resource "aws_key_pair" "tictactest" {
  key_name   = "tictactest-${var.environment}"
  public_key = file(pathexpand(var.public_key_path))
}

# Firewall: nur das Noetigste rein, raus ist alles erlaubt (Pakete, GitHub-Release-Download, SSM)
resource "aws_security_group" "tictactest" {
  name        = "tictactest-${var.environment}"
  description = "Web-Konsole fuer TicTacTest"

  # nginx: Frontend, Terminal (/tty/) und Versionsabfrage fuer alle Spieler
  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # nur zur Fehlersuche, das Deployment laeuft ueber SSM und braucht SSH nicht.
  # Ohne Eintrag in ssh_cidrs (prod) gibt es die Regel gar nicht, Port 22 ist dann zu.
  dynamic "ingress" {
    for_each = length(var.ssh_cidrs) > 0 ? [1] : []
    content {
      description = "SSH"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = var.ssh_cidrs
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "tictactest-${var.environment}"
  }

  # Neuer Name = neue Security Group. Zuerst die neue anlegen und der Instanz zuweisen, dann die alte loeschen
  # (eine Security Group, die noch an einer Instanz haengt, kann AWS nicht loeschen).
  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_instance" "tictactest" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.tictactest.key_name
  vpc_security_group_ids = [aws_security_group.tictactest.id]
  iam_instance_profile   = data.aws_iam_instance_profile.lab.name

  # Loeschschutz: AWS lehnt Terminate ab (auch tofu destroy), solange er eingeschaltet ist
  disable_api_termination = var.termination_protection

  # Richtet die Instanz beim ersten Start ein (Java, ttyd, nginx, Dienst, config.js). Enthaelt KEINE App-Version,
  # darum muss die Instanz fuer einen neuen Release nicht neu erstellt werden.
  user_data = templatefile("${path.module}/setup.sh", {
    ttyd_version = var.ttyd_version
    ttyd_sha256  = var.ttyd_sha256
    repo         = var.repo
    environment  = var.environment
  })
  # user_data laeuft nur beim allerersten Start. Aendert sich die Einrichtung, wird darum eine neue Instanz
  # erstellt (die Elastic IP bleibt). Danach muss die App neu deployt werden (siehe docs/deployment.md).
  user_data_replace_on_change = true

  tags = {
    Name = "tictactest-${var.environment}"
  }

  # Der Schluessel wird nur beim ersten Start eingetragen. Das Umbenennen des Key-Pairs (tictactest ->
  # tictactest-staging) soll die laufende staging-Instanz nicht ersetzen (siehe docs/environments.md).
  lifecycle {
    ignore_changes = [key_name]
  }
}

# Feste oeffentliche IP: bleibt gleich, auch wenn das Learner Lab die Instanz stoppt und wieder startet
resource "aws_eip" "tictactest" {
  instance = aws_instance.tictactest.id
  domain   = "vpc"

  tags = {
    Name = "tictactest-${var.environment}"
  }
}
