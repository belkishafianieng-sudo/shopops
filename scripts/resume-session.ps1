$ErrorActionPreference = "Continue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$ROOT = "$HOME\shopops"

Write-Host "== 1. Verification des cles AWS" -ForegroundColor Cyan
$ACCOUNT = aws sts get-caller-identity --query Account --output text
if (-not $ACCOUNT) {
    Write-Host "Cles AWS invalides ou expirees. Refais 2.1 et 2.2 puis relance." -ForegroundColor Red
    return
}
$MYIP = (Invoke-RestMethod https://checkip.amazonaws.com).Trim() + "/32"
$K8S = "1.35"
Write-Host "Account: $ACCOUNT | IP: $MYIP | K8S: $K8S"

Write-Host "== 2. Buckets et table de verrou (crees seulement s'ils manquent)" -ForegroundColor Cyan
$BUCKET = "shopops-tfstate-$ACCOUNT"
aws s3api head-bucket --bucket $BUCKET 2>$null
if ($LASTEXITCODE -ne 0) {
    aws s3api create-bucket --bucket $BUCKET --region us-east-1
    aws s3api put-bucket-versioning --bucket $BUCKET --versioning-configuration Status=Enabled
}
aws dynamodb describe-table --table-name shopops-tf-lock --region us-east-1 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    aws dynamodb create-table --table-name shopops-tf-lock --attribute-definitions AttributeName=LockID,AttributeType=S --key-schema AttributeName=LockID,KeyType=HASH --billing-mode PAY_PER_REQUEST --region us-east-1
}
aws s3api head-bucket --bucket "shopops-incidents-$ACCOUNT" 2>$null
if ($LASTEXITCODE -ne 0) {
    aws s3api create-bucket --bucket "shopops-incidents-$ACCOUNT" --region us-east-1
}

Write-Host "== 3. Terraform (15 a 25 minutes, ne ferme pas la fenetre)" -ForegroundColor Cyan
Set-Location "$ROOT\terraform"
terraform init -reconfigure -backend-config="bucket=shopops-tfstate-$ACCOUNT"
terraform apply -auto-approve -var="my_ip=$MYIP" -var="k8s_version=$K8S"
if ($LASTEXITCODE -ne 0) {
    Write-Host "Terraform a echoue. Copie l'erreur et envoie-la moi." -ForegroundColor Red
    Set-Location $ROOT
    return
}

Write-Host "== 4. Connexion au cluster" -ForegroundColor Cyan
Set-Location $ROOT
aws eks update-kubeconfig --name eks-shopops --region us-east-1
kubectl get nodes

Write-Host "== 5. Boutique" -ForegroundColor Cyan
kubectl create namespace retail
kubectl apply -n retail -f k8s/retail-store.yaml
kubectl wait --for=condition=available deployments --all -n retail --timeout=400s
kubectl patch svc ui -n retail --patch-file k8s/ui-lb-patch.yaml

Write-Host "== 6. Probes" -ForegroundColor Cyan
kubectl patch deployment ui -n retail --patch-file k8s/ui-probes-patch.yaml
kubectl rollout status deployment/ui -n retail

Write-Host "== 7. Etat final" -ForegroundColor Cyan
kubectl get pods -n retail
kubectl get svc ui -n retail
Write-Host "Termine. Attends 2 a 3 minutes que EXTERNAL-IP apparaisse, puis continue a 2.12." -ForegroundColor Green
