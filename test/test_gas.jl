# Natural-gas matching to a GenX solution, after acorn-julia (tests/test_gas.py of the Python package).

const ZONAL = Dict(z => [z] for z in ["A", "C", "E", "K"])          # one pool per zone, as acorn-julia matches

function gas_fleet_table()
    rows = [("a1", "A", 100.0, 10.0, Date(2005)), ("a2", "A", 200.0, 8.0, Date(1990)), ("a3", "A", 50.0, 12.0, missing),
            ("c1", "C", 300.0, 9.0, Date(2010)), ("e1", "E", 100.0, 9.0, Date(1970)),
            ("k1", "K", 80.0, 11.0, Date(2000)), ("o1", "A", 500.0, NaN, missing)]
    return DataFrame(Name=first.(rows), zone=[r[2] for r in rows], Pmax=[r[3] for r in rows],
                     COST_1=[r[4] for r in rows], in_service=Union{Missing, Date}[r[5] for r in rows],
                     FuelType=[n == "o1" ? "Fuel Oil 2" : "Natural Gas" for n in first.(rows)])
end

pool_row(report, pool) = report[findfirst(==(pool), report.pool), :]

@testset "gas" begin
    @testset "combined zones are split by existing gas" begin
        t = G.split_combined_zones(Dict("C&E" => 200.0, "A" => 50.0), gas_fleet_table())
        @test t["C"] ≈ 150.0 && t["E"] ≈ 50.0 && t["A"] == 50.0
    end

    @testset "highest_cost_first retires until the reduction is reached" begin
        kept, rep = G.match_gas(gas_fleet_table(), Dict("A" => 200.0, "C" => 300.0, "E" => 100.0, "K" => 80.0);
                                method="highest_cost_first", pools=ZONAL)
        # A has 350 MW, needs -150: retire a3 (cost 12, 50 MW) then a1 (cost 10, 100 MW)
        @test Set(kept.Name[kept.zone .== "A"]) == Set(["a2"])
        @test pool_row(rep, "A").units_retired == 2
        @test !("o1" in kept.Name)                                    # oil never kept
    end

    @testset "oldest_first retires undated units, then the oldest" begin
        kept, _ = G.match_gas(gas_fleet_table(), Dict("A" => 200.0); pools=ZONAL)
        # A has 350 MW against a 200 MW target: a3 (no date) is retired first, then a2 (1990); a1 (2005) stays
        @test Set(kept.Name[kept.zone .== "A"]) == Set(["a1"])
    end

    @testset "a combined zone retires across its zones by age" begin
        kept, rep = G.match_gas(gas_fleet_table(), Dict("C&E" => 300.0);
                                pools=Dict("C&E" => ["C", "E"], "A" => ["A"], "K" => ["K"]))
        # C&E has 400 MW against a 300 MW target: e1 (1970, zone E) is older than c1 (2010, zone C)
        @test Set(kept.Name[in(["C", "E"]).(kept.zone)]) == Set(["c1"])
        @test pool_row(rep, "C&E").kept_mw_by_zone == "C 300; E 0"
        # acorn-julia's split (C 225, E 75) retires both units: each zone has one unit, and cutting 75 MW from C or
        # 25 MW from E retires it
        t = G.split_combined_zones(Dict("C&E" => 300.0), gas_fleet_table())
        kept, _ = G.match_gas(gas_fleet_table(), Dict(z => t[z] for z in ["C", "E"]); pools=ZONAL)
        @test sum(kept.Pmax[in(["C", "E"]).(kept.zone)]; init=0.0) == 0
    end

    @testset "targets must name pools" begin
        @test_throws AssertionError G.match_gas(gas_fleet_table(), Dict("C" => 300.0))   # C is part of the C&E pool
    end

    @testset "overshoot matches acorn-julia" begin
        kept, _ = G.match_gas(gas_fleet_table(), Dict("A" => 300.0); method="highest_cost_first", pools=ZONAL)
        @test Set(kept.Name[kept.zone .== "A"]) == Set(["a1", "a2"])     # need -50: a3 (50 MW) exactly
        kept, _ = G.match_gas(gas_fleet_table(), Dict("A" => 320.0); method="highest_cost_first", pools=ZONAL)
        @test sum(kept.Pmax[kept.zone .== "A"]) == 300                   # need -30: retiring a3 overshoots by 20
    end

    @testset "duplication covers a shortfall with unique names" begin
        kept, rep = G.match_gas(gas_fleet_table(), Dict("K" => 250.0); seed=1, pools=ZONAL)
        k = kept[kept.zone .== "K", :]
        @test sum(k.Pmax) >= 250 && allunique(k.Name)
        @test pool_row(rep, "K").units_duplicated == 3                   # 80 + 3 x 80 >= 250
    end

    @testset "scale zero retires all gas" begin
        kept, _ = G.match_gas(gas_fleet_table(), Dict(z => 0.0 for z in ["A", "C", "E", "K"]); pools=ZONAL)
        @test nrow(kept) == 0
    end

    @testset "the default fleet reads and maps to ACORN's columns" begin
        f = G.read_fleet()
        @test nrow(f) == 227 && allunique(f.Name)
        @test "zone" in names(f) && "bus_id" in names(f)
        # the fitted no-load terms are kept, negative ones included
        @test f.HeatRateLM_0 == G.read_table(joinpath(G.DATA, "existing_thermal_fleet.csv")).HeatRateLM_0
        @test (count(<(0), f.HeatRateLM_0), count(>(0), f.HeatRateLM_0)) == (38, 83)
    end

    @testset "names compared as Python's difflib compares them" begin
        @test G.sequence_ratio("abcd", "bcde") == 0.75
        @test G.sequence_ratio("Jamestown 5", "Jamestown 6") == 2 * 10 / 22
    end

    @testset "in-service dates from the Gold Book" begin
        f = G.add_in_service(G.read_fleet())
        date(name) = only(f.in_service[f.Name .== name])
        @test date("Independence") == Date(1994, 11, 1)              # through the PTID alias table
        @test date("Jamestown 5") == Date(1951, 8, 1)                # PTID 1658 covers Jamestown 5 and 6: by name
        @test date("Jamestown 6") == Date(1968, 8, 1)
        @test ismissing(date("Binghamton (RET - 1/9/18)"))           # retired 2018, not in the 2026 Gold Book
    end
end
