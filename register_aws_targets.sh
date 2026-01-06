#!/bin/bash

# Script to register multiple DNS resolved IPs with ports into AWS Target Group

read -p "Enter AWS Target Group ARN: " TARGET_GROUP_ARN
read -p "Enter AWS Region: " REGION

echo "Enter DNS aliases and ports (format: alias:port)."
echo "Type 'done' when finished."

declare -A DNS_PORTS

# Collect multiple alias:port pairs
while true; do
  read -p "Alias:Port > " entry
  if [[ "$entry" == "done" ]]; then
    break
  fi
  alias=$(echo "$entry" | cut -d':' -f1)
  port=$(echo "$entry" | cut -d':' -f2)
  if [[ -z "$alias" || -z "$port" ]]; then
    echo "❌ Invalid format. Use alias:port"
    continue
  fi
  DNS_PORTS["$alias"]=$port
done

# Process each alias:port
for alias in "${!DNS_PORTS[@]}"; do
  port=${DNS_PORTS[$alias]}
  echo "🔍 Resolving $alias..."
  IPS=$(dig +short $alias)

  if [ -z "$IPS" ]; then
    echo "❌ No IPs found for $alias"
    continue
  fi

  echo "✅ Found IPs for $alias:"
  echo "$IPS"

  for IP in $IPS; do
    echo "➡ Registering IP: $IP with port $port"
    aws elbv2 register-targets \
      --target-group-arn "$TARGET_GROUP_ARN" \
      --targets "Id=$IP,Port=$port" \
      --region "$REGION"
  done
done

echo "🎉 Registration complete!"
