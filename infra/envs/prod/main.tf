# Umgebung prod: eigener Ordner = eigener State (terraform.tfstate hier, nicht im Repository).
# Ein "tofu destroy" in diesem Ordner beruehrt nur prod.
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
      Environment = "prod"
    }
  }
}

module "tictactest" {
  source = "../../modules/tictactest"

  environment     = "prod"
  public_key_path = "~/.ssh/tictactest-prod.pub" # eigener Schluessel: wer den staging-Schluessel hat, kommt nicht auf prod

  # Unterschiede zu staging (Umgebungsmatrix in docs/environments.md)
  ssh_cidrs              = [] # kein SSH von aussen, Fehlersuche nur ueber SSM
  termination_protection = true
}
