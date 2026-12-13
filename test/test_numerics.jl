# NPRandom against numpy's draws, and the sums and number formats that make the outputs match the Python version's
# byte for byte. The numpy and pandas results are in data/numpy_draws.json (numpy 2.5.5, pandas 3.1.2).

const NP = JSON.parsefile(joinpath(DATA, "numpy_draws.json"))

@testset "numpy's random draws" begin
    for (seed, rec) in NP["seeds"]
        s = parse(BigInt, seed)
        @test G.NPRandom.seed_state(s) == parse.(UInt64, rec["state"])
        rng = G.NPRandom.default_rng(s)
        @test [G.NPRandom.next_uint64!(rng) for _ in 1:5] == parse.(UInt64, rec["raw"])
    end
    for rec in NP["permutations"]
        @test G.NPRandom.permutation(G.NPRandom.default_rng(rec["seed"]), rec["n"]) == rec["draws"]
    end
    for rec in NP["integers"]
        rng = G.NPRandom.default_rng(rec["seed"])
        @test [G.NPRandom.integers(rng, rec["n"]) for _ in 1:20] == parse.(Int, rec["draws"])
    end
    rng = G.NPRandom.default_rng(5)
    for rec in NP["mixed"]
        d = rec["kind"] == "permutation" ? G.NPRandom.permutation(rng, rec["n"]) : [G.NPRandom.integers(rng, rec["n"])]
        @test d == rec["draws"]
    end
end

@testset "numpy and pandas sums" begin
    for rec in NP["sums"]
        x = [1.0 / (i + 1) - 0.3 * ((i * 7) % 11) for i in 0:(rec["n"] - 1)]
        @test G.np_sum(x) === parse(Float64, rec["sum"])
        @test G.np_mean(x) === parse(Float64, rec["mean"])
    end
    vals = [1.0 / (i + 3) + 0.1 * (i % 7) for i in 0:67]
    for rec in NP["group_sums"]               # sorted keys: numpy's reduceat; unsorted: pandas' Kahan sum
        _, (sums,) = G.group_sum(Int.(rec["keys"]), vals)
        @test sums == parse.(Float64, rec["sums"])
    end
    @test G.np_sum([-0.0]) === 0.0
end

@testset "Python's number formats" begin
    for (x, s) in [(2.5, "2.5"), (-0.0, "-0.0"), (1e16, "1e+16"), (1.5e15, "1500000000000000.0"), (1e-4, "0.0001"),
                   (1e-5, "1e-05"), (1.2345678901234568e17, "1.2345678901234568e+17"),
                   (0.1 + 0.2, "0.30000000000000004"), (NaN, "nan"), (Inf, "inf")]
        @test G.pyrepr(x) == s
    end
    @test G.pyformat("%.1f", 0.25) == "0.2" && G.pyformat("%.1f", 0.35) == "0.3"
    @test G.pyformat("%.2f", -0.001) == "-0.00"
end
