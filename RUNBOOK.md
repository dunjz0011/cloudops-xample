# Runbook

## Backend Health Check Fails

1. Check ECS service events.
2. Check CloudWatch logs for the backend task.
3. Confirm ALB target group health reason.
4. Confirm `/health` returns `200` locally in the container.

## Backend Cannot Connect to Database

1. Confirm RDS status is `available`.
2. Confirm ECS task security group is allowed to connect to RDS security group on `5432`.
3. Confirm DB secret exists in Secrets Manager.
4. Confirm ECS task execution role can read the secret.
5. Start an SSM session to the optional bastion if enabled and test DNS resolution.

## Pipeline Fails

1. Open the failed GitHub Actions job.
2. For Terraform failures, run the same command locally from the environment folder.
3. For AWS auth failures, check OIDC role trust policy.
4. For Docker push failures, confirm ECR repository exists and the role has push permissions.

## Emergency Rollback

1. Revert the commit or restore the previous image tag.
2. Trigger the deploy workflow.
3. Watch ECS deployment status until stable.
4. Confirm `/health` and frontend load.

## Rotate DB Secret

1. Generate a new password in Secrets Manager.
2. Apply Terraform if the secret schema changed.
3. Update the database user password through a controlled migration/admin session.
4. Force a new ECS deployment so tasks reload the secret.

## Stop Costs

Destroy staging first, then dev:

```bash
cd infra/environments/staging
terraform destroy
cd ../dev
terraform destroy
```
