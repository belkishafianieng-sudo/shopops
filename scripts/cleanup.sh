#!/bin/bash
# Protocole FinOps obligatoire avant de fermer chaque séance du Learner Lab
export AWS_PAGER=""

echo "== 1. Suppression des Services LoadBalancer (AWS supprime les load balancers)"
kubectl delete svc --all -n retail

echo "== 2. Suppression de la supervision (les erreurs sont normales si non installée)"
helm uninstall monitoring -n monitoring
kubectl delete pvc --all -n monitoring

echo "== 3. Attente de 90 s (load balancers et disques)"
sleep 90

echo "== 4. Terraform destroy"
cd "$HOME/shopops/terraform" || exit 1
terraform destroy -auto-approve -var="my_ip=0.0.0.0/32"

echo "== 5. Vérification : toutes les listes ci-dessous doivent être VIDES"
aws eks list-clusters --query "clusters"
aws ec2 describe-instances --filters Name=instance-state-name,Values=running,pending --query "Reservations[].Instances[].InstanceId"
aws elbv2 describe-load-balancers --query "LoadBalancers[].LoadBalancerArn"
aws elb describe-load-balancers --query "LoadBalancerDescriptions[].LoadBalancerName"
aws ec2 describe-volumes --filters Name=status,Values=available --query "Volumes[].VolumeId"
aws ec2 describe-nat-gateways --filter Name=state,Values=available --query "NatGateways[].NatGatewayId"