#!/bin/bash

#===============================================
#Stop and remove the selected network
#===============================================

# 1. Stop and remove the selected virtual network
echo "Available virtual networks:"
virsh net-list --all --name # List all available virtual network
read -p "Enter the network name to destroy: " NET_NAME # Get network name to destroy

# 2.1. Stop the selected network
sudo virsh net-destroy "$NET_NAME" 2>/dev/null
# 2.2. Remove the selected network
sudo virsh net-undefine "$NET_NAME" 2>/dev/null

echo "Network '$NET_NAME' destroyed."
