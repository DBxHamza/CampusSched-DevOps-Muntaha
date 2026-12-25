#!/usr/bin/env bash
# Run on your PC after changing networks: opens SSH and the dashboards to your new address only.
set -euo pipefail
cd "$(dirname "$0")/../terraform"
ip=$(curl -fs https://checkip.amazonaws.com | tr -d '\r\n')
sed -i "s|^admin_cidr = .*|admin_cidr = \"$ip/32\"|" terraform.tfvars
terraform apply -auto-approve
