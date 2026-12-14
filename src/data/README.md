Reference data for the package's functions (files in `src/`).

- `existing_thermal_fleet.csv`: `Data/clcpa2040/config/thermal_config.csv` from NatLabRockies/nygrid2sienna (commit
  cbf9ca0; BSD 3-Clause, Copyright (c) 2018, 2023 Alliance for Sustainable Energy, LLC and The Regents of the
  University of California): the 227 existing NY thermal units with heat rates, ramps and buses of the reduced
  NYgrid network that ACORN uses. Used by `gas.jl`.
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
