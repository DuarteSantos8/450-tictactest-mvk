# Umgebung staging: eigener Ordner = eigener State (terraform.tfstate hier, nicht im Repository).
# Ein "tofu destroy" in diesem Ordner beruehrt nur staging.
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Die Zugangsdaten kommen aus ~/.aws/credentials, nicht aus dem Code.
# default_tags: jede Ressource bekommt automatisch die Tags Project und Environment.
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project     = "tictactest"
      Environment = "staging"
    }
  }
}

module "tictactest" {
  source = "../../modules/tictactest"

  environment     = "staging"
  public_key_path = "~/.ssh/tictactest.pub" # bestehender Schluessel, die laufende Instanz wurde damit erstellt
}

# Uebernahme der bestehenden Umgebung (Auftrag 324-2): Die Ressourcen lagen frueher direkt in infra/.
# moved sagt OpenTofu, dass es dieselben Ressourcen unter neuer Adresse sind, statt sie neu zu erstellen.
moved {
  from = aws_key_pair.tictactest
  to   = module.tictactest.aws_key_pair.tictactest
}

moved {
  from = aws_security_group.tictactest
  to   = module.tictactest.aws_security_group.tictactest
}

moved {
  from = aws_instance.tictactest
  to   = module.tictactest.aws_instance.tictactest
}

moved {
  from = aws_eip.tictactest
  to   = module.tictactest.aws_eip.tictactest
}
