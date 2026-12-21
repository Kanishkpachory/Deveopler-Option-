#!/bin/bash
# Same 8 parameters as the original SUASecLab script.
# The CMS runs as a container on K3s, all other machines stay VMs.
set -e
set -o pipefail
if [ $# -le 7 ]; then
    cat << EOF
Parameters:
1.Main directory
2. Running number
3.VNC port (kali)
4.VNC port (cloud)
5.VNC port (cms, not used by the container)
6.VNC port (devbox)
7. VNC password
8.Shared directory (kali)
EOF
    exit 0
fi
project_dir="$(cd "$(dirname "$0")" && pwd)"

vm_dir="${SUASECLAB_VM_DIR:-$HOME/suaseclab/virtual-machines}"
work_dir="${G03_WORK_DIR:-$HOME/suaseclab/g03-vm-build}"
script="build-individual-hacking-machines.sh"
number="$2"

if [[ "$1" != /* ]]; then
    echo "ERROR main directory must be absolute path" >&2
    exit 1
fi
if [[ ! "$number" =~ ^[0-9]{2}$ ]]; then
    echo "ERROR: running number must have two digits for example 10,11" >&2
    exit 1
fi
if [ ! -f "$vm_dir/$script" ]; then
    echo "ERROR :$script not found in $vm_dir" >&2
    exit 1
fi
for tool in packer virsh qemu-img; do
    command -v "$tool" >/dev/null 2>&1 || { echo "ERROR: $tool not found" >&2; exit 1; }
done

# work on copy,original repo is never changed
mkdir -p "$work_dir"
cp -r "$vm_dir"/* "$work_dir"/
sed -i \
    -e '/^packer build suasploitable-cms.pkr.hcl$/d' \
    -e '/^cat > \$CMS_DIR\/vm.xml/,/^EOF$/d' \
    -e '/^cd \$CMS_DIR$/,/^cd \$CUR_DIR$/d' \
    "$work_dir/$script"
if grep -qE 'packer build suasploitable-cms|CMS_DIR/vm.xml|^cd \$CMS_DIR|-cms$' "$work_dir/$script"; then
    echo "ERROR : CMS vm step are still in the script" >&2
    exit 1
fi
echo "Deploying CMS container for student $number"
"$project_dir/build-and-deploy.sh" --k8s "cms-student-$number"

echo "Building the other machines"
cd "$work_dir"
bash "./$script" "$@"