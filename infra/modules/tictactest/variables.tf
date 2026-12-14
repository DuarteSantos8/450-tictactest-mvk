variable "environment" {
  description = "Name der Umgebung (staging oder prod), steht in allen Namen"
  type        = string
}

variable "ami_id" {
  description = "Amazon Linux 2023 Image. Fest, damit staging und prod dasselbe Betriebssystem haben"
  type        = string
  default     = "ami-0d5270c32e114c291"
}

variable "instance_type" {
  description = "Groesse der EC2-Instanz"
  type        = string
  default     = "t2.micro"
}

variable "public_key_path" {
  description = "Pfad zum oeffentlichen SSH-Schluessel, pro Umgebung ein eigener (der private bleibt lokal)"
  type        = string
}

variable "ssh_cidrs" {
  description = "IP-Bereiche, die per SSH zugreifen duerfen (besser: eigene IP, z.B. 1.2.3.4/32). Leer = Port 22 zu"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "termination_protection" {
  description = "Instanz gegen versehentliches Loeschen schuetzen (prod)"
  type        = bool
  default     = false
}

variable "ttyd_version" {
  description = "Feste ttyd-Version (Web-Konsole)"
  type        = string
  default     = "1.7.7"
}

variable "ttyd_sha256" {
  description = "SHA-256 von ttyd.x86_64 (aus SHA256SUMS vom ttyd-Release)"
  type        = string
  default     = "8a217c968aba172e0dbf3f34447218dc015bc4d5e59bf51db2f2cd12b7be4f55"
}

variable "repo" {
  description = "GitHub-Repository, aus dessen Releases das JAR geladen wird"
  type        = string
  default     = "DuarteSantos8/450-tictactest-mvk"
}
