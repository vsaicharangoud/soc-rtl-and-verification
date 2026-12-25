# Third-Party Dependencies

Large external repositories are **not vendored directly** inside this repository to keep clone sizes small and git history clean.

## CHIPS Alliance — Cores-VeeR-EL2 (RV32IMC)

Used as the processor core inside [`packet-buffering-soc/`](../packet-buffering-soc/).

- **Upstream Repository:** `https://github.com/chipsalliance/Cores-VeeR-EL2.git`
- **Pinned Commit (from Honours workspace):** `bd45393974fd3354b627543cb122747f474f7f1e`

### Setup (after installing Git)

Option A — Add as a Git submodule:
```bash
git submodule add https://github.com/chipsalliance/Cores-VeeR-EL2.git third_party/Cores-VeeR-EL2
cd third_party/Cores-VeeR-EL2
git checkout bd45393974fd3354b627543cb122747f474f7f1e
```

Option B — Standalone clone (matching original local SoC path):
```bash
git clone https://github.com/chipsalliance/Cores-VeeR-EL2.git packet-buffering-soc/rtl/RISC-V-VeeR-EL2
cd packet-buffering-soc/rtl/RISC-V-VeeR-EL2
git checkout bd45393974fd3354b627543cb122747f474f7f1e
```
