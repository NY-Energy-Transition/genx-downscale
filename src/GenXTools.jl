"""
    GenXTools

Tools that turn a GenX capacity-expansion solution for New York into the inputs of an ACORN production-cost run: the
generator and storage files of a run's config/gen/ (`build_run`, with `build_gas` for the gas fleet), stand-in wind
and solar series (`borrow_series`) and hourly limits on the interconnect Sources (`build_ties`). It is the Julia
version of the Python package genx_tools; on the cases checked (README, "Parity with the Python version") it writes the
same files.
"""
module GenXTools

using ArgParse
using CSV
using DataFrames
using Dates
using JSON
using Printf

"""The package's reference tables (see the README in this directory)."""
const DATA = joinpath(@__DIR__, "genx_tools", "data")

include("nprandom.jl")
include("tables.jl")
include("zones.jl")
include("genx.jl")
include("cpa.jl")
include("buses.jl")
include("acorn.jl")
include("goldbook.jl")
include("gas.jl")
include("siting.jl")
include("build.jl")
include("series.jl")
include("ties.jl")
include("cli.jl")

end
