data "github_user" "me" {
  username = "" # the authenticated user
}

# ── Environments for publish-datalab.yml (PyPI trusted publishing) ──────────

resource "github_repository_environment" "testpypi" {
  repository  = var.github_repo
  environment = "testpypi"
}

# Real PyPI releases wait for a manual approval.
resource "github_repository_environment" "pypi" {
  repository  = var.github_repo
  environment = "pypi"

  reviewers {
    users = [tonumber(data.github_user.me.id)]
  }
}
