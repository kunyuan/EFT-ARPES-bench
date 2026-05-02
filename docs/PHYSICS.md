# Why both gap and bandwidth — the physical argument

Most electronic-structure benchmarks report only the **gap**, because that
is the easiest single number to reproduce from a calculation. This package
deliberately tracks both the gap *and* the ARPES valence-band width (VBW)
because the two quantities together discriminate physical mechanisms in a
way that the gap alone cannot.

## The core observation

Hybrid functionals like **HSE06** open the gap by mixing in 25 % of the
Hartree–Fock exchange energy. That fixes the gap roughly correctly across
sp-bonded semiconductors, which is why HSE06 has become a workhorse. But
the *same* exchange admixture also stretches the valence band — it pushes
the bottom of the valence band away from the Fermi level. The effect on
ARPES is direct and measurable.

Skone–Govoni–Galli (PRB **89**, 195112, 2014, Table VII) tabulated the bare
HSE06 valence-band widths across the standard semiconductor set. Combined
with the experimental ARPES bandwidths in this database, the pattern looks
like this:

| material | LDA VBW | HSE06 VBW | expt | ΔVBW_HSE = expt − HSE |
|----------|---------|-----------|------|-----------------------|
| Si       | 11.97   | 13.30     | 12.5 | −0.80   (HSE OVERSHOOTS) |
| Ge       | 12.84   | 14.10     | 12.6 | −1.50   (HSE OVERSHOOTS by 1.5 eV!) |
| C        | 21.40   | 23.60     | 21.0 | −2.60   (HSE OVERSHOOTS by 2.6 eV) |
| MgO      |  4.55   |  4.90     |  6.5 | +1.60   (HSE UNDERSHOOTS) |

So **HSE buys the gap by stretching the bands**: for sp semiconductors it
opens the gap correctly *but pushes the valence-band bottom ~1 eV too
deep* relative to ARPES. For ionic MgO it goes the other way — HSE
underestimates the valence-band width.

This is exactly the *opposite* of what the existing frozen-core EFT does
in the metals it has been validated on (Li, Na, K, Mg, Al, Si, Ca). There
the dynamical core-screening self-energy gives a coherent
quasiparticle renormalisation

```
ε_QP = ε_F + (ε_KS − ε_F) / (1 + Δ(nk))
```

with Δ > 0, which **narrows** the bands toward εF without touching the
Fermi level.

## What this means for the EFT extension

The PRL outlook (`prl_main_content.tex` lines ~540–547 in the eft-psp repo)
hypothesises that for semiconductors and insulators, the tree-level action
retains an unscreened long-range Coulomb component. Keeping it gives a
KS Hamiltonian of hybrid-functional form **from first principles**, with
no tunable mixing fraction.

The clean physical picture this benchmark is set up to test is therefore:

1. The new tree-level term (the unscreened long-range Coulomb / hybrid-form
   piece) **opens the gap**, like HSE does — and overshoots the VBW in the
   same direction.
2. The frequency-dependent core-screening term (the existing repo's
   coherent-QP correction) **narrows the bands**, partially cancelling the
   HSE-style overshoot.

If that cancellation lands within the per-material 0.3 eV gap tolerance
*and* the 1.0 eV VBW tolerance simultaneously, the EFT becomes the only
first-principles method on this benchmark that gets both right at the same
time. **That is the headline test.** It is much harder than getting either
quantity alone, and a method that hits one but misses the other is
diagnostic.

## Why these thirteen materials in particular

The benchmark spans the full gap range from semimetal-LDA (Ge) to
wide-gap insulator (Ar, LiF) and five structure types (zincblende /
wurtzite / fluorite / rocksalt / fcc). Together they span 4 orders of
magnitude in the LDA gap problem and stress every aspect the EFT
extension must handle.

### Group A — semiconductors (8 materials, the original set)

| Material | Why it is in the set |
|----------|---------------------|
| **Si**   | Already computed in the parent eft-psp repo; baseline for the extension |
| **Ge**   | LDA gives a *negative* gap — only methods that actually open the gap (not just renormalise it) pass |
| **C** (diamond) | Pure 2sp³ valence, largest VBW (~23 eV) — clean test of bandwidth preservation |
| **GaAs** | Direct-gap III-V, Ga 3d as semicore — clean test of d-electron form factors in the EFT |
| **AlAs** | Indirect counterpart to GaAs, no semicore-d complications — isolates the gap mechanism |
| **GaN**  | Wide-gap III-V (3.5 eV), shallower Ga 3d → tougher d-channel test |
| **ZnO**  | LDA gap 0.7 eV vs experiment 3.44 eV; even G₀W₀ undershoots (~2.4 eV); the prize benchmark |
| **MgO**  | Wide-gap ionic insulator, no d-electrons; gap correction needed is the largest (~3 eV) on a clean sp valence |

### Group B — simple insulators (5 materials, extended set)

| Material | Why it is in the set |
|----------|---------------------|
| **LiF**  | Quintessential alkali-halide. Largest sp gap (14.2 eV). Where HSE06 famously *fails* (gap 11.5 vs 14.2) but PBE0 succeeds — a perfect test of "what kind of hybrid does the EFT produce?" |
| **NaCl** | Mid-gap (8.97 eV) alkali-halide; cleanest with light atoms. Same Na 3s valence chemistry as the existing eft-psp sodium data. |
| **LiCl** | Cross-comparison: same Li 1s core (matches eft-psp lithium) but Cl 3p valence instead of F 2p. Tests anion universality. |
| **CaF₂** | Different structure (fluorite). Same Ca [Ar] core as the existing eft-psp calcium data — tests structural universality holding the core fixed. |
| **Ar**   | Ultimate stress test. fcc rare-gas crystal, no covalent bonding, no Madelung. Largest LDA gap problem (5.5 eV). HSE06 fails by 3.8 eV here (worst error in benchmark) but DD-PBEH is essentially exact at 14.31 eV. If the EFT works on Ar, the long-range exact-exchange story is proved. |

### Headline tests

If the EFT extension can hit Si, GaAs, AlAs, MgO, NaCl, LiCl within
tolerance, the "unscreened Coulomb tree-level term gives hybrid-form KS"
claim is supported on the bulk of typical insulators. Hitting Ge, ZnO,
LiF and Ar would be results of independent significance — those are
exactly the cases where popular methods (HSE06 in particular) fall over.

## Practical caveats baked into the database

- **Wurtzite positions** (`gan.toml`, `zno.toml`) use the standard P6₃mc
  Wyckoff 2b convention with internal parameter `u`. When wiring up a
  `run_ks.jl` for these, double-check the basis chosen is consistent with
  your DFT driver's internal coordinate convention.
- **GaAs / GaN / ZnO require Ga (or Zn) 3d in valence.** Putting d in the
  core gives qualitatively wrong band structure (negative gap, wrong VBM
  ordering). The `[psp]` section flags this in `notes`.
- **All experimental numbers are zero-temperature / zero-point-corrected
  where possible** to match `ref.lda` / `ref.gw` conventions. Where the
  source quotes a finite-T value (e.g. ZnO 4 K), `temperature_K` is set.
- **VBW = upper valence-band complex width** (the broad sp- or p-derived
  band reachable in ARPES). Deep semicore states (Ga 3d, Zn 3d, O 2s)
  are tabulated separately in `points_eV` but **not** counted in VBW.
- **`[ref.eft_repo]`** is filled only for Si, since that is the only
  semiconductor the parent eft-psp repo has actually run with the EFT.
  When new EFT-extension results land they should be pushed back into the
  corresponding TOML so the harness stays a record of progress.
