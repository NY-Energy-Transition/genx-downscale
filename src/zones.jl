# GenX's New York zones and the NYISO load zones each one covers.
#
# GenX models New York as eight zones (numbers 2 to 9 in its Network.csv). Two of them combine NYISO load zones: C&E
# covers C and E, and G-I covers G, H and I. A pool is named by its GenX zone and covers that zone's NYISO load zones;
# capacity that GenX places in a zone is matched or sited within its pool.

"""GenX zone number to name."""
const GENX_ZONES = Dict(2 => "A", 3 => "B", 4 => "C&E", 5 => "D", 6 => "F", 7 => "G-I", 8 => "J", 9 => "K")

"""GenX zone names in the order of their numbers."""
const GENX_ZONE_NAMES = [GENX_ZONES[z] for z in 2:9]

"""Each pool (GenX zone name) and the NYISO load zones it covers."""
const POOLS = Dict("A" => ["A"], "B" => ["B"], "C&E" => ["C", "E"], "D" => ["D"], "F" => ["F"],
                   "G-I" => ["G", "H", "I"], "J" => ["J"], "K" => ["K"])

const NYISO_ZONES = [string(c) for c in 'A':'K']

"""The pools that cover more than one NYISO zone."""
const COMBINED = Dict(k => v for (k, v) in POOLS if length(v) > 1)

"""The pool (GenX zone name) that covers a NYISO load zone."""
function pool_of(zone::AbstractString)
    for (pool, zones) in POOLS
        zone in zones && return pool
    end
    throw(KeyError("$(repr(zone)) is not a NYISO load zone"))
end
