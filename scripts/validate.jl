#!/usr/bin/env julia
"""
scripts/validate.jl
Check one EFT-extension result file against an EFT-ARPES-bench material.

Reads a JLD2 result file (any structure produced by your DFT driver) and
checks whether it meets the gap and ARPES-VBW targets in the benchmark TOML.

Usage:
    julia --project=. scripts/validate.jl <material_key> <result.jld2> \
          [--field-map gap_qp=indirect_gap_eV,bw_qp=valence_bandwidth_eV]

    julia --project=. scripts/validate.jl --all --results-root /path/to/runs
        # walks <results-root>/<key>/<key>_*_qp_data.jld2 for every benchmark

The default field map matches the JLD2 layout produced by the eft-psp
freq_correction.jl scripts (`gap_qp` → `indirect_gap_eV`, etc.); pass
`--field-map` to translate other naming conventions.
"""

if "--dry-run" in ARGS
    println("[dry-run] scripts/validate.jl")
    println("  Loads benchmark TOML + a JLD2 result and reports pass/fail.")
    exit(0)
end

using Pkg
Pkg.activate(joinpath(@__DIR__, ".."); io=devnull)

using EFTArpesBench
using JLD2
using Printf

const DATA_DIR = get(ENV, "EFT_ARPES_BENCH_DATA", EFTArpesBench.data_dir())

# ─────────────────────────────────────────────────────────────────────────────
# Field mapping
# ─────────────────────────────────────────────────────────────────────────────

"Maps source-field names (in JLD2) → canonical names expected by validate_result."
const DEFAULT_FIELD_MAP = Dict(
    "gap_qp"               => "indirect_gap_eV",
    "indirect_gap_eV"      => "indirect_gap_eV",
    "direct_gap_eV"        => "direct_gap_eV",
    "valence_bandwidth_eV" => "valence_bandwidth_eV",
    "vbw_qp"               => "valence_bandwidth_eV",
)

function parse_field_map(args)
    fm = copy(DEFAULT_FIELD_MAP)
    for (i, a) in enumerate(args)
        if a == "--field-map" && i < length(args)
            for tok in split(args[i+1], ',')
                k, v = split(tok, '=')
                fm[String(k)] = String(v)
            end
        end
    end
    fm
end

function get_arg(args, flag::String, default=nothing)
    i = findfirst(==(flag), args)
    (i === nothing || i == length(args)) ? default : args[i+1]
end

# ─────────────────────────────────────────────────────────────────────────────
# Loader: JLD2 → canonical Dict
# ─────────────────────────────────────────────────────────────────────────────

"""
    extract_result(jld2_path, field_map) → Dict

Translate fields stored in a JLD2 file into the canonical key names expected
by `validate_result`.
"""
function extract_result(path::AbstractString, field_map::Dict{String,String})
    isfile(path) || error("Result file not found: $path")
    raw = load(path)
    out = Dict{String,Any}()
    for (src, dst) in field_map
        if haskey(raw, src)
            v = raw[src]
            if v isa Number
                out[dst] = Float64(v)
            end
        end
    end
    out
end

# ─────────────────────────────────────────────────────────────────────────────
# Bulk validate: walk a results directory tree
# ─────────────────────────────────────────────────────────────────────────────

"""
    bulk_validate(results_root)

For every benchmark key, look for `<results_root>/<key>/<key>_*_qp_data.jld2`
(or `<results_root>/<key>_*_qp_data.jld2` as a fallback) and validate.
"""
function bulk_validate(results_root::AbstractString)
    mats = load_all_benchmarks(dir=DATA_DIR)
    println()
    println("Bulk validation under: $results_root")
    println("─" ^ 80)
    for m in mats
        candidates = String[]
        for base in (joinpath(results_root, m.key), results_root)
            isdir(base) || continue
            for f in readdir(base)
                if startswith(f, m.key * "_") && endswith(f, "_qp_data.jld2")
                    push!(candidates, joinpath(base, f))
                end
            end
        end
        if isempty(candidates)
            @printf("  %-18s   (no result file found)\n", m.name)
            continue
        end
        for c in candidates
            res = extract_result(c, DEFAULT_FIELD_MAP)
            rep = validate_result(m, res)
            @printf("  %-18s [%s]\n", m.name, basename(c))
            print_validation(m, rep)
        end
    end
    println("─" ^ 80)
end

# ─────────────────────────────────────────────────────────────────────────────
# Main
# ─────────────────────────────────────────────────────────────────────────────

if "--all" in ARGS
    root = get_arg(ARGS, "--results-root", pwd())
    bulk_validate(root)
    exit(0)
end

if length(ARGS) < 2
    println("Usage: julia --project=. scripts/validate.jl <key> <result.jld2> [--field-map …]")
    println("       julia --project=. scripts/validate.jl --all --results-root <dir>")
    exit(1)
end

key  = ARGS[1]
path = ARGS[2]
mat  = load_benchmark(key; dir=DATA_DIR)
fm   = parse_field_map(ARGS)
res  = extract_result(path, fm)

if isempty(res)
    @warn "No recognised fields in result file" path keys_in_file=collect(keys(load(path))) field_map=fm
    exit(2)
end

println()
print_validation(mat, validate_result(mat, res))
println()
