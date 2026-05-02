"""
test/runtests.jl
Smoke tests for EFTArpesBench: every TOML loads, every Material has the
required experimental fields, and the validator agrees with itself.

Run with:
    julia --project=. -e 'using Pkg; Pkg.test()'
or directly:
    julia --project=. test/runtests.jl
"""

using Test
using EFTArpesBench

@testset "EFTArpesBench" begin

    # ─── data discovery ────────────────────────────────────────────────────
    @testset "data directory" begin
        @test isdir(EFTArpesBench.data_dir())
        keys = list_benchmark_keys()
        @test length(keys) ≥ 13
        for expected in ("si", "ge", "c_diamond", "gaas", "alas", "gan",
                         "zno", "mgo", "lif", "nacl", "licl", "caf2", "ar")
            @test expected in keys
        end
    end

    # ─── single-material loading ───────────────────────────────────────────
    @testset "load_benchmark(\"si\")" begin
        si = load_benchmark("si")
        @test si isa Material
        @test si.symbol == "Si"
        @test si.expt_gap.indirect_eV ≈ 1.17 atol=1e-6
        @test si.expt_arpes.valence_bandwidth_eV ≈ 12.5 atol=1e-6
        @test haskey(si.ref, "lda")
        @test haskey(si.ref, "hse06")
        @test haskey(si.ref, "pbe0")
        @test haskey(si.ref, "gw")
    end

    # ─── load all and basic invariants ─────────────────────────────────────
    @testset "load_all_benchmarks()" begin
        mats = load_all_benchmarks()
        @test length(mats) ≥ 13
        for m in mats
            @test !isempty(m.symbol)
            @test !isempty(m.name)
            @test m.expt_arpes.valence_bandwidth_eV > 0.0
            # Every material must have at least an LDA reference
            @test haskey(m.ref, "lda")
            # And HSE06 (the workhorse hybrid the EFT must beat)
            @test haskey(m.ref, "hse06")
        end
    end

    # ─── validator round-trip ──────────────────────────────────────────────
    @testset "validate_result" begin
        si = load_benchmark("si")
        # Feeding the experimental gap back in should pass
        result = Dict("indirect_gap_eV" => si.expt_gap.indirect_eV,
                      "valence_bandwidth_eV" => si.expt_arpes.valence_bandwidth_eV)
        rep = validate_result(si, result)
        @test rep["indirect_gap"].pass
        @test rep["VBW"].pass
        @test rep["indirect_gap"].Δ ≈ 0.0 atol=1e-9
        @test rep["VBW"].Δ ≈ 0.0 atol=1e-9

        # A wildly wrong gap should fail
        bad = Dict("indirect_gap_eV" => 0.0)
        @test !validate_result(si, bad)["indirect_gap"].pass
    end

    # ─── pretty-printers do not throw ─────────────────────────────────────
    @testset "pretty-printers" begin
        mats = load_all_benchmarks()
        io = IOBuffer()
        @test_nowarn print_benchmark_table(mats; io=io)
        @test occursin("EFT-ARPES-bench", String(take!(io)))

        io = IOBuffer()
        @test_nowarn print_benchmark_detail(mats[1]; io=io)
        @test !isempty(String(take!(io)))
    end
end
