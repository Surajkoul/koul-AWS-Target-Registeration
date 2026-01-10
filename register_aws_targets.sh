#!/bin/bash

set -euo pipefail

# --- Export respective proxy ----
export http_proxy=http://proxy.example.com:80
export https_proxy=http://poxy.example.com:80
export NO_PROXY=169.254.169.254

# --- Prompt user for inputs ----
read -p "Enter AWS Region 👉: " AWS_REGION
read -p "Enter Target Group ARN 👉: " TARGET_GROUP_ARN
read -p "Enter comma-seperated DNS names (e.g. one.ebiz.verizon.com,two.ebiz.verizon.com) 👉: " DNS_LIST
read -p "Enter comma-seperated Ports (e.g. 6201,6202) 👉: " PORT_LIST

# Convert comma-seperated strings into arrays
IFS=',' read -r -a DNS_ARRAY <<< "$DNS_LIST" # IFS is Internal Field Separator, here reads input into variables, -r prevents backlash escaping, -a DNS_ARRAY -> tells read to store the split values into an array named DNS_ARRAY, and DNS_LIST feeds the ontent as input to read
IFS=',' read -r -a PORT_ARRAY <<< "$PORT_LIST"

echo "Using AWS Region: $AWS_REGION"
echo "Target Group ARN: $TARGET_GROUP_ARN"
echo "DNS Names: ${DNS_ARRAY[@]}"
echo "Ports: ${PORT_ARRAY[@]}"

# --- Loop through DNS names and ports ---
for DNS_NAME in "${DNS_ARRAY[@]}"; do
		echo "Resolving IP(s) for DNS: $DNS_NAME"
		IPS=$(dig +short A "$DNS_NAME" | egrep '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$')
		
		if [[ -z "$IPS" ]]; then
				echo ❌ Failed to resolve IPs for $DNS_NAME
				continue
		fi
		echo "Resolved IP(s): $IPS"
		
		for PRIVATE_IP in $IPS; do
				echo "Fetching EC2 Instance ID for IP: $PRIVATE_IP"
				INSTANCE_ID=$(aws ec2 describe-instances \
						--filters "Name=private-ip-address,Values=$PRIVATE_IP" \
						--query "Reservations[].Instances[].InstanceId" \
						--output text \
						--region "$AWS_REGION")
						
				if [[ -z "$INSTANCE_ID" ]]; then
						echo "X No instance found for IP $PRIVATE_IP"
						continue
						
				fi
				echo "Found Instance ID: $INSTANCE_ID"
				
				
				#Register for each port
				for PORT in "${PORT_ARRAY[@]}"; do
						echo "Registering target $INSTANCE_ID:$PORT in Target Group $TARGET_GROUP_ARN"
						aws elbv2 register-targets \
								--target-group-arn "$TARGET_GROUP_ARN" \
								--targets Id="$INSTANCE_ID",Port="$PORT" \
								--region "$AWS_REGION"
								
						echo "Target $INSTANCE_ID:$PORT registered sucessfully! Please review your Target Group."
				done
		done
done
