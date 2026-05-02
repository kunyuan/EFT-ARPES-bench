# EFT-ARPES-bench

[![CI](https://github.com/kunyuan/EFT-ARPES-bench/actions/workflows/CI.yml/badge.svg)](https://github.com/kunyuan/EFT-ARPES-bench/actions/workflows/CI.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

A reference benchmark database — and a tiny Julia harness around it — for
testing electronic-structure methods on the *band gap problem* and on
*ARPES valence bandwidths* simultaneously.

The database covers 13 representative materials, from semimetallic LDA-Ge to
wide-gap insulator Ar, and for each one ships:

- **experimental** band gap (and direct-vs-indirect breakdown)
- **experimental** ARPES valence-band width (often the more sensitive test)
- **literature reference** values from LDA, HSE06, PBE0, and GW
- **per-material tolerances** for an automated pass/fail validator

The package was extracted from the [eft-psp](../eft-psp) repository, where the
frozen-core EFT dual-fermion pseudopotential framework already explains
ARPES *band narrowing* in seven simple metals. The motivating question is
whether the same EFT, when its tree-level long-range Coulomb piece is kept,
can also open the gap of semiconductors and insulators **without** destroying
that bandwidth agreement. This harness exists to make that question
quantitative.

The same database, however, is useful for any electronic-structure method
that wants a small, well-cited, pass/fail-style benchmark on both gaps and
ARPES bandwidths in one go. Nothing here is EFT-specific.

---

## What's in the box

```
EFT-ARPES-bench/
├── README.md                  ← you are here
├── LICENSE                    ← MIT
├── Project.toml               ← Julia package definition (TOML, JLD2)
├── data/                      ← 13 benchmark TOML files
│   ├── alas.toml      AlAs zincblende        (III-V indirect, no semicore d)
│   ├── ar.toml        Ar   fcc rare-gas      (largest LDA gap problem)
│   ├── c_diamond.toml C    diamond           (sp³, [He] core, wide gap)
│   ├── caf2.toml      CaF₂ fluorite          (ionic, [Ar]-core Ca)
│   ├── gaas.toml      GaAs zincblende        (III-V direct, Ga 3d in valence)
│   ├── gan.toml       GaN  wurtzite          (wide-gap III-V)
│   ├── ge.toml        Ge   diamond           (LDA semimetal, FR effects)
│   ├── licl.toml      LiCl rocksalt          (mid-gap alkali halide)
│   ├── lif.toml       LiF  rocksalt          (largest sp gap, where HSE fails)
│   ├── mgo.toml       MgO  rocksalt          (wide-gap ionic, no d-electrons)
│   ├── nacl.toml      NaCl rocksalt          (mid-gap alkali halide)
│   ├── si.toml        Si   diamond           (gold-standard semiconductor)
│   └── zno.toml       ZnO  wurtzite          (the prize benchmark)
├── src/
│   └── EFTArpesBench.jl       ← the module (loader, validator, printers)
├── scripts/
│   ├── harness.jl             ← `julia --project=. scripts/harness.jl`
│   └── validate.jl            ← validate one *_qp_data.jld2 result file
├── docs/
│   ├── PHYSICS.md             ← why both gap AND VBW have to land at once
│   └── PROVENANCE.md          ← line-by-line literature attribution
└── test/
    └── runtests.jl            ← smoke test: loads everything, validates API
```

---

## Quick start

```bash
# One-time: pull dependencies (TOML, Printf, JLD2 — all small)
julia --project=. -e 'using Pkg; Pkg.instantiate()'

# Print the headline status table
julia --project=. scripts/harness.jl

# Per-material breakdown (citations, k-points, targets)
julia --project=. scripts/harness.jl --detail

# Just one material
julia --project=. scripts/harness.jl --detail si

# Run the test suite
julia --project=. -e 'using Pkg; Pkg.test()'
```

Programmatic use:

```julia
using EFTArpesBench

mats = load_all_benchmarks()              # Vector{Material}
si   = load_benchmark("si")               # one material
print_benchmark_table(mats)
print_benchmark_detail(si)

# Validate a result you computed yourself
result = Dict("indirect_gap_eV" => 1.10, "valence_bandwidth_eV" => 12.4)
report = validate_result(si, result)
print_validation(si, report)
```

The validator pass/fail uses the per-material tolerances stored under each
TOML's `[targets]` section (default ±0.30 eV for the gap, ±1.0 eV for the
valence bandwidth, with tightened tolerances on individual materials).

---

## TOML schema

Each `data/*.toml` file follows the same skeleton:

| Section | Content |
|---------|---------|
| `[id]`        | element(s), `Z_nuc`, `Z_val`, frozen-core specification |
| `[structure]` | Bravais type + lattice constants + atomic basis (in fractional coordinates) |
| `[psp]`       | Suggested pseudopotential family + `Zion` (with notes on d-electron placement) |
| `[expt.gap]`  | Experimental indirect / direct gap, `T_meas`, citation |
| `[expt.arpes]`| Valence bandwidth + per-high-symmetry-point binding energies, citation |
| `[ref.lda]`   | Literature LDA values — the size of the gap problem |
| `[ref.hse06]` | Literature HSE06 (25% short-range exact exchange, ω = 0.11 bohr⁻¹) |
| `[ref.pbe0]`  | Literature PBE0 (25% full-range exact exchange) |
| `[ref.gw]`    | Literature G₀W₀ values |
| `[ref.eft_repo]` *(Si only)* | What the existing frozen-core EFT already produces |
| `[targets]`   | `gap_tolerance_eV`, `vbw_tolerance_eV`, `must_open_gap`, `must_keep_vbw` |

`[ref.hse06]` and `[ref.pbe0]` blocks may also carry `G0W0_HSE_VBW_eV` /
`G0W0_PBE0_VBW_eV` extras (from Gant–Wing–Neaton, *Phys. Rev. Materials* 6,
104606 (2022) Table IV) for materials where bare-hybrid VBW is missing in
the literature.

---

## Why both gap *and* bandwidth

Most benchmarks in the literature report only the gap. The whole point of
this database is that **the gap and the valence bandwidth are not
independent constraints** — a hybrid functional like HSE06 buys an open gap
by stretching the valence band downward (ARPES sees the bottom of the
valence band ~0.8–2.6 eV too deep on Si, Ge, C). The dynamical core-screening
EFT goes the other way: it narrows the bands. Hitting both within tolerance
*at the same time* is much harder than hitting either alone, and it is
exactly the test that distinguishes a microscopically sound first-principles
mechanism from a fitted-fraction hybrid.

See [`docs/PHYSICS.md`](docs/PHYSICS.md) for the full argument and the
material-by-material delta tables.

---

## Provenance

Every experimental gap, ARPES bandwidth, and literature reference value was
cross-checked against either Bohrium LKM (chain-backed paper evidence) or a
web-searched original publication. Specific corrections applied while
building this database — including which "common" values turned out to come
from theory rather than measurement, and which conventions (SR vs FR, ZPR,
T_meas) had to be normalised — are recorded line-by-line in
[`docs/PROVENANCE.md`](docs/PROVENANCE.md).

When a TOML carries a "single canonical value" plus a noted alternative
(Ge LDA SR vs FR; ZnO LDA across PSPs; MgO GW across implementations), any
result computed against this benchmark should be compared against the
**range**, not just the headline number.

---

## Validating your own runs

The harness is DFT-driver-agnostic: feed it any JLD2 file with at least
one of the keys `indirect_gap_eV`, `direct_gap_eV`, or
`valence_bandwidth_eV` (in eV) and the validator will check it against the
benchmark's tolerances:

```bash
# Validate a single result
julia --project=. scripts/validate.jl si /path/to/result.jld2

# Translate non-canonical field names
julia --project=. scripts/validate.jl si /path/to/result.jld2 \
      --field-map gap_qp=indirect_gap_eV,vbw_qp=valence_bandwidth_eV

# Bulk validate every benchmark from a results tree
julia --project=. scripts/validate.jl --all --results-root /path/to/runs
```

By default, `--field-map` already understands the layout produced by the
`freq_correction.jl` scripts in [eft-psp](../eft-psp).

---

## Citing

If this benchmark is useful to you, please cite the upstream eft-psp PRL /
PRB manuscripts (in preparation) together with the original sources for the
experimental and reference numbers — they are listed per material in the
TOML `ref` fields and consolidated in [`docs/PROVENANCE.md`](docs/PROVENANCE.md).

---

## License

MIT — see [`LICENSE`](LICENSE).
