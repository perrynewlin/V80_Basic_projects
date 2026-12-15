#!/usr/bin/env bash
# Explicit, volatile load on a Linux V80 host. The build never invokes this.
set -euo pipefail
cd "$(dirname "$0")/.."

xsdb() {
    # XSDB's interactive wrapper can suspend a timed batch command on a TTY.
    timeout 150 scripts/tools.sh xsdb scripts/boot.tcl "$@" </dev/null
}

if [[ ${1:-} == --list ]]; then
    lspci -Dnn -d 10ee:
    xsdb list
    exit
fi
if [[ $# != 2 || ! $1 =~ ^[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.0$ || ! $2 =~ ^[[:alnum:]_-]+$ ]]; then
    echo "Usage: $0 --list  or  $0 DOMAIN:BUS:DEVICE.0 CABLE_SERIAL" >&2
    exit 2
fi
slot=${1%.0}
cable=$2
dev=/sys/bus/pci/devices/$slot
check_pair() {
    for fn in 0 1; do
        if [[ $(cat "$dev.$fn/vendor") != 0x10ee ||
              $(cat "$dev.$fn/device") != "0x50b$((4 + fn))" ]]; then
            echo "Expected V80 management/application pair 10ee:50b4/50b5 at $slot" >&2
            exit 1
        fi
    done
}
check_pair
if [[ -e /sys/module/ami || -L $dev.0/driver || -L $dev.1/driver ]]; then
    echo "Stop card clients and unload AMI or other bound drivers first." >&2
    exit 1
fi
bridge=$(dirname "$(readlink -e "$dev.0")")
rescan="$bridge/pci_bus/${slot%:*}/rescan"
[[ -e $rescan && $(dirname "$(readlink -e "$dev.1")") == "$bridge" ]] ||
    { echo "Cannot identify the upstream PCIe bridge." >&2; exit 1; }

# A legacy AVED installation can auto-bind its old driver on rescan.
# Optionally load a matching, locally built AMR module for this boot.
if [[ -n ${AMI_MODULE:-} ]]; then
    [[ -f $AMI_MODULE && $(modinfo -F name "$AMI_MODULE") == ami &&
       $(modinfo -F version "$AMI_MODULE") == 3.0.0 &&
       $(modinfo -F vermagic "$AMI_MODULE") == "$(uname -r) "* ]] ||
        { echo "Expected an AMI 3.0.0 module for this kernel." >&2; exit 1; }
fi

make verify
xsdb check "$cable"
echo "Resetting V80 $slot on cable $cable. Upstream bridge: $bridge"
sudo -v
trap 'echo "Load interrupted. Check the card before rescanning $bridge. A cold power cycle restores the flash boot." >&2' ERR
for fn in 1 0; do
    echo 1 | sudo tee "$dev.$fn/remove" >/dev/null
done
if [[ -n ${AMI_MODULE:-} ]]; then
    sudo insmod "$AMI_MODULE"
fi
xsdb boot "$cable" "$slot" | tee "build/boot-$(date +%s).log"
sleep 5
for attempt in {1..10}; do
    echo 1 | sudo tee "$rescan" >/dev/null
    if [[ -e $dev.0 && -e $dev.1 ]]; then break; fi
    sleep 1
done
trap - ERR
check_pair
echo "Both PCIe functions returned. Check the four ACT lights."
