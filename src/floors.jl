# Nuclear output floors: the lowest output, as a fraction of available capacity, that ACORN's nuclear units may run at.

default_nuclear_floors() = joinpath(DATA, "nuclear_output_floors.csv")

"""
    nuclear_floors(region, mw; path=default_nuclear_floors())

The output floors of a region's nuclear units, each a fraction of available capacity, as (practice, engineering): the
mean of the region's rows of the table at `path` (data/README.md describes the bundled one) weighted by their mw. A
row without mw stands for the rest of the region's `mw` MW of nuclear, after the rows with mw. It is an error if the
table has no row for the region, or more than one of its rows has no mw.
"""
function nuclear_floors(region::AbstractString, mw::Real; path::AbstractString=default_nuclear_floors())
    t = read_table(path; types=Dict("region" => String))
    for c in ("region", "mw", "floor_practice", "floor_engineering")
        c in names(t) || throw(ArgumentError("$path has no $c column"))
    end
    rows = t[t.region .== region, :]
    nrow(rows) > 0 || throw(ArgumentError("$path has no row for $region"))
    count(ismissing, rows.mw) <= 1 || throw(ArgumentError("$path: more than one of $region's rows has no mw"))
    rest = max(Float64(mw) - np_sum(rows.mw), 0.0)
    w = [ismissing(x) ? rest : Float64(x) for x in rows.mw]
    np_sum(w) > 0 || (w = ones(nrow(rows)))
    return (practice=np_average(rows.floor_practice, w), engineering=np_average(rows.floor_engineering, w))
end
