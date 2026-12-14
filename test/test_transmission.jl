# add_transmission: a GenX solution's builds widen the reference run's limits.

"""A reference run with nygrid2sienna's 2040 interface table and the test interconnects, a GenX Network.csv and a
combined expansion table of two solutions, in a scratch directory. Returns (run, network, expansion)."""
function transmission_fixture()
    dir = scratch()
    grid = mkpath(joinpath(dir, "ref", "config", "grid"))
    # the 2040 limits; the 2030 table that add_transmission starts from has E-G 2300 and I-J 4350
    lim2040 = replace(read(G.default_interface_limits(), String), "6,-1600,2300,E-G" => "6,-1600,3300,E-G",
                      "10,-9999,4350,I-J" => "10,-9999,5172,I-J")
    write(joinpath(grid, "interfaceflow_limits.csv"), lim2040)
    cp(joinpath(DATA, "external_interconnects.csv"), joinpath(grid, "external_interconnects.csv"))
    write(joinpath(dir, "Network.csv"), """
        Network_zones,Network_Lines,transmission_path_name,Line_Max_Flow_MW
        z1,6,NY_Z_A_to_PJM_Rest,550
        z2,10,NY_Z_C&E_to_NY_Z_G-I,1600
        z3,13,NY_Z_G-I_to_NY_Z_J,5400
        z4,16,NY_Z_K_to_PJM_East,660
        z5,17,PJM_East_to_PJM_Rest,9980
        z6,20,HQ_to_NY_Z_J,0
        z7,99,Unmapped_line,100
        z8,,,
        """)
    rows = ["Line,New_Trans_Capacity,Cost_Trans_Capacity,case id,Iter,MGA"]
    for (line, min, max) in [(6, 100, 0), (10, 999.99999, 0), (13, 2.4e-5, 0), (16, 53, 0), (17, 798, 0), (20, 1250, 0),
                             (99, 0, 40)]
        push!(rows, "$line,$min,0,MGA_0.1_1,1,Min", "$line,$max,0,MGA_0.1_1,1,Max")
    end
    write(joinpath(dir, "expansion.csv"), join(rows, "\n") * "\n")
    return joinpath(dir, "ref"), joinpath(dir, "Network.csv"), joinpath(dir, "expansion.csv")
end

limits(out) = G.read_table(joinpath(out, "config", "grid", "interfaceflow_limits.csv"))
interconnects(out) = G.read_table(joinpath(out, "config", "grid", "external_interconnects.csv"))

@testset "transmission" begin
    run, network, expansion = transmission_fixture()
    out = joinpath(dirname(run), "out")
    quiet(f) = redirect_stdout(f, devnull)

    report = quiet(() -> G.add_transmission(expansion, run, out; network, mga="Min"))
    lim = limits(out)
    @testset "interfaces widen both ways from the 2030 limits, unlimited bounds stay" begin
        @test nrow(lim) == 14
        @test Tuple(lim[lim.zones .== "E-G", [:rating_lb, :rating_ub]][1, :]) == (-2600.0, 3300.0)
        @test Tuple(lim[lim.zones .== "E-F+E-G", [:rating_lb, :rating_ub]][1, :]) == (-4400.0, 6650.0)
        # 2.4e-5 MW rounds to 0, and -9999 is unlimited
        @test Tuple(lim[lim.zones .== "I-J", [:rating_lb, :rating_ub]][1, :]) == (-9999.0, 4350.0)
        @test Tuple(lim[lim.zones .== "K-J", [:rating_lb, :rating_ub]][1, :]) == (-175.0, 175.0)
    end
    @testset "PJM_East to PJM_Rest: GenX's existing plus new capacity" begin
        @test Tuple(lim[lim.zones .== "PJM_East-PJM_Rest", [:index, :rating_lb, :rating_ub]][1, :]) ==
              (14, -10778.0, 10778.0)
    end
    @testset "or from another table on the same interfaces" begin
        own = joinpath(dirname(run), "own")
        quiet(() -> G.add_transmission(expansion, run, own; network, mga="Min",
                                       interface_limits=joinpath(run, "config", "grid", "interfaceflow_limits.csv")))
        l = limits(own)
        @test Tuple(l[l.zones .== "E-G", [:rating_lb, :rating_ub]][1, :]) == (-2600.0, 4300.0)
        other = joinpath(dirname(run), "other.csv")
        write(other, "index,rating_lb,rating_ub,zones\n6,-1600,2300,E-G\n")
        @test throws(() -> G.add_transmission(expansion, run, own; network, mga="Min", interface_limits=other),
                     ArgumentError, "list different interfaces")
    end
    ext = interconnects(out)
    row(name, bus) = ext[(ext.name .== name) .& (ext.bus_id .== bus), :][1, :]
    @testset "interconnects: added in shares, or set to GenX's total" begin
        @test (row("PJM_HVDC_Neptune", 79).if_min_mw, row("PJM_HVDC_Neptune", 79).if_max_mw) == (-713.0, 713.0)
        @test row("PJM", 66).if_max_mw ≈ 315 + 0.323077 * 100
        @test row("PJM", 67).if_min_mw ≈ -(660 + 0.676923 * 100)
        @test (row("PJM", 75).if_min_mw, row("PJM", 75).if_max_mw) == (-2000.0, 2000.0)  # Ramapo: no PJM_Rest share
        @test (row("HQ_J", 81).if_min_mw, row("HQ_J", 81).if_max_mw) == (-1250.0, 1250.0)
        @test row("PJM_HTP_VFT", 81).if_max_mw == 1320
        @test ext.border_branches[1] == "29-37,35-73"
    end
    @testset "the report lists each limit a built line reaches" begin
        @test sort(unique(report.line)) == [6, 10, 16, 17, 20]
        @test nrow(report) == 7                       # line 6 reaches two PJM rows and line 10 two interfaces
        @test only(report[report.line .== 17, :table]) == "interface"
        @test only(report[report.line .== 17, :change_mw]) == 798.0
        @test only(report[report.line .== 20, :change_mw]) == 0.0
        @test isfile(joinpath(out, "config", "grid", "transmission_expansion.csv"))
    end
    @testset "building again starts from the reference run" begin
        quiet(() -> G.add_transmission(expansion, run, out; network, mga="Min"))
        @test limits(out) == lim
    end
    @testset "a total of 0 MW closes the interconnect" begin
        maxout = joinpath(dirname(run), "max")
        map_ = joinpath(dirname(run), "map.csv")
        write(map_, read(G.default_line_map(), String) * "Unmapped_line,none,,,0,\n")
        quiet(() -> G.add_transmission(expansion, run, maxout; network, mga="Max", line_map_path=map_))
        x = interconnects(maxout)
        @test x[x.name .== "HQ_J", :if_max_mw] == [0.0]
        l = limits(maxout)                                  # and no build keeps GenX's existing capacity
        @test Tuple(l[l.zones .== "PJM_East-PJM_Rest", [:rating_lb, :rating_ub]][1, :]) == (-9980.0, 9980.0)
    end
    @testset "errors" begin
        @test throws(() -> G.add_transmission(expansion, run, joinpath(dirname(run), "e"); network, mga="Max"),
                     ArgumentError, "Unmapped_line gains 40.0 MW")
        @test throws(() -> G.add_transmission(expansion, run, run; network, mga="Min"), ArgumentError,
                     "must differ from the reference run")
        @test throws(() -> G.add_transmission(expansion, run, out; mga="Min"), ArgumentError, "network")
        @test throws(() -> G.add_transmission(expansion, run, out; network), ArgumentError, "matches 2 solutions")
    end
end

@testset "command line: build takes --transmission and --network" begin
    a = G.parse_args(["build", "--genx", "g", "--run", "r", "--out", "o", "--transmission", "t", "--network", "n"],
                     G.cli_settings(; testing=true))["build"]
    @test (a["transmission"], a["network"]) == ("t", "n")
    @test a["interface-limits"] == G.default_interface_limits()
    @test a["offshore-sites"] == G.default_offshore_sites()
end
