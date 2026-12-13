# Compare two run directories file by file: julia --project=. test/parity/compare.jl <expected> <actual>
#
# Every regular file is compared byte for byte, and links by their targets. For a CSV file that differs, the largest
# absolute and relative differences between numeric fields are printed. Exits with status 1 if anything differs.

using CSV
using DataFrames

"""Paths under `root`, relative to it, of its files and links (links are not followed)."""
function entries(root::AbstractString)
    out = String[]
    for (dir, dirs, files) in walkdir(root)
        for name in vcat(files, filter(d -> islink(joinpath(dir, d)), dirs))
            push!(out, relpath(joinpath(dir, name), root))
        end
    end
    return sort(out)
end

"""The largest absolute and relative differences between the numeric fields of two CSV files of the same shape, or
a reason they can't be compared that way."""
function numeric_difference(a::AbstractString, b::AbstractString)
    x = CSV.read(a, DataFrame; stringtype=String)
    y = CSV.read(b, DataFrame; stringtype=String)
    names(x) == names(y) || return "different columns"
    nrow(x) == nrow(y) || return "$(nrow(x)) rows against $(nrow(y))"
    max_abs, max_rel, fields, other = 0.0, 0.0, 0, 0
    for c in names(x), (u, v) in zip(x[!, c], y[!, c])
        isequal(u, v) && continue
        if u isa Real && v isa Real
            fields += 1
            d = abs(Float64(u) - Float64(v))
            max_abs = max(max_abs, d)
            max_rel = max(max_rel, d / max(abs(Float64(u)), abs(Float64(v))))
        else
            other += 1
        end
    end
    return "$fields numeric fields differ (max abs $max_abs, max rel $max_rel), $other other fields differ"
end

function main(expected::AbstractString, actual::AbstractString)
    same = true
    want, have = entries(expected), entries(actual)
    for f in setdiff(want, have)
        println("missing  $f")
        same = false
    end
    for f in setdiff(have, want)
        println("extra    $f")
        same = false
    end
    for f in intersect(want, have)
        a, b = joinpath(expected, f), joinpath(actual, f)
        if islink(a) || islink(b)
            ok = islink(a) && islink(b) && readlink(a) == readlink(b)
            println(ok ? "same     $f (link)" : "DIFFERS  $f (link: $(readlink(a)) against $(readlink(b)))")
        else
            ok = read(a) == read(b)
            println(ok ? "same     $f" : "DIFFERS  $f" * (endswith(f, ".csv") ? ": $(numeric_difference(a, b))" : ""))
        end
        same &= ok
    end
    println(same ? "all $(length(want)) files identical" : "the runs differ")
    return same
end

main(ARGS[1], ARGS[2]) || exit(1)
