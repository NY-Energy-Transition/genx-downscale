# Borrowed series (the last test of tests/test_siting.py of the Python package).

@testset "series borrows the nearest reference unit" begin
    root = scratch()
    ref, new, ts, out = (joinpath(root, d) for d in ("ref", "new", "ts", "out"))
    for d in (joinpath(ref, "config", "gen"), joinpath(new, "config", "gen"), ts)
        mkpath(d)
    end
    CSV.write(joinpath(ref, "config", "gen", "wind_config.csv"),
              DataFrame(Name=["w1", "w2"], bus_id=[1, 4], zone=["C", "K"], latitude=[43.0, 40.8],
                        longitude=[-76.0, -73.0], Pmax=1.0))
    for f in ("solar_upv_config.csv", "solar_dpv_config.csv")
        write(joinpath(ref, "config", "gen", f), "Name,bus_id,zone,latitude,longitude,Pmax\n")
    end
    CSV.write(joinpath(new, "config", "gen", "sites.csv"),
              DataFrame(Name=["n1"], config=["wind_config.csv"], pool=["K"], latitude=[42.9], longitude=[-76.0]))
    idx = ["2019-01-01T00:00:00", "2019-01-01T01:00:00"]
    CSV.write(joinpath(ts, "wind_1983.csv"), DataFrame(datetime=idx, w1=[0.1, 0.2], w2=[0.5, 0.6]))
    CSV.write(joinpath(ts, "solar_1983.csv"), DataFrame(datetime=idx))
    CSV.write(joinpath(ts, "load_baseline_1983.csv"), DataFrame(datetime=idx, x=[1, 2]))
    m = redirect_stdout(devnull) do
        G.borrow_series(new, ref, ts, [1983], out)
    end
    @test m.borrowed[1] == "w2"                                         # same pool first, though w1 is closer
    w = CSV.read(joinpath(out, "wind_1983.csv"), DataFrame)
    @test w.n1 ≈ [0.5, 0.6]
    @test islink(joinpath(out, "load_baseline_1983.csv"))
end
