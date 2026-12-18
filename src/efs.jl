# The growth of each neighbor region's load in an EFS scenario (NREL's Electrification Futures Study), for the monthly
# load factors' "efs" growth (`monthly_factors`). EFS gives hourly load by state, sector and subsector in 2012 weather,
# for 2018 and the model years 2020, 2024, 2030, 2040 and 2050. This file reads one scenario's profiles state by state,
# in the files that NY-Energy-Transition/NYLoadModel.jl's `download_efs` writes from EFS's zips:
# efs_<electrification>_<technology>_<state>.csv, with columns Year, LocalHourID, Sector, Subsector and LoadMW.
#
# A region is a set of whole states (`EFS_STATES`): ISO-NE's six states, and for GenX's two PJM zones the states that
# lie mostly in each, with no fractions of states. IESO has no EFS profiles: EFS covers the 48 contiguous states,
# without Canada and without the District of Columbia, which has no rows of its own in EFS's files.

"""The states (postal codes) whose EFS profiles stand for each neighbor region. PJM_East is New Jersey, Delaware and
Maryland (and the District of Columbia, which EFS does not list separately); PJM_Rest is Pennsylvania, Ohio, West
Virginia, Virginia and Illinois. IESO has none."""
const EFS_STATES = ["ISONE" => ["CT", "MA", "ME", "NH", "RI", "VT"], "PJM_East" => ["NJ", "DE", "MD"],
                    "PJM_Rest" => ["PA", "OH", "WV", "VA", "IL"]]

"""EFS's base year, from which growth is measured."""
const EFS_BASE_YEAR = 2018

"""The EFS subsectors of the components of New York's load scaling, as NYLoadModel.jl's `EFS_END_USES` groups them:
res and com are the residential and commercial heat pumps' end uses, ev light-duty vehicles. Every other subsector is
other, whose growth the baseline's level stands for."""
const EFS_COMPONENTS = Dict(("Residential", "space heating and cooling") => "res",
                            ("Residential", "water heating") => "res",
                            ("Commercial", "space heating and cooling") => "com",
                            ("Commercial", "water heating") => "com",
                            ("Transportation", "light-duty vehicles") => "ev")

"""A state's file of EFS profiles in `dir`, as NYLoadModel.jl's `download_efs` names it."""
efs_path(dir::AbstractString, electrification::AbstractString, technology::AbstractString, state::AbstractString) =
    joinpath(dir, "efs_$(lowercase(electrification))_$(lowercase(technology))_$(lowercase(state)).csv")

"""
    efs_energy(path, years)

Annual energy (TWh) of one state's EFS profiles in each of `years`, by component (other, res, com, ev): a Dict keyed
by (year, component). A year the file lacks is an error.
"""
function efs_energy(path::AbstractString, years)
    isfile(path) || throw(ArgumentError("no $path: NYLoadModel.jl's download_efs writes it from EFS's zip"))
    f = CSV.File(path; select=["Year", "Sector", "Subsector", "LoadMW"],
                 types=Dict("Year" => Int, "Sector" => String, "Subsector" => String, "LoadMW" => Float64))
    total = Dict((Int(y), c) => 0.0 for y in years for c in ("other", "res", "com", "ev"))
    seen = Set{Int}()
    for r in f
        r.Year in years || continue
        push!(seen, r.Year)
        k = (r.Year, get(EFS_COMPONENTS, (r.Sector, r.Subsector), "other"))
        total[k] += r.LoadMW
    end
    absent = setdiff(Int.(years), seen)
    isempty(absent) || throw(ArgumentError("$path has no year $(join(sort(absent), ", "))"))
    return Dict(k => v / 1e6 for (k, v) in total)
end

"""
    efs_growth(dir, electrification, technology, year; base_year=EFS_BASE_YEAR, states=EFS_STATES)

The growth of New York's and each neighbor region's load in one EFS scenario, from `base_year` to `year`, by
component. Reads each state's profiles from `dir` (`efs_path`): New York's and those of the regions in `states`
(pairs of region and states, `EFS_STATES` by default), each region summed over its states. Returns a DataFrame with
columns region (NY first, then the regions in order), base_twh (the region's EFS energy in `base_year`) and other,
res, com and ev: each component's increase in energy from `base_year` to `year`, as a fraction of the region's total
in `base_year` (`EFS_COMPONENTS` gives the components).
"""
function efs_growth(dir::AbstractString, electrification::AbstractString, technology::AbstractString, year::Integer;
                    base_year::Integer=EFS_BASE_YEAR, states=EFS_STATES)
    year == base_year && throw(ArgumentError("the EFS year and the base year are both $year"))
    rows = DataFrame(region=String[], base_twh=Float64[], other=Float64[], res=Float64[], com=Float64[],
                     ev=Float64[])
    for (region, sts) in ["NY" => ["NY"]; collect(states)]
        e = [efs_energy(efs_path(dir, electrification, technology, s), (base_year, year)) for s in sts]
        energy(y, c) = sum(x[(y, c)] for x in e)
        base = sum(energy(base_year, c) for c in ("other", "res", "com", "ev"))
        push!(rows, (region, base, [(energy(year, c) - energy(base_year, c)) / base for c in
                                    ("other", "res", "com", "ev")]...))
    end
    return rows
end
