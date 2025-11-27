#!/bin/bash

#=======================================
# Destroy the VM HPC Cluster.
# ======================================

# 1. Destroy (stop) and Undefine (Remove) all VMs from the system
for vm in $(sudo virsh list --all --name); do
    sudo virsh destroy $vm 2>/dev/null
    sudo virsh undefine $vm --remove-all-storage --nvram 2>/dev/null
done
echo "All VMs are destroyed."


# 2. Stop and remove the virtual network
echo "Available virtual networks:"
virsh net-list --all --name # List all available virtual network
read -p "Enter the network name to destroy: " NET_NAME # Get network name to destroy
# 2.1. Stop the selected network
sudo virsh net-destroy "$NET_NAME" 2>/dev/null
# 2.2. Remove the selected network
sudo virsh net-undefine "$NET_NAME" 2>/dev/null
echo "Network '$NET_NAME' destroyed."
