# EFS growth by region, from synthetic state files in the format of NYLoadModel.jl's download_efs.

"""Write one state's EFS file in `dir`: two hours a year, with each hour's load (MW) by (sector, subsector) from
`load(y)`."""
function efs_state_file(dir, state, load)
    rows = ["Year,LocalHourID,Sector,Subsector,LoadMW"]
    for y in (2018, 2040), h in 1:2, ((sector, subsector), mw) in load(y)
        push!(rows, "$y,$h,$sector,$subsector,$mw")
    end
    write(G.efs_path(dir, "High", "Moderate", state), join(rows, "\n") * "\n")
end

const RES_HEAT, RES_WATER = ("Residential", "space heating and cooling"), ("Residential", "water heating")
const COM_HEAT, LDV = ("Commercial", "space heating and cooling"), ("Transportation", "light-duty vehicles")
const INDUSTRY, COM_OTHER = ("Industrial", "other"), ("Commercial", "other")

@testset "EFS growth" begin
    dir = scratch()
    # New York: 2018 total 1,000 MW a hour, growing by other 100, res 50 (heat 30, water 20), com 20 and ev 40
    efs_state_file(dir, "NY", y -> [INDUSTRY => (y == 2018 ? 700 : 800), RES_HEAT => (y == 2018 ? 200 : 230),
                                    RES_WATER => (y == 2018 ? 50 : 70), COM_HEAT => (y == 2018 ? 40 : 60),
                                    LDV => (y == 2018 ? 10 : 50)])
    # two states of one region: 2018 total 400 + 100, growing by other 50 (industry 30, commercial other 20), ev 25
    efs_state_file(dir, "AA", y -> [INDUSTRY => (y == 2018 ? 400 : 430), LDV => (y == 2018 ? 0 : 25)])
    efs_state_file(dir, "BB", y -> [COM_OTHER => (y == 2018 ? 100 : 120), RES_HEAT => 0.0])
    g = G.efs_growth(dir, "High", "Moderate", 2040; states=["R1" => ["AA", "BB"]])
    @test g.region == ["NY", "R1"]
    @test g.base_twh ≈ [1000 * 2 / 1e6, 500 * 2 / 1e6]
    @test collect(g[1, ["other", "res", "com", "ev"]]) ≈ [0.1, 0.05, 0.02, 0.04]
    @test collect(g[2, ["other", "res", "com", "ev"]]) ≈ [0.1, 0.0, 0.0, 0.05]

    @test throws(() -> G.efs_growth(dir, "High", "Moderate", 2040; states=["R1" => ["AA", "CC"]]), ArgumentError,
                 "efs_high_moderate_cc.csv: NYLoadModel.jl's download_efs writes it")
    @test throws(() -> G.efs_growth(dir, "High", "Moderate", 2030), ArgumentError, "has no year 2030")
    @test throws(() -> G.efs_growth(dir, "High", "Moderate", 2018), ArgumentError, "are both 2018")
    # the study's regions: whole states, with no fractions, and none for IESO
    @test first.(G.EFS_STATES) == ["ISONE", "PJM_East", "PJM_Rest"]
    @test allunique(reduce(vcat, last.(G.EFS_STATES)))
end
