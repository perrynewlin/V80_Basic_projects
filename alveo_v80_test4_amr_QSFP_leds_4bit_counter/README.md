# Alveo V80 • 4-bit QSFP LED counter

Four QSFP activity lights count from 0 to 15 in **20 ms steps**. The pattern repeats every **320 ms** without a host timer or QSFP modules.

## Build from a fresh clone

Use Linux with Vivado and Vitis **2026.1** (XCV80 and Cortex-R5 support), Alveo and SMBus licenses, GCC/G++, Make, Git, Tcl, patch, Bubblewrap and pciutils. Set the paths for your installation. The [AMD sources](vendor/) are included.

```bash
git clone https://github.com/perrynewlin/V80_Basic_projects.git
cd V80_Basic_projects/alveo_v80_test4_amr_QSFP_leds_4bit_counter
export AMD_ROOT="$HOME/xilinx/2026.1"
export XILINXD_LICENSE_FILE="/path/to/Alveo.lic:/path/to/SMBus.lic"
make
```

The first build uses one Vivado job and peaked near 12.5 GB here. On a 16 GB PC, close memory-heavy apps first. Keep `build/` so later `make` runs reuse the hardware. `make test` runs just the host tests.

## Load the V80 over JTAG

This resets the card. Stop workloads, connect the V80 USB JTAG cable and start `"$AMD_ROOT/Vivado/bin/hw_server"` in another terminal. Use the PF0 address and cable serial for the **same card**.

If Linux normally loads a legacy AVED driver, run `export AMI_MODULE=/absolute/path/to/ami.ko` first. Use AMI 3.0.0 built for the running kernel. The loader uses it temporarily.

```bash
./scripts/load.sh --list
sudo modprobe -r ami    # only if loaded and unused
./scripts/load.sh 0000:41:00.0 YOUR_CABLE_SERIAL   # replace both values
```

The loader checks the V80 PCIe pair (`10ee:50b4/50b5`), removes both functions, programs **`images/qsfp_counter_boot.pdi`**, then rescans that PCI bus. The lights start with AMC. Cold power cycling restores the flash boot.

## Control the cage lights

The R5 drives active-high LEDs through PMC GPIO bank 1. In [src/qsfp_counter.c](src/qsfp_counter.c), `display(0x5)` lights ACT on cages 0 and 2. The masked write preserves pins outside `0x7777`. Green stays on (`0x2222`) and yellow stays off, regardless of link status.

| Cage, top to bottom | Counter bit | MIO (ACT / green / yellow) | ACT bank bit |
| --- | --- | --- | --- |
| 0 | 0 (LSB) | 34 / 35 / 36 | 8 |
| 1 | 1 | 38 / 39 / 40 | 12 |
| 2 | 2 | 30 / 31 / 32 | 4 |
| 3 | 3 (MSB) | 26 / 27 / 28 | 0 |

## AMR flow

Vivado implements the V80 base. Vitis builds AMR 3.0.0 AMC firmware for its XSA. The R5 task checks the V80 identity, then updates the lights every 20 FreeRTOS ticks at 1 kHz. The boot image skips flash autoload.

The separate PL image is optional. With [AMI 3.0.0 installed](https://xilinx.github.io/amr-docs/docs/3.0.0/getting-started/install-prebuilt.html#step-2-install-ami-software-packages), verify `READY` and the UUID in `images/pair.txt` before loading it. Substitute the PF0 address shown by `ami_tool`.

```bash
sudo modprobe ami
ami_tool overview
cat images/pair.txt
sudo ami_tool pdi_program -d 41:00.0 -i images/v80_base_pl.pdi
```
