resource "aws_iam_role" "github_actions_ansible" {
  name = "github-actions-ansible"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:Perry2004@69716263/cloud-infra@1069989615:ref:refs/heads/main"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "ansible_lightsail" {
  name = "lightsail-ssh-access"
  role = aws_iam_role.github_actions_ansible.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [for project, instance in {
      llm-proxy = "llm-proxy-usw2dev-1gb"
      st-llm    = "st-llm-usw2dev"
      } : {
      Effect   = "Allow"
      Action   = "lightsail:GetInstanceAccessDetails"
      Resource = "arn:aws:lightsail:us-west-2:${data.aws_caller_identity.current.account_id}:Instance/*"
      Condition = {
        StringEquals = {
          "aws:ResourceTag/Project" = project
          "aws:ResourceTag/Env"     = "usw2dev"
          "aws:ResourceTag/Name"    = instance
        }
      }
    }]
  })
}
