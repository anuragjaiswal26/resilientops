resource "aws_ecr_repository" "app" {
  name                 = "resilientops-app" # The repo name — this becomes part of the image's full address
  image_tag_mutability = "MUTABLE"          # Allows re-pushing the same tag (e.g. overwriting :v1) — fine for learning; production often uses IMMUTABLE to prevent accidental overwrites

  image_scanning_configuration {
    scan_on_push = true # Automatically scans images for known security vulnerabilities every time you push
  }

  tags = {
    Project = "resilientops" # For easy filtering later
  }
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url # The full address we'll need to push/pull images
}
