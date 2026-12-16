# GenX resource classes and the two capacity-table layouts (tests/test_genx.py of the Python package).

# every NY technology name in three GenX tables: the least-cost results of the inputs_p3 base study and the MGA
# combined capacity tables of inputs_p3_base and inputs_p3_HighHydrogen_CurrentPolicy
const TECHNOLOGIES = split(read(joinpath(DATA, "ny_technologies.txt"), String))

const ROWS = [("NENG_Rest_naturalgas_hframe_cc_moderate_0", 1, 900.0),
              ("NY_Z_A_natural_gas_fired_combined_cycle_1", 2, 100.0),
              ("NY_Z_C&E_naturalgas_fframe_ct_moderate_0", 4, 50.0),
              ("NY_Z_C&E_utilitypv_class1_moderate_3_m_primefarmland_1", 4, 70.0),
              ("NY_Z_J_hydrogen_hframe_cc_moderate_0", 8, 300.0)]

function case_dir()
    d = scratch()
    mkpath(joinpath(d, "results"))
    t = DataFrame(Resource=[r[1] for r in ROWS], Zone=[string(r[2]) for r in ROWS], EndCap=[r[3] for r in ROWS])
    push!(t, ("Total", "n/a", 1420.0))
    CSV.write(joinpath(d, "results", "capacity.csv"), t)
    return d
end

function mga_frame()
    parts = DataFrame[]
    for (case, it, mga, factor) in [("MGA_0.1_1", 1, "Min", 1.0), ("MGA_0.1_1", 1, "Max", 2.0),
                                    ("base", 0, "Results", 3.0)]
        push!(parts, DataFrame(Resource=[r[1] for r in ROWS], Zone=[r[2] for r in ROWS],
                               EndCap=[r[3] * factor for r in ROWS], var"case id"=case, Iter=it, MGA=mga))
    end
    return vcat(parts...)
end

function mga_table()
    path = joinpath(scratch(), "combined_capacity_multIter_p3.csv")
    CSV.write(path, mga_frame())
    return path
end

@testset "genx" begin
    @testset "every known technology has a class" begin
        classes = Dict(t => G.classify(t) for t in TECHNOLOGIES)
        @test length(TECHNOLOGIES) == 72
        @test classes["hydrogen_hframe_cc_retrofitngcc_moderate_0"] == "hydrogen"         # "other" in acorn-julia
        @test classes["respv_class1_moderate_0"] == "rooftop_pv"
        @test classes["naturalgas_hframe_cc_95_ccs_moderate_0"] == "natural_gas"
        @test classes["natural_gas_steam_turbine_1"] == "natural_gas"
        @test classes["hydroelectric_pumped_storage_1"] == "pumped_hydro"
        @test classes["small_hydroelectric_1"] == "hydro"
        @test classes["onshore_wind_turbine_1"] == "onshore_wind_existing"
        @test classes["trans_light_duty_1"] == "flexible_demand"
    end

    @testset "an unknown technology is an error" begin
        @test throws(() -> G.classify("geothermal_moderate_0"), ArgumentError, "matches no class")
    end

    @testset "a case directory keeps New York and parses zones" begin
        cap = G.read_capacity(case_dir())
        @test cap.genx_zone == ["A", "C&E", "C&E", "J"]                  # NENG and the Total row dropped
        @test cap.cls == ["natural_gas", "natural_gas", "solar_new", "hydrogen"]
        gas_mw = G.capacity_by_zone(cap, "natural_gas")
        @test gas_mw["A"] == 100.0 && gas_mw["C&E"] == 50.0 && gas_mw["K"] == 0.0 && length(gas_mw) == 8
    end

    @testset "an MGA table needs one solution" begin
        path = mga_table()
        @test throws(() -> G.read_capacity(path), ArgumentError, "matches 3 solutions")
        @test throws(() -> G.read_capacity(path; iteration=1), ArgumentError, "matches 2 solutions")
        cap = G.read_capacity(path; iteration=1, mga="Max")
        @test only(cap.EndCap[cap.resource .== "NY_Z_J_hydrogen_hframe_cc_moderate_0"]) == 600.0
        @test G.genx_gas_targets(path; scale=0.5, case_id="base")["A"] == 150.0
    end

    @testset "an MGA table saved as a workbook" begin
        path = joinpath(scratch(), "combined_capacity_multIter_p3.xlsx")
        XLSX.writetable(path, mga_frame())
        cap = G.read_capacity(path; iteration=1, mga="Max")
        @test cap == G.read_capacity(mga_table(); iteration=1, mga="Max")
    end

    @testset "a case directory rejects an MGA selection" begin
        @test throws(() -> G.read_capacity(case_dir(); iteration=0), ArgumentError, "only to a combined MGA table")
    end

    @testset "the Zone column must agree with the name" begin
        d = case_dir()
        path = joinpath(d, "results", "capacity.csv")
        t = CSV.read(path, DataFrame; types=Dict(:Zone => String))
        t.Zone[2] = "3"
        CSV.write(path, t)
        @test throws(() -> G.read_capacity(d), ArgumentError, "disagree with the Zone column")
    end

    @testset "thermal costs: heat rate times the mean fuel price, plus variable O&M" begin
        d = scratch()
        mkpath(joinpath(d, "resources"))
        mkpath(joinpath(d, "system"))
        CSV.write(joinpath(d, "resources", "Thermal.csv"),
                  DataFrame(Resource=["NY_Z_B_nuclear_1", "NY_Z_K_nuclear_nuclear_moderate_0", "NY_Z_A_other_1"],
                            Fuel=["middle_atlantic_uranium", "middle_atlantic_uranium", "no_such_fuel"],
                            Heat_Rate_MMBTU_per_MWh=[10.45, 10.0, 7.0], Var_OM_Cost_per_MWh=[2.47, 2.86, 1.0]))
        # Time_Index 0 holds CO2 intensities, not prices
        CSV.write(joinpath(d, "system", "Fuels_data.csv"),
                  DataFrame(Time_Index=0:2, middle_atlantic_uranium=[50.0, 0.8, 0.84]))
        c = G.thermal_costs(d, ["NY_Z_B_nuclear_1", "NY_Z_K_nuclear_nuclear_moderate_0"])
        @test c["NY_Z_B_nuclear_1"][1] == 10.45 && c["NY_Z_B_nuclear_1"][2] ≈ 10.45 * 0.82 + 2.47
        @test c["NY_Z_K_nuclear_nuclear_moderate_0"][2] ≈ 10.0 * 0.82 + 2.86
        @test throws(() -> G.thermal_costs(d, ["NY_Z_C&E_nuclear_1"]), ArgumentError,
                     "has no resource NY_Z_C&E_nuclear_1")
        @test throws(() -> G.thermal_costs(d, ["NY_Z_A_other_1"]), ArgumentError, "no price for NY_Z_A_other_1's fuel")
    end
end
