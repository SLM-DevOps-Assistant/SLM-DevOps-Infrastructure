terraform {
  required_version = ">= 1.10.0"

  # Remote state stored in S3 with native lockfile locking (no DynamoDB needed).
  # Bucket, key, and region are passed via -backend-config in CI (or backend.hcl locally).
  backend "s3" {
    key          = "slm-devops/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.70"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.33"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
  }
}
