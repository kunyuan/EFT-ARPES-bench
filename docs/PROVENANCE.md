# Provenance and cross-checks

Every benchmark number in `data/*.toml` was cross-checked against either
Bohrium LKM (chain-backed paper evidence) or a web-searched original
publication. This file is the audit log.

## Conventions

- All experimental gaps and bandwidths are reported at the **measurement
  temperature** if the source quotes one, with a `temperature_K` field in
  the TOML; literature reference values (LDA / HSE06 / PBE0 / GW) are at
  T = 0 with no zero-point renormalisation (ZPR) unless explicitly stated.
- "Indirect gap" wins over "direct gap" when both exist (Si, Ge, C, AlAs,
  GaAs has both → indirect convention used).
- VBW = upper valence-band complex width — the broad sp- or p-derived band
  reachable in ARPES. **Deep semicore states (Ga 3d, Zn 3d, O 2s) are
  tabulated separately under `points_eV` but NOT counted in VBW.**
- "SR" = scalar-relativistic (no spin-orbit); "FR" = fully relativistic.
  This matters mainly for Ge, where SR-LDA is a semimetal and FR-LDA opens
  a small gap.

## Correction log

| Material | Field | Original guess | Corrected to | Source of correction |
|----------|-------|----------------|--------------|---------------------|
| Si | ARPES VBW citation | "Wachs 1985 PRB 32, 2326" | Grobman-Eastman PRL 29, 1508 (1972) for the 12.5 eV value; Wachs measured Γ→X dispersion only. Modern HXPS (Bowles et al. 2004 cond-mat/0401133) gives 11.85 ± 0.2 eV — recorded as `modern_VBW_eV` | web (PRB 32 abstract, arXiv cond-mat/0401133 full text) |
| Si | GW indirect gap | 1.24 eV | 1.29 eV (Hybertsen-Louie 1986 PRB 34, 5390 abstract) | web (PRB 34 abstract) |
| Ge | LDA gap | -0.05 eV (single value) | Split into SR-LDA (-0.05, semimetal) and FR-LDA (+0.13 eV with 3d in valence) | LKM `gcn_4231aca613374225` → BerkeleyGW 2022 paper (arXiv 2206.00808); Bachelet-Christensen 1985 PRB 31, 879 for SR convention |
| Ge | GW gap | 0.71 eV | 0.75 eV (HL 1986 with relativistic effects); 0.74 eV (FR-GW BerkeleyGW 2022) | web + LKM |
| C diamond | ARPES VBW | 23.0 eV | **21 ± 1 eV (XPS)** — the 23 eV is theoretical / TB. Ohad et al. 2022 PRM 6, 053802 Table IV cites 21 eV (XPS) as the experimental benchmark. | web (Ohad 2022 PDF) |
| C diamond | gap citation | "Roberts & Walker 1967" | Clark, Dean & Harris 1964 (Proc. R. Soc. A 277, 312, DOI 10.1098/rspa.1964.0025): 5.470 ± 0.005 eV at 295 K, dE/dT → 5.486 eV at 0 K | LKM `gcn_8510793f5fc44d83` → confirmed paper |
| GaAs | direct gap citation | "Sturge 1962" | Sell 1968 (Phys. Rev. 174, 898) gives 1.5202 ± 0.3 meV — the more precise modern value | LKM `gcn_65eaba48b39541b4` |
| GaAs | ARPES VBW | 13.1 eV ✓ | 13.1 (ARPES, Chiang 1980) confirmed; Ley 1974 gives 13.8 (XPS) | Ohad 2022 Table IV |
| AlAs | indirect gap | 2.23 eV ✓ | 2.229 ± 0.001 eV at 4 K (Monemar 1973 PRB 8, 5711) confirmed verbatim | web (PRB 8, 5711 abstract) |
| AlAs | direct gap | 3.13 eV ✓ | 3.13 ± 0.01 eV at 4 K (Monemar 1973) confirmed | web |
| GaN | direct gap | 3.50 eV ✓ | 3.503 +0.005/-0.002 eV at 1.6 K (Monemar 1974 PRB 10, 676, A-exciton + 28 meV binding) | web (PRB 10, 676 abstract; NSM Archive Ioffe) |
| ZnO | direct gap | 3.44 eV ✓ | 3.437 eV at 6 K (Reynolds 1999 PRB 60, 2340); Klingshirn handbook quotes 3.4 eV (rounded). 3.44 acceptable. | web (Klingshirn 2010 Wiley-VCH chapter Table 1.3) |
| ZnO | ARPES VBW | 5.3 eV ✓ | 5.3 eV confirmed verbatim in Klingshirn handbook Table 1.3 | web |
| ZnO | LDA gap | 0.73 eV (single) | Range 0.23–0.85 eV depending on PSP/basis (Klingshirn handbook gives 0.23 for LDA-PP; Usuda 2002 gives 0.73; Shih 2010 ~0.7) | web |
| MgO | direct gap | 7.83 eV ✓ | 7.83 eV after ZPR correction (Ohad 2022 Table III: 8.36 expt, -0.53 ZPR) | web (Ohad 2022) |
| MgO | ARPES VBW | 6.5 eV ✓ | 6.5 eV (XPS) confirmed; Ohad Table IV adds 7.0 eV (XES) as alternative | web |
| MgO | GW gap | 7.69 eV (single) | 7.69 (Shishkin-Kresse 2007 G0W0@PBE) and 8.20 (Schönberger et al. 2002 PRB 66, 245108 G0W0@LDA all-electron) — both legitimate | LKM `gcn_272cff99f0fb4d63` → PRB 66, 245108 |

## Hybrid functional additions

`[ref.hse06]` and `[ref.pbe0]` blocks were added to all 8 original
semiconductors using the modern HSE06 (ω = 0.11 bohr⁻¹) plus the older
HSE03 (ω = 0.15 bohr⁻¹) for cross-check, and PBE0 from the standard
benchmark series.

Per-material highlights:
- **MgO** HSE06 = 6.51 / PBE0 = 7.23 (matches LKM `gcn_0060f5479775469f` verbatim)
- **ZnO** HSE06 = 2.49 (the famous ~1 eV residual error against expt 3.44)
- **Ge**  HSE06 = 0.56 (recovers semiconducting behaviour vs LDA semimetal)
- **GaAs** HSE06 = 1.21 (still under-shoots due to Ga 3d)

Sources:

- Heyd-Peralta-Scuseria-Martin **JCP 123, 174101 (2005)**
- Paier-Marsman **JCP 124, 154709 (2006)**
- Marsman et al. **JPCM 20, 064201 (2008)**
- Fuchs et al. **PRB 76, 115109 (2007)** Table IV (HSE03 column)
- LKM `gcn_0060f5479775469f` (MgO HSE06/PBE0)
- LKM `gcn_a817b58c677b4f23` (Si HSE06 = 1.18, Ge HSE06 = 0.94, PAW)
- Cross-checked against Garza-Scuseria 2016 arXiv:1608.04796 statistics
  (HSE ME = -0.24 eV, PBE0 ME = +0.43 eV → matches per-material trends)

## Hybrid VBW additions

For **Si, Ge, C, MgO, ZnO**: `valence_bandwidth_eV` added to `[ref.hse06]`
from Skone-Govoni-Galli 2014 PRB 89, 195112 Table VII (bare HSE):

- Si 13.3, Ge 14.1, C 23.6, MgO 4.9, ZnO 6.8 eV.

This confirms HSE OVERSHOOTS sp-VBW by ~1 eV (consistent with Paier-Marsman
2008 JPCM abstract: *"for metallic systems the bandwidth and exchange
splitting are seriously overestimated"*).

For **AlAs, GaAs, GaN**: bare HSE VBW not in Skone 2014 — only G₀W₀@HSE
values are tabulated, recorded under `G0W0_HSE_VBW_eV`.

For **all 8** semiconductors: `G0W0_PBE0_VBW_eV` added from Gant-Wing-Neaton
2022 PRM 6, 104606 Table IV. Bare PBE0 VBW data is sparse in the
literature; G₀W₀@PBE0 values are typically within ~0.5 eV of bare PBE0 and
serve as the practical benchmark.

## Five simple-insulator additions

Five insulator TOMLs were added to extend the benchmark to the wide-gap
end of the spectrum (where HSE famously breaks down):

### LiF (rocksalt, 14.20 eV gap, 3.5 eV F 2p VBW)
- Expt gap: Roessler-Walker 1967
- VBW: Himpsel et al. PRL 68, 3611 (1992)
- GW: Wang-Klein PRB 67, 115111 (2003)
- HSE06 11.50 / PBE0 14.7: Skone-Govoni-Galli 2014

### NaCl (rocksalt, 8.97 eV at 77 K, 3.1 ± 0.3 eV VBW)
- Expt gap: Roessler-Walker PR 166, 599 (1968)
- VBW: Pong-Smith PRB 9, 2674 (1974)
- HSE06 6.56, DD-PBEH 8.75: Skone 2014

### LiCl (rocksalt, 9.4 eV gap, 4.0 eV Cl 3p VBW)
- GW gap 9.1 / VBW 3.8: LKM `gcn_a3cf60c783f54579` (Hybertsen-Louie review)
- HSE06 7.80 / DD-PBEH 9.49: Skone 2014

### CaF₂ (fluorite, 11.8 eV indirect / 12.1 eV direct, 3 eV F 2p VBW)
- Expt: Rubloff PRB 5, 662 (1972)
- Berthol et al. arXiv:1302.2571 (2013) for the GW comparison via sister CdF₂
- B3PW = 10.96 eV from Shi-Kotomin 2005 (the only complete CaF₂ hybrid
  calc readily available)

### Ar (fcc, 14.20 eV gap, 1.7 eV Ar 3p VBW)
- Expt gap: Bernstorff-Saile Opt. Comm. 58, 181 (1986)
- VBW: Schwentner PRB 12, 2049 (1975)
- All hybrid + GW values: Fuchs 2007 + Skone 2014 + Lange 2020 (arXiv:2007.03148)

Full source citations for the five insulators:

- **LiF**: Roessler-Walker JOSA 57, 835 (1967); Himpsel PRL 68, 3611 (1992);
  Wang-Klein PRB 67, 115111 (2003)
- **NaCl**: Roessler-Walker PR 166, 599 (1968); Pong-Smith PRB 9, 2674 (1974)
- **LiCl**: LKM `gcn_fb24b4521d464158`, `gcn_a3cf60c783f54579`
- **CaF₂**: Rubloff PRB 5, 662 (1972); Albert-Jouanin-Gout PRB 16, 4619
  (1977); Shi-Kotomin Comput. Mater. Sci. (2005); Berthol et al.
  arXiv:1302.2571 (2013)
- **Ar**: Bernstorff-Saile Opt. Comm. 58, 181 (1986); Schwentner-Skibowski-
  Steinmann PRB 12, 2049 (1975); Lange et al. arXiv:2007.03148 (2020);
  Fuchs et al. PRB 76, 115109 (2007); Skone-Govoni-Galli 2014

## How to compare against this database

The TOML files capture both the canonical "single value" (used for the
harness table) AND alternative literature values where the convention is
genuinely ambiguous (Ge LDA SR vs FR; ZnO LDA across PSPs; MgO GW across
implementations).

When the EFT extension (or any other method) produces a result, compare it
against the **range**, not just the headline number. The validator
tolerances in `[targets]` are deliberately set to swallow minor
convention-related scatter; the discriminating signal is whether you can
hit gap and VBW *simultaneously*.
