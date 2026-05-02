"""
    EFTArpesBench

Benchmark database + harness for testing extensions of the EFT dual-fermion
pseudopotential framework against semiconductor band gaps and ARPES valence
bandwidths.

The package ships 13 materials (8 semiconductors + 5 simple insulators) under
`data/*.toml`, together with experimental and literature reference values
(LDA, HSE06, PBE0, GW). It is independent of any DFT backend — the loader,
validator, and pretty-printers only depend on the Julia stdlib (`TOML`,
`Printf`) plus `JLD2` for reading result files in the validate script.

# Quick start

```julia
using EFTArpesBench

mats = load_all_benchmarks()        # Vector{Material}
si   = load_benchmark("si")         # one material
print_benchmark_table(mats)
print_benchmark_detail(si)

# Validate a result you computed yourself
result = Dict("indirect_gap_eV" => 1.10, "valence_bandwidth_eV" => 12.4)
report = validate_result(si, result)
print_validation(si, report)
```

See `README.md` for the full description and `docs/PROVENANCE.md` for the
literature attribution of every data point.
"""
module EFTArpesBench

using TOML
using Printf

export Material, GapData, ArpesData, RefValues, Targets,
       data_dir, list_benchmark_keys, load_benchmark, load_all_benchmarks,
       print_benchmark_table, print_benchmark_detail,
       validate_result, print_validation

# ════════════════════════════════════════════════════════════════════════════
# Data structures
# ════════════════════════════════════════════════════════════════════════════

"Experimental gap data for a material."
struct GapData
    indirect_eV::Union{Float64,Nothing}
    direct_gamma_eV::Union{Float64,Nothing}
    indirect_kpath::Union{String,Nothing}
    direct_only::Bool
    temperature_K::Union{Float64,Nothing}
    ref::String
end

"Experimental ARPES bandwidth + key band-energy points."
struct ArpesData
    valence_bandwidth_eV::Float64
    valence_bandwidth_unc_eV::Float64
    points_eV::Dict{String,Float64}      # label → binding energy (negative)
    ref::String
end

"Reference theoretical values from the literature (LDA, HSE06, PBE0, GW, …)."
struct RefValues
    direct_gap_eV::Union{Float64,Nothing}
    indirect_gap_eV::Union{Float64,Nothing}
    valence_bandwidth_eV::Union{Float64,Nothing}
    extra::Dict{String,Float64}          # e.g. zn3d_position_eV, G0W0_HSE_VBW_eV
    ref::String
end

"Validator targets/tolerances."
struct Targets
    gap_tolerance_eV::Float64
    vbw_tolerance_eV::Float64
    must_open_gap::Bool
    must_keep_vbw::Bool
    notes::String
end

"""
A benchmark material.

`raw` is the full `TOML.parsefile` result; non-promoted fields can be read
from there.
"""
struct Material
    key::String                          # filename stem ("si", "ge", …)
    symbol::String
    name::String
    species::Vector{String}
    structure::Dict{String,Any}          # type, a_bohr, positions, …
    psp::Dict{String,Any}
    expt_gap::GapData
    expt_arpes::ArpesData
    ref::Dict{String,RefValues}          # "lda", "hse06", "pbe0", "gw", …
    targets::Targets
    raw::Dict{String,Any}
end

# ════════════════════════════════════════════════════════════════════════════
# Path helpers
# ════════════════════════════════════════════════════════════════════════════

"""
    data_dir() -> String

Absolute path to the bundled `data/` directory containing the TOML benchmark
files. Override the default search location for `list_benchmark_keys`,
`load_benchmark`, `load_all_benchmarks` by passing `dir = ...`.
"""
data_dir() = normpath(joinpath(@__DIR__, "..", "data"))

# ════════════════════════════════════════════════════════════════════════════
# TOML → struct parsing
# ════════════════════════════════════════════════════════════════════════════

_get(d, k, default=nothing) = haskey(d, k) ? d[k] : default

function _parse_gap(d::Dict)
    GapData(
        _get(d, "indirect_eV"),
        _get(d, "direct_gamma_eV"),
        _get(d, "indirect_kpath"),
        get(d, "direct_only", false),
        _get(d, "temperature_K"),
        get(d, "ref", ""),
    )
end

function _parse_arpes(d::Dict)
    pts = Dict{String,Float64}()
    if haskey(d, "points_eV")
        for (k, v) in d["points_eV"]
            pts[String(k)] = Float64(v)
        end
    end
    ArpesData(
        Float64(d["valence_bandwidth_eV"]),
        Float64(get(d, "valence_bandwidth_unc_eV", 0.0)),
        pts,
        get(d, "ref", ""),
    )
end

function _parse_ref(d::Dict)
    extra = Dict{String,Float64}()
    for (k, v) in d
        if !(k in ("direct_gap_eV", "indirect_gap_eV",
                   "valence_bandwidth_eV", "ref")) && v isa Number
            extra[String(k)] = Float64(v)
        end
    end
    RefValues(
        _get(d, "direct_gap_eV"),
        _get(d, "indirect_gap_eV"),
        _get(d, "valence_bandwidth_eV"),
        extra,
        get(d, "ref", ""),
    )
end

function _parse_targets(d::Dict)
    Targets(
        Float64(get(d, "gap_tolerance_eV", 0.30)),
        Float64(get(d, "vbw_tolerance_eV", 1.0)),
        get(d, "must_open_gap", true),
        get(d, "must_keep_vbw", true),
        get(d, "notes", ""),
    )
end

# ════════════════════════════════════════════════════════════════════════════
# Public loader API
# ════════════════════════════════════════════════════════════════════════════

"List the keys (filename stems) of all benchmarks under `dir`."
function list_benchmark_keys(; dir::AbstractString = data_dir())
    isdir(dir) || error("Benchmark data directory does not exist: $dir")
    files = readdir(dir)
    sort([splitext(f)[1] for f in files if endswith(f, ".toml")])
end

"Load one benchmark by key (stem of the TOML file)."
function load_benchmark(key::AbstractString; dir::AbstractString = data_dir())::Material
    path = joinpath(dir, "$(key).toml")
    isfile(path) || error("No benchmark for key=$key (expected $path)")
    raw = TOML.parsefile(path)

    id = raw["id"]
    species = if haskey(id, "species")
        Vector{String}(id["species"])
    else
        [String(id["symbol"])]
    end

    refs = Dict{String,RefValues}()
    if haskey(raw, "ref")
        for (k, v) in raw["ref"]
            refs[String(k)] = _parse_ref(v)
        end
    end

    Material(
        String(key),
        String(id["symbol"]),
        String(id["name"]),
        species,
        raw["structure"],
        raw["psp"],
        _parse_gap(raw["expt"]["gap"]),
        _parse_arpes(raw["expt"]["arpes"]),
        refs,
        _parse_targets(raw["targets"]),
        raw,
    )
end

"Load every benchmark in `dir` as a `Vector{Material}`."
function load_all_benchmarks(; dir::AbstractString = data_dir())::Vector{Material}
    [load_benchmark(k; dir=dir) for k in list_benchmark_keys(dir=dir)]
end

# ════════════════════════════════════════════════════════════════════════════
# Pretty-printing
# ════════════════════════════════════════════════════════════════════════════

_extra_field(rv::RefValues, key::String) = haskey(rv.extra, key) ? rv.extra[key] : NaN

_signed(x) = isnan(x) ? "—" : @sprintf("%+.2f", x)
_f(x) = isnan(x) ? "—" : @sprintf("%.2f", x)

_pick_gap(g::GapData) = something(g.indirect_eV, something(g.direct_gamma_eV, NaN))
_pick_ref_gap(r::RefValues) = something(r.indirect_gap_eV, something(r.direct_gap_eV, NaN))

"""
    print_benchmark_table(mats; io = stdout)

Print the two headline status tables (gaps + ARPES VBW) for the given
materials, plus a short legend explaining the diagnostic delta columns.
"""
function print_benchmark_table(mats::Vector{Material}; io::IO=stdout)
    width = 116
    println(io)
    println(io, "=" ^ width)
    println(io, "  EFT-ARPES-bench  —  band gaps (eV)")
    println(io, "=" ^ width)
    @printf(io, "  %-10s %-7s %-11s   %7s %7s %7s %7s %7s   %7s   %7s\n",
            "key", "formula", "struct",
            "LDA", "HSE06", "PBE0", "GW", "expt", "ΔEg", "ΔEg_HSE")
    println(io, "-" ^ width)
    for m in mats
        struc = String(m.structure["type"])
        eg_exp = _pick_gap(m.expt_gap)
        eg_lda = haskey(m.ref, "lda")    ? _pick_ref_gap(m.ref["lda"])    : NaN
        eg_hse = haskey(m.ref, "hse06")  ? _pick_ref_gap(m.ref["hse06"])  : NaN
        eg_pbe0= haskey(m.ref, "pbe0")   ? _pick_ref_gap(m.ref["pbe0"])   : NaN
        eg_gw  = haskey(m.ref, "gw")     ? _pick_ref_gap(m.ref["gw"])     : NaN
        Δlit   = (isnan(eg_lda) || isnan(eg_exp)) ? NaN : (eg_exp - eg_lda)
        Δhse   = (isnan(eg_hse) || isnan(eg_exp)) ? NaN : (eg_exp - eg_hse)
        @printf(io, "  %-10s %-7s %-11s   %7s %7s %7s %7s %7s   %7s   %7s\n",
                m.key, m.symbol, struc,
                _f(eg_lda), _f(eg_hse), _f(eg_pbe0), _f(eg_gw), _f(eg_exp),
                _signed(Δlit), _signed(Δhse))
    end
    println(io, "-" ^ width)

    println(io)
    println(io, "  ARPES valence-band width (eV)  —  hybrid VBW reveals where HSE/PBE0 break")
    println(io, "-" ^ width)
    @printf(io, "  %-10s %-7s %-11s   %7s %7s %7s %7s %7s   %7s   %7s\n",
            "key", "formula", "struct",
            "LDA", "HSE06", "G0W0@HSE", "GW", "expt", "ΔVBW", "ΔVBW_HSE")
    println(io, "-" ^ width)
    for m in mats
        struc = String(m.structure["type"])
        vbw_exp = m.expt_arpes.valence_bandwidth_eV
        vbw_lda = haskey(m.ref, "lda")   ? something(m.ref["lda"].valence_bandwidth_eV, NaN)   : NaN
        vbw_hse = haskey(m.ref, "hse06") ? something(m.ref["hse06"].valence_bandwidth_eV, NaN) : NaN
        vbw_gwhse = haskey(m.ref, "hse06") ? _extra_field(m.ref["hse06"], "G0W0_HSE_VBW_eV") : NaN
        vbw_gw   = haskey(m.ref, "gw")   ? something(m.ref["gw"].valence_bandwidth_eV, NaN)    : NaN
        Δvbw_lda = (isnan(vbw_lda) || isnan(vbw_exp)) ? NaN : (vbw_exp - vbw_lda)
        Δvbw_hse = (isnan(vbw_hse) || isnan(vbw_exp)) ? NaN : (vbw_exp - vbw_hse)
        @printf(io, "  %-10s %-7s %-11s   %7s %7s %7s %7s %7s   %7s   %7s\n",
                m.key, m.symbol, struc,
                _f(vbw_lda), _f(vbw_hse), _f(vbw_gwhse), _f(vbw_gw), _f(vbw_exp),
                _signed(Δvbw_lda), _signed(Δvbw_hse))
    end
    println(io, "-" ^ width)

    println(io)
    println(io, "  Eg       = preferred gap (indirect if available, else direct at Γ)")
    println(io, "  ΔEg      = expt − LDA    →  size of the gap problem the EFT must solve")
    println(io, "  ΔEg_HSE  = expt − HSE06  →  residual gap error after the workhorse hybrid;")
    println(io, "                              the EFT extension's bar is to do at least as well")
    println(io, "                              as HSE06 here.")
    println(io, "  ΔVBW     = expt − LDA    →  LDA usually within ~0.5 eV; MgO is the outlier")
    println(io, "  ΔVBW_HSE = expt − HSE06  →  KEY DIAGNOSTIC: HSE OVERSHOOTS VBW for sp")
    println(io, "                              semiconductors (Si/Ge/C: ΔVBW_HSE < 0) but")
    println(io, "                              UNDERSHOOTS for ionic MgO. The dynamical core-")
    println(io, "                              screening EFT *narrows* bands and therefore")
    println(io, "                              corrects HSE in the right direction for sp")
    println(io, "                              semiconductors — the most testable prediction.")
    println(io)
    println(io, "  Hybrid sources:")
    println(io, "    Gaps :  Heyd-Peralta-Scuseria-Martin JCP 123 174101 (2005);")
    println(io, "            Paier-Marsman JCP 124 154709 (2006);")
    println(io, "            Marsman et al. JPCM 20 064201 (2008);")
    println(io, "            Fuchs et al. PRB 76 115109 (2007).")
    println(io, "    VBW  :  Skone-Govoni-Galli PRB 89 195112 (2014) Table VII (bare HSE);")
    println(io, "            Gant-Wing-Neaton PRM 6 104606 (2022) Table IV (G0W0@HSE/PBE0).")
    println(io, "=" ^ width)
    println(io)
end

"""
    print_benchmark_detail(m; io = stdout)

Print one material in expanded form (citations, k-points, targets).
"""
function print_benchmark_detail(m::Material; io::IO=stdout)
    println(io)
    println(io, "─" ^ 80)
    @printf(io, "  %s (%s)  —  %s\n", m.name, m.symbol, m.structure["type"])
    println(io, "─" ^ 80)
    sp = join(m.species, ", ")
    @printf(io, "  Species:   %s\n", sp)
    if haskey(m.structure, "a_bohr")
        @printf(io, "  Lattice:   a = %.3f Bohr (%.3f Å)\n",
                m.structure["a_bohr"],
                get(m.structure, "a_ang", m.structure["a_bohr"] * 0.529177))
    end
    if haskey(m.structure, "c_bohr")
        @printf(io, "             c = %.3f Bohr (%.3f Å)\n",
                m.structure["c_bohr"],
                get(m.structure, "c_ang", m.structure["c_bohr"] * 0.529177))
    end

    println(io, "\n  EXPERIMENTAL GAP")
    g = m.expt_gap
    if g.indirect_eV !== nothing
        @printf(io, "    indirect   : %.3f eV   (%s)\n", g.indirect_eV,
                something(g.indirect_kpath, ""))
    end
    if g.direct_gamma_eV !== nothing
        @printf(io, "    direct(Γ)  : %.3f eV\n", g.direct_gamma_eV)
    end
    if g.temperature_K !== nothing
        @printf(io, "    T          : %.0f K\n", g.temperature_K)
    end
    println(io, "    ref        : ", g.ref)

    println(io, "\n  EXPERIMENTAL ARPES")
    a = m.expt_arpes
    @printf(io, "    VBW        : %.2f ± %.2f eV\n",
            a.valence_bandwidth_eV, a.valence_bandwidth_unc_eV)
    if !isempty(a.points_eV)
        println(io, "    points (eV below VBM):")
        for (label, val) in a.points_eV
            @printf(io, "       %-10s %+7.2f\n", label, val)
        end
    end
    println(io, "    ref        : ", a.ref)

    if !isempty(m.ref)
        println(io, "\n  THEORY REFERENCES")
        for (label, r) in m.ref
            parts = String[]
            r.indirect_gap_eV       !== nothing && push!(parts, @sprintf("Eg_ind=%.2f", r.indirect_gap_eV))
            r.direct_gap_eV         !== nothing && push!(parts, @sprintf("Eg_dir=%.2f", r.direct_gap_eV))
            r.valence_bandwidth_eV  !== nothing && push!(parts, @sprintf("VBW=%.2f", r.valence_bandwidth_eV))
            for (k, v) in r.extra
                push!(parts, @sprintf("%s=%.2f", k, v))
            end
            @printf(io, "    %-8s : %s\n", label, join(parts, "  "))
            isempty(r.ref) || @printf(io, "             ref: %s\n", r.ref)
        end
    end

    println(io, "\n  TARGETS for EFT extension")
    @printf(io, "    gap tolerance : ±%.2f eV\n", m.targets.gap_tolerance_eV)
    @printf(io, "    VBW tolerance : ±%.2f eV\n", m.targets.vbw_tolerance_eV)
    @printf(io, "    must open gap : %s\n", m.targets.must_open_gap)
    @printf(io, "    must keep VBW : %s\n", m.targets.must_keep_vbw)
    isempty(m.targets.notes) || println(io, "    notes         : ", m.targets.notes)
    println(io)
end

# ════════════════════════════════════════════════════════════════════════════
# Validator: compare a computed result to a benchmark
# ════════════════════════════════════════════════════════════════════════════

"""
    validate_result(m::Material, result::Dict) → Dict

Compare a computed result to the benchmark targets. `result` should contain
(any subset of) the following keys, in eV:

  - `"indirect_gap_eV"`
  - `"direct_gap_eV"`
  - `"valence_bandwidth_eV"`

Returns a `Dict` keyed by quantity name; each value is a NamedTuple
`(calc, expt, Δ, pass)` where `Δ = calc − expt` and `pass` checks `|Δ|`
against the per-material tolerances in `m.targets`.
"""
function validate_result(m::Material, result::Dict)
    eg_exp_ind = m.expt_gap.indirect_eV
    eg_exp_dir = m.expt_gap.direct_gamma_eV
    vbw_exp    = m.expt_arpes.valence_bandwidth_eV

    out = Dict{String,Any}()
    if haskey(result, "indirect_gap_eV") && eg_exp_ind !== nothing
        Δ = result["indirect_gap_eV"] - eg_exp_ind
        out["indirect_gap"] = (calc=result["indirect_gap_eV"], expt=eg_exp_ind,
                                Δ=Δ, pass=abs(Δ) ≤ m.targets.gap_tolerance_eV)
    end
    if haskey(result, "direct_gap_eV") && eg_exp_dir !== nothing
        Δ = result["direct_gap_eV"] - eg_exp_dir
        out["direct_gap"] = (calc=result["direct_gap_eV"], expt=eg_exp_dir,
                              Δ=Δ, pass=abs(Δ) ≤ m.targets.gap_tolerance_eV)
    end
    if haskey(result, "valence_bandwidth_eV")
        Δ = result["valence_bandwidth_eV"] - vbw_exp
        out["VBW"] = (calc=result["valence_bandwidth_eV"], expt=vbw_exp,
                       Δ=Δ, pass=abs(Δ) ≤ m.targets.vbw_tolerance_eV)
    end
    out
end

"Pretty-print a validation report for one material."
function print_validation(m::Material, report::Dict; io::IO=stdout)
    println(io, "  Validation: ", m.name, " (", m.symbol, ")")
    for (q, r) in report
        mark = r.pass ? "PASS" : "FAIL"
        @printf(io, "    %-14s calc=%6.2f   expt=%6.2f   Δ=%+6.2f eV   [%s]\n",
                q, r.calc, r.expt, r.Δ, mark)
    end
end

end # module
