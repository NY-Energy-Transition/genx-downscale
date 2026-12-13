# Stand-in hourly series for a run written by build_run, until the weather repository computes them from weather.

"""The reference-run config file of each kind of unit that needs a series, and the series file it reads."""
const SERIES_FILES = ["wind_config.csv" => "wind", "solar_upv_config.csv" => "solar", "solar_dpv_config.csv" => "solar"]

"""The first field of a CSV file's header, as written (CSV.jl names an empty one Column1)."""
first_header(path::AbstractString) = String(split(readline(path), ",")[1])

"""
    borrow_series(run, reference, timeseries, years, out_dir)

Stand-in wind and solar series for a run written by `build_run`.

ACORN looks up each wind, solar and hydro unit's capacity-factor series by Name in wind_<year>.csv, solar_<year>.csv
and hydro_<year>.csv of its TIMESERIES_DIR. New units from `build_run` have names those files lack. For each wind and
solar unit in sites.csv, this copies the series of the reference-run unit of the same kind (wind_config,
solar_upv_config or solar_dpv_config) that is nearest by great-circle distance, choosing among reference units in the
same pool when the pool has any. The copied series is for the reference unit's site, not the new one; it only lets a
run go ahead. Hydro units keep the reference run's names, so hydro_<year>.csv is linked as it is.

Writes <out_dir>/wind_<year>.csv and solar_<year>.csv with one column per unit of the new run, links every other file
of `timeseries` into `out_dir`, and writes <out_dir>/borrowed_series.csv (unit, the reference unit whose series it
copies, distance in km). Returns that table.
"""
function borrow_series(run::AbstractString, reference::AbstractString, timeseries::AbstractString, years,
                       out_dir::AbstractString)
    mkpath(out_dir)
    sites = read_table(joinpath(run, "config", "gen", "sites.csv"); types=Dict("pool" => String, "zone" => String))
    years = [y isa Integer ? Int(y) : parse(Int, y) for y in years]
    written = Set("$(kind)_$(y).csv" for kind in unique(last.(SERIES_FILES)) for y in years)
    for name in readdir(timeseries)
        target = joinpath(out_dir, name)
        if !(name in written) && !startswith(name, ".") && !ispath(target)
            symlink(realpath(joinpath(timeseries, name)), target)
        end
    end
    mapping = DataFrame(Name=String[], file=String[], config=String[], borrowed=String[], km=Float64[])
    for (config, kind) in SERIES_FILES
        ref = read_table(joinpath(reference, "config", "gen", config); types=Dict("zone" => String))
        ref.pool = pool_of.(pystr.(ref.zone))
        for u in eachrow(sites[pystr.(sites.config) .== config, :])
            cand = ref[ref.pool .== u.pool, :]
            nrow(cand) == 0 && (cand = ref)
            d = [haversine_km(u.latitude, u.longitude, lat, lon) for (lat, lon) in zip(cand.latitude, cand.longitude)]
            i = argmin(d)
            push!(mapping, (u.Name, kind, config, string(cand.Name[i]), d[i]))
        end
    end
    for y in years, kind in sort(unique(last.(SERIES_FILES)))
        path = joinpath(timeseries, "$(kind)_$(y).csv")
        src = read_series(path)
        m = mapping[mapping.file .== kind, :]
        absent = sort(setdiff(unique(m.borrowed), names(src)))
        isempty(absent) || throw(ArgumentError("$(kind)_$(y).csv has no series for reference units " *
                                               "$(absent[1:min(5, end)])"))
        out = DataFrame(first_header(path) => src[!, 1])
        for r in eachrow(m)
            out[!, r.Name] = src[!, r.borrowed]
        end
        write_table(joinpath(out_dir, "$(kind)_$(y).csv"), out)
    end
    write_table(joinpath(out_dir, "borrowed_series.csv"), mapping; float_format="%.1f")
    println("wrote stand-in wind and solar series for $(nrow(mapping)) units in $out_dir (median distance to the " *
            "borrowed site $(pyformat("%.0f", median_of(mapping.km))) km, max " *
            "$(pyformat("%.0f", isempty(mapping.km) ? NaN : maximum(mapping.km))) km)")
    return mapping
end

"""The median, as pandas computes it (NaN for no values)."""
function median_of(x::AbstractVector)
    v = sort(Float64.(x))
    n = length(v)
    n == 0 && return NaN
    return isodd(n) ? v[(n + 1) ÷ 2] : (v[n ÷ 2] + v[n ÷ 2 + 1]) / 2
end
