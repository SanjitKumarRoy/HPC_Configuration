#!/bin/bash

#=================================================
# Destroy (stop) and Undefine (Remove) all VMs
# from the system.
# ================================================

for vm in $(sudo virsh list --all --name); do
    sudo virsh destroy $vm 2>/dev/null
    sudo virsh undefine $vm --remove-all-storage --nvram 2>/dev/null
done

