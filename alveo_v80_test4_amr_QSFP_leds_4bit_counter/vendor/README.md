# AMD source snapshots

The build verifies [SHA256SUMS](SHA256SUMS) before extracting these MIT-licensed Git archives into `build/`.

| Archive | Upstream source | License |
| --- | --- | --- |
| `amc.tar.gz` | [AMR 3.0.0 firmware](https://github.com/Xilinx/amr/tree/ccbd60b8693ab0846a921a7c6f71729effdd1104/fw/AMC) | [AMD MIT](AMR-LICENSE.md) |
| `v80_base.tar.gz` | [V80 base for Vivado 2026.1](https://github.com/Xilinx/amr_vivado_designs/tree/4b7d244758c683ec4c45f357e65511c25cff8f38/alveo_v80/platforms/v80_base) | [AMD MIT](AMR-Vivado-LICENSE) |

Recreate from clean upstream repositories with `git archive --format=tar.gz` at those commits. The AMC archive contains `LICENSE.md fw/AMC`. The hardware archive contains `LICENSE alveo_v80/platforms/v80_base`. Each tar header retains its commit ID.
