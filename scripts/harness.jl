#!/usr/bin/env julia
"""
scripts/harness.jl
Print the EFT-ARPES-bench status table for the whole benchmark database.

This script does NOT run any DFT calculation — it only loads benchmark TOML
files and prints a digest of (a) the experimental gap + ARPES VBW that any
EFT extension must hit, and (b) what conventional methods (LDA, HSE06,
PBE0, GW) already produce.

Usage:
    julia --project=. scripts/harness.jl
    julia --project=. scripts/harness.jl --detail        # per-material breakdown
    julia --project=. scripts/harness.jl --detail si     # one material only
    julia --project=. scripts/harness.jl --keys          # list available keys
    julia --project=. scripts/harness.jl --dry-run

Override the data directory (e.g. for a fork with custom benchmarks):
    EFT_ARPES_BENCH_DATA=/path/to/data julia --project=. scripts/harness.jl
"""

if "--dry-run" in ARGS
    println("[dry-run] scripts/harness.jl")
    println("  Loads: data/*.toml (or \$EFT_ARPES_BENCH_DATA)")
    println("  Prints: gap + ARPES VBW status table for the EFT-ARPES-bench database.")
    exit(0)
end

using Pkg
Pkg.activate(joinpath(@__DIR__, ".."); io=devnull)

using EFTArpesBench

const DATA_DIR = get(ENV, "EFT_ARPES_BENCH_DATA", EFTArpesBench.data_dir())

if "--keys" in ARGS
    for k in list_benchmark_keys(dir=DATA_DIR)
        println(k)
    end
    exit(0)
end

mats = load_all_benchmarks(dir=DATA_DIR)

println()
println("┌─────────────────────────────────────────────────────────────────────────────┐")
println("│  EFT-ARPES-bench  —  benchmark harness                                       │")
println("│                                                                              │")
println("│  The frozen-core EFT (eft-psp repo) explains ARPES band narrowing in metals. │")
println("│  Goal: extend it to semiconductors / insulators so it ALSO opens the band    │")
println("│  gap WITHOUT destroying the bandwidth agreement.                             │")
println("│                                                                              │")
println("│  Per-material reference values (the EFT extension must beat or match each):  │")
println("│    • LDA      — the baseline; size of the 'gap problem' to solve             │")
println("│    • HSE06    — empirical screened hybrid (25% short-range exact exchange)   │")
println("│    • PBE0     — global hybrid (25% full-range exact exchange)                │")
println("│    • GW       — many-body diagrammatic standard                              │")
println("│    • expt     — experimental gap + ARPES VBW (the ground truth)              │")
println("│                                                                              │")
println("│  IMPORTANT: HSE06 buys the gap by *stretching* the bands — the VBW table     │")
println("│  below shows HSE06 OVERSHOOTS sp-VBW by 0.8–2.6 eV. The dynamical core-      │")
println("│  screening EFT *narrows* bands, so the two terms cancel in the right         │")
println("│  direction. Hitting both gap AND VBW within tolerance is the headline test.  │")
println("│                                                                              │")
println("│  See README.md for usage and docs/PHYSICS.md for the underlying argument.    │")
println("└─────────────────────────────────────────────────────────────────────────────┘")

print_benchmark_table(mats)

if "--detail" in ARGS
    pos = findfirst(==("--detail"), ARGS)
    target_keys = ARGS[pos+1:end]
    if isempty(target_keys)
        target_keys = list_benchmark_keys(dir=DATA_DIR)
    end
    for k in target_keys
        try
            print_benchmark_detail(load_benchmark(String(k); dir=DATA_DIR))
        catch e
            @warn "Could not show detail for $k" exception=e
        end
    end
end

println()
println("Suggested next-step research workflow")
println("─" ^ 80)
println("  1. Pick the easiest target first (Si: gap problem 0.5 → 1.17 eV).")
println("  2. Implement the EFT extension in your DFT driver of choice")
println("     (DFTK in eft-psp, ABINIT, Quantum ESPRESSO, …).")
println("  3. Save your result as a JLD2 file with at least one of the")
println("     keys: indirect_gap_eV, direct_gap_eV, valence_bandwidth_eV.")
println("  4. Validate: julia --project=. scripts/validate.jl <key> <result.jld2>")
println("─" ^ 80)
println()
