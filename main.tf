terraform {
  required_providers {
    github = {
      source  = "integrations/github"
      version = "~> 6.0"
    }
  }
}

provider "github" {
  owner = "atarnavskiyy-dev"
}

locals {
  repository = "github-terraform-task"
}

variable "github_pat" {
  type      = string
  sensitive = true
}

# Repository collaborator

resource "github_repository_collaborator" "softserve" {
  repository = local.repository
  username   = "softservedata"
  permission = "push"
}

# Develop branch

resource "github_branch" "develop" {
  repository    = local.repository
  branch        = "develop"
  source_branch = "main"

  depends_on = [github_repository_file.pr_template]
}

# Default branch

resource "github_branch_default" "default" {
  repository = local.repository
  branch     = github_branch.develop.branch
}

# CODEOWNERS

resource "github_repository_file" "codeowners" {
  repository          = local.repository
  branch              = "main"
  file                = ".github/CODEOWNERS"
  content             = "* @softservedata\n"
  commit_message      = "Add CODEOWNERS"
  overwrite_on_create = true

  depends_on = [
    github_branch.develop,
    github_repository_collaborator.softserve
  ]
}

# Pull request template

resource "github_repository_file" "pr_template" {
  repository = local.repository
  branch     = "main"
  file       = ".github/pull_request_template.md"

  content = <<-EOT
    ## Describe your changes

    ## Issue ticket number and link

    ## Checklist before requesting a review

    - [ ] I have performed a self-review of my code
    - [ ] If it is a core feature, I have added thorough tests
    - [ ] Do we need to implement analytics?
    - [ ] Will this be part of a product update? If yes, please write one phrase about this update
  EOT

  commit_message      = "Add pull request template"
  overwrite_on_create = true

}

# Main branch protection

resource "github_branch_protection" "main" {
  repository_id  = local.repository
  pattern        = "main"
  enforce_admins = true

  required_pull_request_reviews {
    required_approving_review_count = 0
    require_code_owner_reviews      = true
  }

  depends_on = [
    github_repository_file.codeowners,
    github_repository_file.pr_template
  ]
}

# Develop branch protection

resource "github_branch_protection" "develop" {
  repository_id  = local.repository
  pattern        = "develop"
  enforce_admins = true

  required_pull_request_reviews {
    required_approving_review_count = 2
    require_code_owner_reviews      = false
  }

  depends_on = [
    github_branch_default.default
  ]
}

# Deploy key

resource "github_repository_deploy_key" "deploy" {
  repository = local.repository
  title      = "DEPLOY_KEY"
  key        = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBOBnDcYWCfPeD61Jik5ribhsRBZxG0Ag30bVdzzi5pW github-terraform-task"
  read_only  = true
}

# GitHub Actions PAT secret

resource "github_actions_secret" "pat" {
  repository  = local.repository
  secret_name = "PAT"
  value       = var.github_pat
}

# Discord Webhook

variable "discord_webhook" {
  type      = string
  sensitive = true
}

resource "github_repository_webhook" "discord" {
  repository = local.repository
  active     = true
  events     = ["pull_request"]

  configuration {
    url          = "${trimsuffix(var.discord_webhook, "/")}/github"
    content_type = "json"
    insecure_ssl = false
  }
}
