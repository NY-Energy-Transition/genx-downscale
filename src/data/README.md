Reference data for the package's functions (files in `src/`).

- `existing_thermal_fleet.csv`: `Data/clcpa2040/config/thermal_config.csv` from NatLabRockies/nygrid2sienna (commit
  cbf9ca0; BSD 3-Clause, Copyright (c) 2025 Alliance for Sustainable Energy, LLC): the 227 existing NY thermal units
  with heat rates, ramps and buses of the reduced NYgrid network that ACORN uses. Used by `gas.jl`.
- `retired_generators_2025.csv`: PTIDs nygrid2sienna marks unavailable in its 2040 cases (same source). Optional
  input to `gas --pre-retire`.
- `goldbook_2026_in_service.csv`: zone, PTID, station-unit name and in-service date of the 688 units read from Table
  III-2 (III-2a and III-2b) of NYISO's 2026 Load & Capacity Data report (Gold Book,
  https://www.nyiso.com/load-capacity-data-report-gold-book-), read from `pdftotext -layout` output by
  `goldbook.jl`. By default (`--method oldest_first`), `gas.jl` retires gas units in order of these dates.
- `goldbook_ptid_aliases.csv`: fleet PTIDs whose plants the 2026 Gold Book lists under other PTIDs (Independence,
  Bethlehem, Saranac and Lockport unit by unit; Fortistar and KIAC as behind-the-meter units), each mapped to the PTID
  of the plant's first unit (every unit of these plants has the same in-service date). With these, 107 of the 111 gas
  units in `existing_thermal_fleet.csv` have a date. The other four (Arthur Kill Cogen, Binghamton, Nassau Energy,
  Ravenswood 01) are not in Table III-2. All four are in `retired_generators_2025.csv`; the 2026 Gold Book lists
  Arthur Kill Cogen as deactivated on 2024-03-02, and Binghamton's fleet name records its retirement (1/9/18).
- `genx_tie_map.csv`: which GenX external lines feed each ACORN interconnect Source, for `ties.jl`. Drafted for
  the least-cost solution of the inputs_p3 base study; check it before using another GenX network.
- `genx_line_map.csv`: for each line of GenX's `Network.csv` in the inputs_p3 base study, the ACORN interface (by
  the `zones` label of nygrid2sienna's table) or interconnect Source that its new capacity widens, or `none` for a line
  ACORN doesn't model; for `transmission.jl`. The PJM shares are `genx_tie_map.csv`'s. Check it before using another
  GenX network.
- `interface_limits_2030.csv`: `Data/clcpa2040/config/interfaceflow_limits_2030.csv` from nygrid2sienna (same
  source and license as `existing_thermal_fleet.csv`), interfaces 1 to 12, in ACORN's columns (`index`, `rating_lb`,
  `rating_ub`, `zones`), with ACORN's interface 13 (its K-J branch, ±175 MW) added. `transmission.jl` adds GenX's
  builds to these limits.
- `existing_nuclear.csv`: the four existing NY nuclear units (Ginna, FitzPatrick, Nine Mile Point 1 and 2) as
  ACORN's `runs/test_run/config/gen/nuclear_config.csv` has them (commit f1d2d07 of NY-Energy-Transition/ACORN.jl),
  with each unit's PTID added from `goldbook_2026_in_service.csv`. `siting.jl` retires them oldest first, by their
  in-service dates in that file.
- `offshore_sites.csv`: the offshore wind projects whose points of interconnection (POIs) are in zones J and K, one
  row per project or project phase, for `siting.jl`. `build` splits each GenX pool's offshore wind over the pool's
  rows in proportion to `mw`, places each row's unit at `bus_id` and gives it the row's `latitude` and `longitude`
  for the weather series. Written for this package on 2026-12-14 from the sources below; the `source` column says
  which source gives each row's POI and `mw`.
  - `latitude`, `longitude`: the area-weighted centroid of the lease area, computed on a local equirectangular
    projection, from BOEM's Offshore Wind Lease Outlines layer
    (https://services7.arcgis.com/G5Ma95RzqJRPKsWL/ArcGIS/rest/services/Wind_Lease_Boundaries__BOEM_/FeatureServer/8,
    last edited 2025-08-05). Some leases also have small polygons for export-cable easements, so the centroid is of
    each lease's largest polygon. Empire Wind 1 and 2 share lease OCS-A 0512, so their centroids are those of the
    phase 1 and phase 2 areas in BOEM's Project Phase Areas layer
    (https://services7.arcgis.com/G5Ma95RzqJRPKsWL/arcgis/rest/services/Offshore_Wind_Proposed_Projects_Phase_Areas/FeatureServer/0,
    last edited 2024-12-05). That layer doesn't divide Community Offshore Wind's lease (OCS-A 0539), so both of its
    phases have the lease's centroid.
  - `poi`: BOEM's Proposed or Installed Cable Interconnections layer
    (https://services7.arcgis.com/G5Ma95RzqJRPKsWL/ArcGIS/rest/services/Offshore_Wind_-_Proposed_or_Installed_Cable_Interconnections/FeatureServer,
    last edited 2024-10-09) for Empire Wind 1 (Gowanus) and 2 (Barrett), Sunrise Wind (Holbrook) and South Fork Wind
    (East Hampton); BOEM's Proposed or Installed Offshore Landings layer (same service root,
    `Offshore_Wind_-_Proposed_or_Installed_Offshore_Landings`, last edited 2024-11-08) for Beacon Wind 1 (Astoria;
    that layer swaps the latitude and longitude fields of Beacon Wind's rows); Attentive Energy's public executive
    summary for NYSERDA's 2024 solicitation, ORECRFP24-1 (Rainey 345 kV); RWE and National Grid's press release of
    2024-10-18 (Community Offshore Wind: phase 1 at Vinegar Hill, Brooklyn, phase 2 at E.F. Barrett, Island Park);
    and Vineyard Offshore's NY3 bid and its later public interconnection plan (Excelsior Wind: East Garden City, later
    called Uniondale; both are in Nassau County).
  - `mw`: NYSERDA's award of 2024-02-29 in its fourth solicitation (Empire Wind 1, 810 MW; Sunrise Wind, 924 MW);
    NYSERDA's announcement of 2024-03-14 (South Fork Wind, 132 MW); NYSERDA's 2020 solicitation award (Beacon Wind 1,
    1,230 MW); BOEM's cable interconnections layer (Empire Wind 2, 1,260 MW); Attentive Energy's ORECRFP24-1
    summary (1,275 MW); NYSERDA's provisional NY3 award of 2023-10-24 (Excelsior Wind, 1,314 MW). Community Offshore
    Wind bid 2.8 GW in two phases; the split between them isn't public, so each row has half (1,400 MW).
  - `status`: as of 2026-12-14. NYSERDA ended its 2024 solicitation (NY5) on 2026-02-13 without awards, made no
    final awards in its 2022 solicitation (NY3), and agreed with the developers to end the contracts of Empire Wind 2
    (announced 2024-01-03) and Beacon Wind 1 (effective 2024-01-22). The table keeps these projects: in zone J only
    Empire Wind 1 (810 MW) has a contract, GenX's least-cost solution builds 6,048.7 MW there, and these are the
    leases with POIs proposed in New York.
  - `bus_id`: the ACORN bus of the POI in the reduced NYgrid network (test_run's `bus_config.csv`). Zone J has two
    buses: 81 (GOETHALS, the 345 kV bus that the New Jersey ties feed) and 82 (AK-3, the J bus with a branch to Long
    Island's bus 79). Brooklyn POIs go to 81 (the Goethals-Gowanus 345 kV cables feed Gowanus) and Queens POIs to 82.
    Zone K has two buses: 79 (RAV A-3, where the network's Neptune link ends; for Nassau POIs) and 80 (NORTHPORT,
    where the network's combined Northport-Norwalk and Cross-Sound Cable link, `NPX1385CSC`, ends; for Suffolk POIs).
    The buses' coordinates in `bus_config.csv` are approximate: the nearest bus to Gowanus by those coordinates is 82.

  BOEM's GIS data are works of the US federal government, in the public domain
  (https://www.boem.gov/renewable-energy/mapping-and-data/renewable-energy-gis-data). NYSERDA's site refused
  automated downloads on 2026-12-14, so NYSERDA's documents were read through search-engine summaries of them rather
  than in full; the summaries gave the figures above.
