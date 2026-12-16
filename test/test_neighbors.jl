# Neighbor load and generators on a small synthetic GenX table, grid and set of load series.

# AC branches (from, to, rating_A, status). Tie ratings (MW) by bus: ISO-NE 21: 200 (a link), 29: 200, 35: 600; IESO
# 100: none, 102: 300, 103: 100; PJM_East 124: 800 (with a link), 125: 100 (a link); PJM_Rest 132: none, 134: 100,
# 138: 0. The branch between two external buses and the one out of service do not count.
const NB_BRANCHES = [(29, 37, 200, 1), (35, 73, 600, 1), (54, 102, 300, 1), (54, 103, 100, 1), (100, 103, 500, 1),
                     (75, 124, 300, 1), (124, 73, 900, 0), (66, 134, 100, 1), (67, 138, 0, 1), (37, 54, 1000, 1)]
const NB_LINKS = [("CSC", 21, 80, 200), ("Neptune", 124, 79, 500), ("HTP", 125, 81, 100)]
const NB_SHARES = [("ISONE", 21, 0.2), ("ISONE", 29, 0.2), ("ISONE", 35, 0.6), ("IESO", 102, 0.75),
                   ("IESO", 103, 0.25), ("PJM_East", 124, 8 / 9), ("PJM_East", 125, 1 / 9), ("PJM_Rest", 134, 1.0)]
# (resource, GenX zone, EndCap, EndEnergyCap) of the least-cost solution
const NB_RESULTS = [("NENG_Rest_naturalgas_hframe_cc_moderate_0", 1, 1000.0, 0.0),
                    ("NENG_Rest_offshorewind_class3_moderate_fixed_0_1", 1, 500.0, 0.0),
                    ("NENG_Rest_res_water_heat_1", 1, 30.0, 0.0),
                    ("NENG_Rest_battery_moderate_0", 1, 0.4, 1.6),                     # 0.5 MW or less: dropped
                    ("NY_Z_A_naturalgas_fframe_ct_moderate_0", 2, 999.0, 0.0),        # New York: not a neighbor
                    ("PJM_East_battery_moderate_0", 10, 100.0, 400.0),
                    ("PJM_East_conventional_steam_coal_1", 10, 1000.0, 0.0),
                    ("PJM_Rest_battery_moderate_0", 11, 300.0, 1200.0),
                    ("PJM_Rest_hydroelectric_pumped_storage_1", 11, 200.0, 0.0),
                    ("PJM_Rest_utilitypv_class1_moderate_0_m_primefarmland_0", 11, 2000.0, 0.0),
                    ("PJM_Rest_distributed_generation_1", 11, 50.0, 0.0),
                    ("HQ_conventional_hydroelectric_1", 12, 5000.0, 0.0),              # Hydro-Quebec stays a Source
                    ("IESO_Nuclear_1", 13, 1000.0, 0.0),
                    ("IESO_conventional_hydroelectric_1", 13, 4000.0, 0.0),
                    ("IESO_small_hydroelectric_1", 13, 40.0, 0.0),
                    ("IESO_landbasedwind_class3_moderate_0_m_primefarmland_0", 13, 800.0, 0.0),
                    ("IESO_naturalgas_fframe_ct_moderate_0", 13, 500.0, 0.0),
                    ("IESO_batteries_1", 13, 100.0, 0.0)]
# the Min and Max solutions at Iter 1; Max has no hydro
const NB_MIN = [("NENG_Rest_naturalgas_hframe_cc_moderate_0", 1, 400.0, 0.0), ("IESO_Nuclear_1", 13, 1000.0, 0.0),
                ("IESO_conventional_hydroelectric_1", 13, 4000.0, 0.0)]
const NB_MAX = [("NENG_Rest_naturalgas_hframe_cc_moderate_0", 1, 1500.0, 0.0), ("IESO_Nuclear_1", 13, 1000.0, 0.0)]
const NB_SCALING = Dict("base" => 1.0, "res" => 0.5, "com" => 2.0, "ev" => 3.0)

# The columns neighbors.py wrote, in its order.
const NB_COLUMNS = Dict(
    "loads.csv" => ["region", "bus_id", "share"],
    "thermal_config.csv" => ["Name", "PTID", "zone", "UnitType", "FuelType", "Latitude", "Longitude", "Pmax", "Pmin",
                             "maxRampAgc", "maxRamp10", "maxRamp30", "maxRamp60", "HeatRateLM_1", "HeatRateLM_0",
                             "HeatRateLM_R2", "HeatRateQM_2", "HeatRateQM_1", "HeatRateQM_0", "HeatRateQM_R2",
                             "useQM", "fid", "bus_id", "HubDist", "starttime", "heat_rate", "COST_1", "region",
                             "fuel_price_column"],
    "renewable_config.csv" => ["Name", "bus_id", "zone", "latitude", "longitude", "Pmax", "region", "kind",
                               "technology"],
    "hydro_config.csv" => ["plant", "latitude", "longitude", "zone", "bus_id", "Name", "Pmax", "is_small", "region"],
    "storage_config.csv" => ["zone", "bus_id", "EndCap", "EndEnergyCap", "latitude", "longitude", "Name", "region"],
    "monthly_factors.csv" => ["month", "factor"])

"""
Write the fixture under `root`: the combined table genx.csv, load series for 2001 and 2002 in load/, and a run for each
name in `runs` (config/grid/ and simulation.json). In month m, each hour's baseline load is 200 MW in 2001 and 400 MW
in 2002, ResStock 20 x m MW and ComStock 20 MW, so with NB_SCALING the factor is (240 + 10m) / 200 over 2001 alone and
(680 + 20m) / 600 over both years.
"""
function neighbor_fixture(root::AbstractString; runs=["run"])
    parts = DataFrame[]
    for (rows, case, it, mga) in [(NB_RESULTS, "results", 0, "Results"), (NB_MIN, "MGA_0.1_1", 1, "Min"),
                                  (NB_MAX, "MGA_0.1_31", 1, "Max")]
        push!(parts, DataFrame(Resource=first.(rows), Zone=Float64.(getindex.(rows, 2)), EndCap=getindex.(rows, 3),
                               EndEnergyCap=last.(rows), var"case id"=case, Iter=it, MGA=mga))
    end
    table = joinpath(root, "genx.csv")
    mkpath(root)
    CSV.write(table, vcat(parts...))

    load_dir = joinpath(root, "load")
    mkpath(load_dir)
    stamps = ["2019-$(lpad(m, 2, '0'))-$(d) $(h):00:00" for m in 1:12 for (d, h) in (("01", "00"), ("15", "12"))]
    month = [m for m in 1:12 for _ in 1:2]
    for (y, base) in ((2001, 100), (2002, 200))
        CSV.write(joinpath(load_dir, "load_baseline_$y.csv"), DataFrame(datetime=stamps, A=fill(base, 24),
                                                                         B=fill(base, 24)))
        CSV.write(joinpath(load_dir, "load_resstock_$y.csv"), DataFrame(datetime=stamps, A=10 .* month,
                                                                         B=10 .* month))
        CSV.write(joinpath(load_dir, "load_comstock_$y.csv"), DataFrame(datetime=stamps, A=fill(20, 24),
                                                                         B=fill(0, 24)))
    end

    run_dirs = String[]
    for name in runs
        run = joinpath(root, name)
        grid = joinpath(run, "config", "grid")
        mkpath(grid)
        cp(joinpath(DATA, "bus_config.csv"), joinpath(grid, "bus_config.csv"))
        CSV.write(joinpath(grid, "branch_config.csv"),
                  DataFrame(from=first.(NB_BRANCHES), to=getindex.(NB_BRANCHES, 2),
                            rating_A=getindex.(NB_BRANCHES, 3), status=last.(NB_BRANCHES)))
        CSV.write(joinpath(grid, "hvdc_config.csv"),
                  DataFrame(name=first.(NB_LINKS), from_bus=getindex.(NB_LINKS, 2), to_bus=getindex.(NB_LINKS, 3),
                            Pmax=last.(NB_LINKS)))
        write(joinpath(run, "simulation.json"), JSON.json(Dict("load_scaling" => NB_SCALING)))
        push!(run_dirs, run)
    end
    return (; table, load_dir, runs=run_dirs)
end

nb_read(run, file) = G.read_table(joinpath(run, "config", "neighbors", file))
nb_row(df, name) = df[only(findall(==(name), df.Name)), :]

"""
Write a GenX case with system/Demand_data.csv and the network load neighbor_load_2012.csv under `root`, and return
(case, load). Each region's network load in an hour of month m is base x (1 + h / 24) for the hour of day h, and its
GenX demand that load times (k + m) / 10, where k is the region's position in `NEIGHBOR_BUSES`; New York's zone 2
and Hydro-Quebec's zone 12 hold other demand. `hours` rows of demand are written.
"""
function genx_demand_fixture(root::AbstractString; hours=8760)
    stamps = [DateTime(2019, 1, 1) + Hour(k - 1) for k in 1:8760]
    month, hour = Dates.month.(stamps), Dates.hour.(stamps)
    load = DataFrame(datetime=Dates.format.(stamps, "yyyy-mm-dd HH:MM:SS"))
    demand = DataFrame(Time_Index=1:hours, Demand_MW_z2=fill(5000.0, hours), Demand_MW_z12=fill(0.0, hours))
    zone = Dict(r => z for (z, r) in G.NEIGHBOR_ZONES)
    for (k, (region, _)) in enumerate(G.NEIGHBOR_BUSES)
        network = 1000.0k .* (1 .+ hour ./ 24)
        load[!, region] = network
        demand[!, "Demand_MW_z$(zone[region])"] = (network .* (k .+ month) ./ 10)[1:hours]
    end
    case = joinpath(root, "genx_case")
    mkpath(joinpath(case, "system"))
    CSV.write(joinpath(case, "system", "Demand_data.csv"), demand)
    path = joinpath(root, "neighbor_load_2012.csv")
    CSV.write(path, load)
    return (; case, load=path)
end

@testset "neighbors" begin
    fx = neighbor_fixture(scratch())
    run = only(fx.runs)
    share = Dict((r, b) => s for (r, b, s) in NB_SHARES)

    @testset "bus shares from tie ratings" begin
        s = G.neighbor_shares(joinpath(run, "config", "grid"))
        @test collect(zip(s.region, s.bus_id)) == [(r, b) for (r, b, _) in NB_SHARES]
        @test s.share ≈ last.(NB_SHARES)
    end

    @testset "least-cost solution" begin
        summary = redirect_stdout(() -> build_neighbors(fx.table, run; load_dir=fx.load_dir, years=2001:2002),
                                  devnull)
        out = joinpath(run, "config", "neighbors")
        @test sort(readdir(out)) == sort(collect(keys(NB_COLUMNS)))
        for (file, columns) in NB_COLUMNS
            @test names(nb_read(run, file)) == columns
        end
        @test read(joinpath(out, "loads.csv"), String) ==
              "region,bus_id,share\n" * join(["$r,$b,$s\n" for (r, b, s) in NB_SHARES])

        th = nb_read(run, "thermal_config.csv")
        @test nrow(th) == 3 + 2 + 2 + 2               # gas CC in ISO-NE, coal in PJM_East, nuclear and CT in IESO
        cc = nb_row(th, "ISONE_naturalgas_hframe_cc_moderate_0_35")
        @test (cc.UnitType, cc.FuelType, cc.HeatRateLM_1, cc.heat_rate, cc.COST_1) ==
              ("Combined Cycle", "Natural Gas", 6.4, 6.4, 0.0)
        @test cc.Pmax ≈ 600 && cc.maxRamp10 == cc.maxRamp30 == cc.maxRamp60 == cc.Pmax && cc.maxRampAgc ≈ 60
        @test (cc.Pmin, cc.PTID, cc.fid, cc.useQM, cc.starttime, cc.zone) == (0.0, -1, -1, 0, "10m", "ISONE")
        bus = G.read_table(joinpath(DATA, "bus_config.csv"))
        b35 = bus[bus.busIdx .== 35, :]
        @test (cc.Latitude, cc.Longitude) == (only(b35.ycoord), only(b35.xcoord))
        coal = nb_row(th, "PJM_East_conventional_steam_coal_1_124")
        @test (coal.fuel_price_column, coal.region, coal.zone) == ("coal_NY", "PJM_East", "PJM_East")
        @test coal.Pmax ≈ 8000 / 9
        @test nb_row(th, "IESO_naturalgas_fframe_ct_moderate_0_102").fuel_price_column == "NG_A2E"
        @test all(ismissing, th.fuel_price_column[th.FuelType .== "Uranium"])     # written empty
        nuclear = nb_row(th, "IESO_Nuclear_1_103")
        @test (nuclear.UnitType, nuclear.COST_1, nuclear.Pmax) == ("Nuclear", 9.0, 250.0)

        rn = nb_read(run, "renewable_config.csv")
        @test Set(zip(rn.region, rn.kind, rn.technology)) ==
              Set([("ISONE", "wind", "offshore_wind"), ("PJM_Rest", "solar", "utility_pv"),
                   ("PJM_Rest", "solar", "distributed_pv"), ("IESO", "wind", "onshore_wind")])
        @test nb_row(rn, "PJM_Rest_utilitypv_class1_moderate_0_m_primefarmland_0_134").Pmax ≈ 2000

        hy = nb_read(run, "hydro_config.csv")
        @test nrow(hy) == 4 && all(==("IESO"), hy.region)
        @test nb_row(hy, "IESO_small_hydroelectric_1_102").is_small == true
        @test nb_row(hy, "IESO_conventional_hydroelectric_1_103").plant == "IESO conventional_hydroelectric"
        @test occursin(",False,IESO\n", read(joinpath(out, "hydro_config.csv"), String))

        st = nb_read(run, "storage_config.csv")
        east = nb_row(st, "PJM_East_battery_moderate_0_124")            # PJM_East's and PJM_Rest's apart
        @test east.EndCap ≈ 800 / 9 && east.EndEnergyCap ≈ 3200 / 9
        rest = nb_row(st, "PJM_Rest_battery_moderate_0_134")
        @test (rest.EndCap, rest.EndEnergyCap, rest.region) == (300.0, 1200.0, "PJM_Rest")
        pumped = nb_row(st, "PJM_Rest_hydroelectric_pumped_storage_1_134")
        @test pumped.EndEnergyCap ≈ 8 * pumped.EndCap                  # GenX gives no energy: 8 hours
        ieso = nb_row(st, "IESO_batteries_1_102")
        @test ieso.EndEnergyCap ≈ 4 * ieso.EndCap                      # and 4 hours for a battery
        names_written = vcat(th.Name, rn.Name, hy.Name, st.Name)
        @test !any(n -> occursin("NY_Z", n) || occursin("HQ", n) || startswith(n, "ISONE_battery"), names_written)
        @test !any(n -> occursin("_100", n) || occursin("_132", n) || occursin("_138", n), names_written)
        @test !any(n -> startswith(n, "PJM_East") && !endswith(n, r"_12[45]"), names_written)  # East on its own buses

        f = nb_read(run, "monthly_factors.csv")
        @test f.month == 1:12
        @test f.factor == [round((680 + 20m) / 600; digits=4) for m in 1:12]

        @test summary isa DataFrame && nrow(summary) == 1
        @test (summary.run[1], summary.thermal_mw[1], summary.renewable_mw[1], summary.hydro_mw[1],
               summary.storage_mw[1]) == ("run", 3500, 3350, 4040, 700)
        @test summary.skipped[1] == "ISONE res_water_heat 30 MW"
    end

    @testset "MGA solutions and years" begin
        fx2 = neighbor_fixture(scratch())
        run2 = only(fx2.runs)
        s = redirect_stdout(() -> build_neighbors(fx2.table, run2; mga="Min", iteration=1, load_dir=fx2.load_dir,
                                                  years=[2001]), devnull)
        @test (s.thermal_mw[1], s.hydro_mw[1], s.renewable_mw[1], s.skipped[1]) == (1400, 4000, 0, "")
        @test nb_read(run2, "monthly_factors.csv").factor == [round((240 + 10m) / 200; digits=4) for m in 1:12]
        # a portfolio with no hydro: the file holds an empty line, as neighbors.py wrote it
        redirect_stdout(() -> build_neighbors(fx2.table, run2; mga="Max", iteration=1, load_dir=fx2.load_dir,
                                              years=2001:2002), devnull)
        @test read(joinpath(run2, "config", "neighbors", "hydro_config.csv"), String) == "\n"
        @test sum(nb_read(run2, "thermal_config.csv").Pmax) ≈ 2500
        @test throws(() -> build_neighbors(fx2.table, run2; mga="Min", iteration=7, load_dir=fx2.load_dir,
                                           years=2001:2002), ArgumentError, "matches 0 solutions")
        @test_throws Exception build_neighbors(fx2.table, run2; load_dir=fx2.load_dir, years=[2003])  # no series
    end

    @testset "regions: PJM_East and PJM_Rest, each with its buses and gas column" begin
        regions = first.(G.NEIGHBOR_BUSES)
        @test Set(values(G.NEIGHBOR_ZONES)) == Set(regions) == Set(keys(G.NEIGHBOR_GAS_COLUMN))
        @test (G.NEIGHBOR_ZONES[10], G.NEIGHBOR_ZONES[11]) == ("PJM_East", "PJM_Rest")
        @test Dict(G.NEIGHBOR_BUSES)["PJM_East"] == [124, 125] && Dict(G.NEIGHBOR_BUSES)["PJM_Rest"] == [132, 134, 138]
        # a run whose buses are still in zone PJM
        fx4 = neighbor_fixture(scratch())
        run4 = only(fx4.runs)
        busfile = joinpath(run4, "config", "grid", "bus_config.csv")
        write(busfile, replace(read(busfile, String), ",PJM_East" => ",PJM", ",PJM_Rest" => ",PJM"))
        @test throws(() -> build_neighbors(fx4.table, run4; load_dir=fx4.load_dir, years=[2001]), ArgumentError,
                     "bus 124's zone is PJM, not PJM_East")
    end

    @testset "bus shares from a table" begin
        fx5 = neighbor_fixture(scratch())
        run5 = only(fx5.runs)
        table = joinpath(dirname(run5), "pjm_bus_shares.csv")
        write(table, "region,bus_id,share\nPJM_East,124,0.75\nPJM_East,125,0.25\n" *
                     "PJM_Rest,132,0.5\nPJM_Rest,134,0.3\nPJM_Rest,138,0.2\n")
        tie = G.neighbor_shares(joinpath(run5, "config", "grid"))
        s = G.with_bus_shares(tie, table)
        # ISONE and IESO keep their tie-rating shares; the rows follow NEIGHBOR_BUSES' order
        @test collect(zip(s.region, s.bus_id)) ==
              [("ISONE", 21), ("ISONE", 29), ("ISONE", 35), ("IESO", 102), ("IESO", 103), ("PJM_East", 124),
               ("PJM_East", 125), ("PJM_Rest", 132), ("PJM_Rest", 134), ("PJM_Rest", 138)]
        @test s.share ≈ [0.2, 0.2, 0.6, 0.75, 0.25, 0.75, 0.25, 0.5, 0.3, 0.2]

        summary = redirect_stdout(() -> build_neighbors(fx5.table, run5; load_dir=fx5.load_dir, years=[2001],
                                                        bus_shares=table), devnull)
        @test G.read_table(joinpath(run5, "config", "neighbors", "loads.csv")).bus_id ==
              [21, 29, 35, 102, 103, 124, 125, 132, 134, 138]
        st = nb_read(run5, "storage_config.csv")
        @test nb_row(st, "PJM_Rest_battery_moderate_0_132").EndCap ≈ 150      # Juniata gets a share
        @test nb_row(st, "PJM_East_battery_moderate_0_125").EndCap ≈ 25
        @test summary.storage_mw[1] == 700                                    # the regions' totals are kept

        # a table for one region leaves the other's tie-rating shares
        write(table, "region,bus_id,share\nPJM_Rest,132,1\n")
        s = G.with_bus_shares(tie, table)
        @test s[s.region .== "PJM_East", :share] ≈ [8 / 9, 1 / 9]
        @test s[s.region .== "PJM_Rest", :bus_id] == [132]                     # 134 and 138 left out (share 0)

        bad(text) = (write(table, text); () -> G.with_bus_shares(tie, table))
        @test throws(bad("region,bus_id,share\nPJM_Rest,132,0.5\nPJM_Rest,134,0.3\n"), ArgumentError,
                     "PJM_Rest's shares sum to 0.8, not 1")
        @test throws(bad("region,bus_id,share\nPJM_East,132,1\n"), ArgumentError,
                     "bus 132 is not one of PJM_East's external buses (124, 125)")
        @test throws(bad("region,bus_id,share\nPJM,124,1\n"), ArgumentError, "unknown region PJM")
        @test throws(bad("region,bus_id,share\nPJM_East,124,0.5\nPJM_East,124,0.5\n"), ArgumentError,
                     "PJM_East's bus 124 is listed twice")
        @test throws(bad("region,bus_id,share\nPJM_East,124,1.5\nPJM_East,125,-0.5\n"), ArgumentError,
                     "PJM_East's bus 125 has share -0.5")
        @test throws(bad("region,bus,share\nPJM_East,124,1\n"), ArgumentError,
                     "expected columns region, bus_id and share")
    end

    @testset "hydrogen at New York's cost" begin
        fx6 = neighbor_fixture(scratch())
        run6 = only(fx6.runs)
        root = dirname(run6)
        h2 = [("IESO_hydrogen_fframe_ct_moderate_0", 13, 700.0, 0.0),
              ("PJM_East_hydrogen_hframe_cc_retrofitngcc_moderate_0", 10, 900.0, 0.0)]
        rows = vcat(NB_RESULTS, h2)
        table = joinpath(root, "genx_h2.csv")
        CSV.write(table, DataFrame(Resource=first.(rows), Zone=Float64.(getindex.(rows, 2)),
                                   EndCap=getindex.(rows, 3), EndEnergyCap=last.(rows), var"case id"="results",
                                   Iter=0, MGA="Results"))
        case = joinpath(root, "case")
        mkpath(joinpath(case, "system"))
        mkpath(joinpath(case, "resources"))
        mkpath(joinpath(case, "results"))
        fuels(price) = CSV.write(joinpath(case, "system", "Fuels_data.csv"),
                                 DataFrame(Time_Index=0:3, No_fuel=0.0, hydrogen=vcat(0.0, price)))
        fuels([29.26, 29.26, 29.26])
        CSV.write(joinpath(case, "resources", "Thermal.csv"),
                  DataFrame(Resource=["NY_Z_A_hydrogen_fframe_ct_moderate_0", "IESO_hydrogen_fframe_ct_moderate_0",
                                      "PJM_East_hydrogen_hframe_cc_retrofitngcc_moderate_0"],
                            Zone=[2, 13, 10], Heat_Rate_MMBTU_per_MWh=[1.0, 9.72, 6.08]))
        CSV.write(joinpath(case, "results", "capacity.csv"),
                  DataFrame(Resource=first.(rows), Zone=getindex.(rows, 2), EndCap=getindex.(rows, 3),
                            EndEnergyCap=last.(rows)))

        redirect_stdout(() -> build_neighbors(table, run6; load_dir=fx6.load_dir, years=[2001], genx_case=case),
                        devnull)
        th = nb_read(run6, "thermal_config.csv")
        ct = nb_row(th, "IESO_hydrogen_fframe_ct_moderate_0_102")
        @test (ct.UnitType, ct.FuelType, ct.HeatRateLM_1, ct.heat_rate) ==
              ("Combustion Turbine", "Hydrogen", 9.72, 9.72)
        @test ct.COST_1 ≈ 9.72 * 29.26 && ismissing(ct.fuel_price_column) && ct.Pmax ≈ 700 * 0.75
        cc = nb_row(th, "PJM_East_hydrogen_hframe_cc_retrofitngcc_moderate_0_124")
        @test (cc.UnitType, cc.heat_rate) == ("Combined Cycle", 6.08) && cc.COST_1 ≈ 6.08 * 29.26
        @test nb_row(th, "IESO_Nuclear_1_103").COST_1 == 9.0                    # nuclear keeps its fixed cost

        # a case directory as the table is its own case
        out = joinpath(run6, "config", "neighbors", "thermal_config.csv")
        before = read(out, String)
        redirect_stdout(() -> build_neighbors(case, run6; load_dir=fx6.load_dir, years=[2001]), devnull)
        @test read(out, String) == before

        @test throws(() -> build_neighbors(table, run6; load_dir=fx6.load_dir, years=[2001]), ArgumentError,
                     "give the GenX case (--case, or genx_case)")
        @test G.hydrogen_costs(case, [("IESO", "hydrogen_fframe_ct_moderate_0")]) ==
              Dict(("IESO", "hydrogen_fframe_ct_moderate_0") => (9.72, 9.72 * 29.26))
        @test throws(() -> G.hydrogen_costs(case, [("ISONE", "hydrogen_fframe_ct_moderate_0")]), ArgumentError,
                     "gives no heat rate for ISONE's hydrogen_fframe_ct_moderate_0")
        fuels([29.26, 30.0, 29.26])
        @test throws(() -> G.hydrogen_costs(case, [("IESO", "hydrogen_fframe_ct_moderate_0")]), ArgumentError,
                     "the hydrogen price is not one number over time")
        CSV.write(joinpath(case, "system", "Fuels_data.csv"), DataFrame(Time_Index=0:1, No_fuel=0.0))
        @test throws(() -> G.hydrogen_costs(case, [("IESO", "hydrogen_fframe_ct_moderate_0")]), ArgumentError,
                     "has no hydrogen column")
    end

    @testset "growth from EFS" begin
        fx7 = neighbor_fixture(scratch())
        run7 = only(fx7.runs)
        # New York's monthly sums over 2001: baseline 200 MW an hour, ResStock 20m and ComStock 20 (fixture)
        scaling = Dict("base" => 1.2, "res" => 0.5, "com" => 2.0)
        growth = DataFrame(region=["NY", "ISONE", "PJM_East", "PJM_Rest"], base_twh=1.0,
                           other=[0.1, 0.05, 0.2, -0.1], res=[0.05, 0.1, 0.05, 0.0], com=[0.02, 0.02, 0.01, 0.04],
                           ev=0.0)
        f = G.monthly_factors(fx7.load_dir, scaling, [2001]; growth)
        @test names(f) == ["region", "month", "factor"]
        @test f.region == repeat(first.(G.NEIGHBOR_BUSES); inner=12) && f.month == repeat(1:12, 4)
        factor(r) = f[f.region .== r, :factor]
        ny = [round(1.4 + 0.05m; digits=4) for m in 1:12]         # (1.2 x 200 + 0.5 x 20m + 2 x 20) / 200
        @test G.monthly_factors(fx7.load_dir, scaling, [2001]).factor == ny
        @test factor("IESO") == ny                                 # no EFS profiles: New York's factors
        # 1 + 0.2 g_other + 0.5 g_res (20m / 200) + 2 g_com (20 / 200)
        @test factor("ISONE") ≈ [1 + 0.2 * 0.5 + 0.05m * 2 + 0.2 * 1 for m in 1:12]
        @test factor("PJM_East") ≈ [1 + 0.2 * 2 + 0.05m * 1 + 0.2 * 0.5 for m in 1:12]
        @test factor("PJM_Rest") ≈ fill(1 - 0.2 + 0.2 * 2, 12)
        # New York's own growth gives New York's factors
        same = DataFrame(region=["NY", "ISONE"], base_twh=1.0, other=0.1, res=0.05, com=0.02, ev=0.0)
        @test G.monthly_factors(fx7.load_dir, scaling, [2001]; growth=same).factor[1:12] ≈ ny

        redirect_stdout(() -> build_neighbors(fx7.table, run7; load_dir=fx7.load_dir, years=[2001], growth), devnull)
        written = nb_read(run7, "monthly_factors.csv")
        @test names(written) == ["region", "month", "factor"] && nrow(written) == 48
        @test written.factor == G.monthly_factors(fx7.load_dir, NB_SCALING, [2001]; growth).factor

        bad(g) = () -> G.monthly_factors(fx7.load_dir, scaling, [2001]; growth=g)
        @test throws(bad(growth[2:end, :]), ArgumentError, "needs one row for NY")
        @test throws(bad(vcat(growth, DataFrame(region="PJM", base_twh=1.0, other=0.0, res=0.0, com=0.0, ev=0.0))),
                     ArgumentError, "regions PJM, which are not neighbor regions")
        @test throws(bad(DataFrame(region=["NY"], base_twh=1.0, other=0.1, res=0.0, com=0.02, ev=0.0)),
                     ArgumentError, "New York's EFS growth in res is 0.0")
        @test throws(bad(DataFrame(region=["NY", "ISONE"], base_twh=1.0, other=[0.1, -1.0], res=0.05, com=0.02,
                                   ev=0.0)), ArgumentError, "ISONE's monthly factors from EFS are not all positive")
    end

    @testset "growth to GenX's demand" begin
        fx8 = neighbor_fixture(scratch())
        run8 = only(fx8.runs)
        gx = genx_demand_fixture(dirname(run8))
        f = G.genx_factors(gx.case, gx.load)
        @test names(f) == ["region", "month", "factor"]
        @test f.region == repeat(first.(G.NEIGHBOR_BUSES); inner=12) && f.month == repeat(1:12, 4)
        for (k, (region, _)) in enumerate(G.NEIGHBOR_BUSES)
            @test f.factor[f.region .== region] ≈ [(k + m) / 10 for m in 1:12]
        end
        # the scaled load of 2012 adds up to GenX's demand, in each month and over the year
        load = G.read_table(gx.load; types=Dict("datetime" => String))
        demand = G.read_table(joinpath(gx.case, "system", "Demand_data.csv"))
        month = [Dates.month(Date(s[1:10])) for s in load.datetime]
        isone = Dict(r.month => r.factor for r in eachrow(f[f.region .== "ISONE", :]))
        scaled = load.ISONE .* [isone[m] for m in month]
        @test sum(scaled) ≈ sum(demand.Demand_MW_z1)
        @test all(sum(scaled[month .== m]) ≈ sum(demand.Demand_MW_z1[month .== m]) for m in 1:12)

        # monthly_factors and build_neighbors take it as growth, without New York's load series
        growth = G.GenXGrowth(gx.case, gx.load)
        @test G.monthly_factors(joinpath(dirname(run8), "absent"), NB_SCALING, Int[]; growth) == f
        redirect_stdout(() -> build_neighbors(fx8.table, run8; load_dir=fx8.load_dir, years=[2001], growth), devnull)
        written = nb_read(run8, "monthly_factors.csv")
        @test names(written) == ["region", "month", "factor"] && written.factor == f.factor

        # a case with representative periods, a missing zone or region, and demand of 0
        short = genx_demand_fixture(mktempdir(); hours=8736)
        @test throws(() -> G.genx_factors(short.case, gx.load), ArgumentError, "has 8736 hours, not 8760")
        path = joinpath(gx.case, "system", "Demand_data.csv")
        CSV.write(path, select(demand, Not("Demand_MW_z13")))
        @test throws(() -> G.genx_factors(gx.case, gx.load), ArgumentError, "no column Demand_MW_z13, IESO's demand")
        CSV.write(path, transform(demand, "Demand_MW_z10" => (x -> 0.0 .* x) => "Demand_MW_z10"))
        @test throws(() -> G.genx_factors(gx.case, gx.load), ArgumentError,
                     "PJM_East's monthly factors from GenX's demand are not all positive")
        CSV.write(path, demand)
        CSV.write(gx.load, select(load, Not("PJM_Rest")))
        @test throws(() -> G.genx_factors(gx.case, gx.load), ArgumentError, "has no column PJM_Rest")
    end

    @testset "command line" begin
        fx3 = neighbor_fixture(scratch())
        run3 = only(fx3.runs)
        args = ["neighbors", "--genx", fx3.table, "--run", run3, "--mga", "Min", "--iter", "1", "--load-dir",
                fx3.load_dir, "--years", "2001-2002"]
        @test redirect_stdout(() -> G.run_command(args; testing=true), devnull) == 0
        @test sum(nb_read(run3, "thermal_config.csv").Pmax) ≈ 1400
        @test nb_read(run3, "monthly_factors.csv").factor == [round((680 + 20m) / 600; digits=4) for m in 1:12]
        table = joinpath(dirname(run3), "pjm_bus_shares.csv")
        write(table, "region,bus_id,share\nPJM_East,124,0.5\nPJM_East,125,0.5\n")
        @test redirect_stdout(() -> G.run_command(vcat(args, ["--bus-shares", table]); testing=true), devnull) == 0
        @test nb_read(run3, "loads.csv")[6:7, :share] == [0.5, 0.5]

        # --growth efs reads EFS's state files: New York's and those of each region's states
        efs = joinpath(dirname(run3), "efs")
        mkpath(efs)
        grow = Dict("NY" => (110.0, 30.0), "ISONE" => (101.0, 40.0), "PJM_East" => (120.0, 20.0),
                    "PJM_Rest" => (105.0, 25.0))                     # 2040's other and heating load, MW
        for (region, states) in ["NY" => ["NY"]; G.EFS_STATES], state in states
            other, heat = grow[region]
            rows = ["Year,LocalHourID,Sector,Subsector,LoadMW", "2018,1,Industrial,other,100",
                    "2018,1,Residential,space heating and cooling,20", "2018,1,Commercial,water heating,10",
                    "2040,1,Industrial,other,$other", "2040,1,Residential,space heating and cooling,$heat",
                    "2040,1,Commercial,water heating,11"]
            write(G.efs_path(efs, "High", "Moderate", state), join(rows, "\n") * "\n")
        end
        ny = nb_read(run3, "monthly_factors.csv").factor
        @test throws(() -> G.run_command(vcat(args, ["--growth", "efs"]); testing=true), ArgumentError,
                     "--growth efs needs --efs-dir")
        @test redirect_stdout(() -> G.run_command(vcat(args, ["--growth", "efs", "--efs-dir", efs]); testing=true),
                              devnull) == 0
        f = nb_read(run3, "monthly_factors.csv")
        growth = G.efs_growth(efs, "High", "Moderate", 2040)
        @test f.factor == G.monthly_factors(fx3.load_dir, NB_SCALING, 2001:2002; growth).factor
        @test f.factor[f.region .== "IESO"] == ny
        @test f.factor[f.region .== "ISONE"] != f.factor[f.region .== "PJM_East"]
        @test throws(() -> G.run_command(vcat(args, ["--growth", "efs", "--efs-dir", efs, "--efs-year", "2030"]);
                                         testing=true), ArgumentError, "has no year 2030")

        # --growth genx reads the case's demand (--case) and the network load of 2012 (--neighbor-load)
        gx = genx_demand_fixture(dirname(run3))
        @test throws(() -> G.run_command(vcat(args, ["--growth", "genx", "--neighbor-load", gx.load]); testing=true),
                     ArgumentError, "--growth genx needs the GenX case")
        @test throws(() -> G.run_command(vcat(args, ["--growth", "genx", "--case", gx.case]); testing=true),
                     ArgumentError, "--growth genx needs --neighbor-load")
        @test redirect_stdout(() -> G.run_command(vcat(args, ["--growth", "genx", "--case", gx.case,
                                                              "--neighbor-load", gx.load]); testing=true),
                              devnull) == 0
        @test nb_read(run3, "monthly_factors.csv").factor == G.genx_factors(gx.case, gx.load).factor
    end
end
