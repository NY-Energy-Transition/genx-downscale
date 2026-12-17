# genx-tools

Tools, in the Julia package GenXTools, that turn a GenX capacity-expansion solution for New York into the inputs of an
[ACORN](https://github.com/NY-Energy-Transition/ACORN.jl) production-cost run. Until 2026-12-13 they were the Python
package `genx_downscale` (renamed `genx_tools` that day), in a repository named genx-downscale. Commit 92ee7df has the
last Python version; on the cases in Parity with the Python version, the Julia version writes the same files, apart
from the departures listed there.

## Purpose

GenX plans capacity for eight New York zones (two of them, C&E and G-I, combine NYISO load zones). In the rest of this
README, a pool is named by its GenX zone and covers that zone's NYISO load zones. ACORN.jl dispatches individual units
at the buses of a reduced NYgrid network; it implements ACORN, a model of the New York State power system, in Sienna.
This package covers the capacity side of that translation (which units a run has, their size, zone and bus) and the
hourly limits on ACORN's interconnect Sources. For runs that represent ISO-NE, PJM and IESO by their own load and
generators on their external buses rather than as Sources (the `"neighbors": "nodes"` option of ACORN.jl v0.2.0 and
later), it also writes those regions' generators, each region's load shares over its buses, and the monthly factors by
which ACORN scales their load. Hourly series that depend on weather (wind and solar capacity factors, hydro, load) are
to come from a separate repository, which will read the site list (`sites.csv`) that `build` writes. Until then,
`series` gives each wind and solar unit the series of the nearest unit of the same kind in the reference run (the ACORN
run a new run starts from, such as `test_run`), so that a run can go ahead.

### Differences from acorn-julia

The package follows acorn-julia's coupling of GenX to ACORN
([srikrishnan-lab/acorn-julia](https://github.com/srikrishnan-lab/acorn-julia), `src/python/prepare_inputs.py` and
the `runs/*/construct_inputs.ipynb` notebooks), with these differences:
- every random step takes a seed;
- every GenX technology has a named class, and an unknown one is an error (acorn-julia's `resource_mapping` puts
  hydrogen, rooftop PV and three of GenX's five flexible-demand technologies in "other", and its notebook builds no
  inputs from these or from its water_heating and transportation classes). Here hydrogen gets units and rooftop PV
  counts as distributed solar;
- gas units are retired oldest first, by NYISO Gold Book in-service date, across each GenX zone (C&E and G-I as one
  pool each). acorn-julia retires the highest-cost units after splitting the combined zones by existing gas capacity;
  both are available (`--method highest_cost_first`, `--split-combined`);
- a gas unit is retired only if retiring it brings its pool's gas capacity closer to GenX's, so a pool keeps a large
  unit when retiring it would leave the pool further below GenX's capacity than keeping it leaves the pool above.
  acorn-julia retires units until the retired capacity covers the excess, so the last unit it retires can take the pool
  below GenX's capacity by up to that unit's size. Where GenX has more gas than a pool's units, units are drawn at
  random and a drawn unit is copied only if that brings the pool closer to GenX's capacity. acorn-julia copies drawn
  units until the shortfall is covered, so the last copy can take the pool above GenX's capacity by up to that unit's
  size;
- for new onshore wind and utility solar, each candidate project area (CPA) of a cluster that lies in New York
  becomes a site, and the cluster's New York CPAs are scaled to sum to its capacity; acorn-julia keeps only the first
  CPA of each utility solar cluster, so the whole cluster sits at one point, and builds no new onshore wind;
- the nearest bus is found by great-circle distance with latitude and longitude in the right order, and a pool with
  no bus is an error (acorn-julia uses Euclidean distance on longitude and latitude, and drops such sites silently);
- units sit at bus coordinates rather than at random points inside zone polygons (wind and solar placed from CPAs
  take the capacity-weighted centroid of their CPAs as coordinates for the weather series), so the package does not
  need geopandas or the NYISO zone shapefile;
- it reads a GenX case directory as well as the combined table of an MGA (modeling to generate alternatives) study.

## Journal reference

There is no journal article on the package yet.

## Data reference

The package reads GenX results and an ACORN run; neither is in this repository. It includes six reference tables, in
`src/data/`.

### GenX results

`build`, `gas` and `neighbors` take `--genx`, either

- a GenX case directory, whose `results/capacity.csv` holds one solution (e.g. the least-cost run), or
- an MGA study's combined table (`MGA_Combined_Results/combined_capacity_multIter_p3.csv`, or one of acorn-julia's
  `Combined_Capacity_*.xlsx` workbooks, which need XLSX.jl; see Dependencies), with the solution chosen by
  `--case-id`, or by `--iter` and `--mga` (`Min`, `Max`, or `Results` for the least-cost run at `--iter 0`).
  Given neither `--mga` nor `--case-id`, `neighbors` takes the least-cost run.

`build --cpa` takes GenX's CPA downscaling table (`MGA_Combined_Results/CPA_downscaled_capacity_<p>.csv`, or
acorn-julia's `Selected_CPA_*.csv`). The table holds several solutions under an undocumented `iter` column; `build`
uses the iter whose cluster capacities match the chosen solution.

`ties` takes a GenX case directory and reads its `results/flow.csv`, `results/power_balance.csv`,
`system/Network.csv` and `system/Demand_data.csv`.

`build --transmission` takes GenX's transmission builds: a case directory (`results/network_expansion.csv`), that
file, or an MGA study's `MGA_Combined_Results/combined_network_expansion_multIter_p3.csv`, with the solution chosen by
the same options as `--genx`. When `--transmission` is a file rather than a case directory, `--network` gives GenX's
`Network.csv` or the case directory that holds it.

In [vsrikrish/ny-energy-transition](https://github.com/vsrikrish/ny-energy-transition), the repository of experiments
that use the package, `workflow/get_genx.sh` copies the least-cost Current Policy case and the study's MGA tables from
two shared Google Drive folders.

### ACORN run

`build`, `series`, `ties` and `neighbors` read an ACORN run directory, which holds `simulation.json` and
`config/{gen,grid,load}/`. A run's hourly series are in a separate directory (ACORN's `time_series/<climate>/`, or
the one `series` writes), one file per series and year (`load_baseline_1983.csv`, `hydro_1983.csv`, ...), 8760 rows
on the 2019 calendar in UTC. `build` and `gas` read ACORN's weekly fuel prices
(`time_series/fuelPriceWeekly_2023.csv`) with `--fuel-prices`. `neighbors` reads New York's baseline, ResStock and
ComStock load series for each year of `--years` from `--load-dir`, for its monthly load factors. `build
--transmission` finds interfaces by the `zones` column of the reference run's `config/grid/interfaceflow_limits.csv`,
a column that ACORN's `test_run` table, taken from nygrid2sienna, has.

### Data included in the package

| File in `src/data/` | Contents | Source |
|---|---|---|
| `existing_thermal_fleet.csv` | the 227 existing NY thermal units, with heat rates, ramps and buses of the reduced NYgrid network (used by `gas`) | `Data/clcpa2040/config/thermal_config.csv` of [NatLabRockies/nygrid2sienna](https://github.com/NatLabRockies/nygrid2sienna), commit cbf9ca0 (BSD 3-Clause) |
| `retired_generators_2025.csv` | PTIDs that nygrid2sienna marks unavailable in its 2040 cases (optional input to `gas --pre-retire`) | the same |
| `goldbook_2026_in_service.csv` | zone, PTID, station-unit name and in-service date of the 688 units in Table III-2 (III-2a and III-2b), written by `goldbook`; `gas` retires gas units in order of these dates by default | NYISO's 2026 Load & Capacity Data report (Gold Book, https://www.nyiso.com/load-capacity-data-report-gold-book-) |
| `goldbook_ptid_aliases.csv` | PTIDs in `existing_thermal_fleet.csv` whose plants the 2026 Gold Book lists under other PTIDs, each mapped to the PTID of the plant's first unit | the 2026 Gold Book |
| `existing_nuclear.csv` | the four existing NY nuclear units (Ginna, FitzPatrick, Nine Mile Point 1 and 2), with PTIDs added from `goldbook_2026_in_service.csv` (used by `siting`) | ACORN's `runs/test_run/config/gen/nuclear_config.csv`, commit f1d2d07 of NY-Energy-Transition/ACORN.jl |
| `nuclear_output_floors.csv` | each region's nuclear output floors, as fractions of available capacity, by group of reactors (used by `build` and `neighbors`) | written for this package from IAEA, OECD-NEA, IESO, OPG and CNSC publications and the report on the 2003 blackout; `src/data/README.md` lists them |
| `genx_tie_map.csv` | the GenX external lines that feed each ACORN interconnect Source or, for the PJM ties that GenX's network lacks (HTP, Linden VFT and Ramapo), the Source's fixed import and export limits (used by `ties`); check it before using another GenX network | written for this package from the least-cost solution of the inputs_p3 base study; the fixed limits follow Vivek Srikrishnan's decision of 2026-12-14 (`docs/design.md`) |
| `genx_line_map.csv` | the ACORN interface or interconnect each GenX line's new capacity goes to, or, for CHPE and the line from PJM_East to PJM_Rest, the limit that GenX's existing plus new capacity sets (used by `build --transmission`); check it before using another GenX network | written for this package from the inputs_p3 base study's `Network.csv` |
| `interface_limits_2030.csv` | nygrid2sienna's 2030 interface limits in ACORN's columns, with ACORN's K-J branch as `IF_13` (±175 MW) and its interface between PJM_East and PJM_Rest as `IF_14` (GenX's existing ±9,980 MW); `build --transmission` adds GenX's builds to them | `Data/clcpa2040/config/interfaceflow_limits_2030.csv` of nygrid2sienna, commit cbf9ca0 (BSD 3-Clause) |
| `offshore_sites.csv` | the offshore wind projects whose points of interconnection are in zone J or K and that have a contract or are operating: BOEM lease, lease-area centroid, ACORN bus of the point of interconnection and capacity (used by `build` to place offshore wind) | written for this package from BOEM's lease, phase-area and cable-interconnection GIS layers (public domain) and NYSERDA's, Ørsted's and Equinor's announcements; `src/data/README.md` lists them |

`src/data/README.md` gives the data sources and licenses in full, with nygrid2sienna's copyright notice, and lists
the four gas units in `existing_thermal_fleet.csv` that have no Gold Book date.

## Installation

### Dependencies

The package needs Julia 1.12 or later. The versions below are those in `Manifest.toml`, except XLSX.jl, which is not
in it; 0.13.5 is the version tested.

| Package | Version | Repository Link | DOI |
|---|---|---|---|
| ArgParse.jl | 1.2.0 | [carlobaldassi/ArgParse.jl](https://github.com/carlobaldassi/ArgParse.jl) | -- |
| CSV.jl | 1.3.0 | [JuliaData/CSV.jl](https://github.com/JuliaData/CSV.jl) | -- |
| DataFrames.jl | 1.8.3 | [JuliaData/DataFrames.jl](https://github.com/JuliaData/DataFrames.jl) | [10.18637/jss.v107.i04](https://doi.org/10.18637/jss.v107.i04) |
| JSON.jl | 1.13.4 | [JuliaIO/JSON.jl](https://github.com/JuliaIO/JSON.jl) | -- |
| XLSX.jl (optional) | 0.13.5 | [JuliaData/XLSX.jl](https://github.com/JuliaData/XLSX.jl) | -- |

ArgParse.jl reads the command line, CSV.jl and DataFrames.jl read and write the tables, and JSON.jl reads a run's
`simulation.json`; the package also uses Julia's standard libraries Dates and Printf. XLSX.jl reads acorn-julia's
`.xlsx` workbooks. It is a weak dependency, so `Pkg.instantiate()` does not install it. The first time the package reads
a workbook, it loads XLSX.jl and its extension (`ext/GenXToolsXLSXExt.jl`) from any environment on Julia's load path,
such as the default one, where `julia -e 'using Pkg; Pkg.add("XLSX")'` installs it. If no environment has XLSX.jl,
reading a workbook stops with an error that gives that command. The tests use XLSX.jl and Julia's standard libraries SHA
and Test, which `Pkg.test()` installs.

`goldbook` reads the Gold Book as `pdftotext -layout` writes it, so rebuilding `goldbook_2026_in_service.csv` also
needs `pdftotext`, which comes with Poppler.

### Instructions

There is no release yet, so install from the repository. To use the package on its own, install the packages locked
in `Manifest.toml` and run the tests:

```
git clone https://github.com/NY-Energy-Transition/genx-tools.git
cd genx-tools
julia --project=. -e 'using Pkg; Pkg.instantiate(); Pkg.test()'
```

As a submodule of another project, from that project's root:

```
git submodule add https://github.com/NY-Energy-Transition/genx-tools.git genx-tools
julia --project=genx-tools -e 'using Pkg; Pkg.instantiate()'
```

The commands then run as `julia --project=genx-tools -m GenXTools <command>`. To call the package's functions from
the other project's own Julia environment, add it there with
`julia --project=. -e 'using Pkg; Pkg.develop(path="genx-tools")'` and load it with `using GenXTools`.

vsrikrish/ny-energy-transition includes the repository as a submodule.

## Getting Started

These commands build a new run from a GenX solution, starting from ACORN's `test_run`. `<ACORN.jl>` is the path to an
ACORN.jl checkout, `<run>` the new run's name and `<study>` an MGA study directory. Run them from this repository's
root, or give `--project` the path to it.

```
julia --project=. -m GenXTools build --genx <GenX case dir> \
    --cpa <study>/MGA_Combined_Results/CPA_downscaled_capacity_p3.csv \
    --run <ACORN.jl>/runs/test_run --out <ACORN.jl>/runs/<run> \
    --fuel-prices <ACORN.jl>/time_series/fuelPriceWeekly_2023.csv

julia --project=. -m GenXTools series --run <ACORN.jl>/runs/<run> --reference <ACORN.jl>/runs/test_run \
    --timeseries <ACORN.jl>/time_series/historical --year 1983 --out-dir <ACORN.jl>/runs/<run>/time_series

julia --project=. -m GenXTools ties --genx <GenX case dir> --run <ACORN.jl>/runs/<run> \
    --timeseries <ACORN.jl>/runs/<run>/time_series --year 1983 --norm-peak 31500 \
    --out-dir <ACORN.jl>/runs/<run>/time_series
```

`build` gives each nuclear unit in `nuclear_config.csv` a marginal cost, `COST_1` in $/MWh, from GenX's costs for the
nuclear resources it stands for: the resource's heat rate in `resources/Thermal.csv` times its fuel's price, averaged
over the hours of the case's `system/Fuels_data.csv`, plus its variable O&M. In the inputs_p3 base study uranium costs
0.82 $/MMBtu in every hour and every nuclear resource has a heat rate of 10.45 MMBtu/MWh; with variable O&M of
2.47 $/MWh for existing nuclear and 2.86 $/MWh for new nuclear, existing nuclear costs about 11.04 $/MWh and new
nuclear about 11.43 $/MWh. The case is `--case <GenX case dir>`, or `--genx` when that is a case directory.

Each nuclear unit also gets two output floors, as fractions of its available capacity, for ACORN's `output_floor` key in
`simulation.json` (`practice`, `engineering` or `none`): `floor_practice`, taken from how nuclear stations are run, and
`floor_engineering`, set by reactor design. New York's units, and the neighbors' in ISO-NE and PJM, take 0.6 (as Bruce,
Ontario's load-following station, runs) and 0.5 (the European Utility Requirements' minimum for continuous operation).
Ontario's take 0.6 for engineering (the CANDU poison-out limit), and for practice the mean of Bruce's 0.6 and the other
stations' 0.97 weighted by capacity, about 0.79 in the inputs_p3 base study. `src/data/nuclear_output_floors.csv` holds
the values, and `src/data/README.md` gives their sources.

`build` copies the reference run's `simulation.json` into the new run if it has none. Set three keys in it before
running:
- `"sim_years"` to the year given to `series` and `ties` (1983 above), since they write series for that year only;
- `"tie_limits"` to `"hourly"`, so that ACORN reads the caps that `ties` writes;
- `"thermal_formulation"` to `"dispatch_no_min"` (continuous, 0 to Pmax) or `"basic_uc"` (on/off binaries). The
  default, `"basic_dispatch"`, holds every thermal unit at or above Pmin in every hour, so every gas unit the GenX
  solution keeps would run in every hour.

The `tie_limits` and `thermal_formulation` keys are in the `derating-genx-ties` branch of
[NY-Energy-Transition/ACORN.jl](https://github.com/NY-Energy-Transition/ACORN.jl).

Then set `RUN_NAME=<run>` and `TIMESERIES_DIR=<ACORN.jl>/runs/<run>/time_series` in ACORN.jl's `config.env` and run
`./run_simulation.sh` (`config.env` sets both, so values given on the command line are overwritten).

GenX's network has no line for three of the ties between PJM and New York: the Hudson Transmission Project (HTP) and the
Linden VFT into J, and the Ramapo tie into G-I. `ties` gives their Sources fixed limits in every hour instead of GenX's
flows, from the columns `fixed_import_mw` and `fixed_export_mw` of `src/data/genx_tie_map.csv` (decision of 2026-12-14
in `docs/design.md`). `PJM_HTP_VFT` at bus 81 imports up to 1,230 MW (HTP's 915 MW, imports only, and Linden VFT's 315
MW) and exports up to 315 MW. `PJM` at bus 75 (Ramapo) carries up to 1,000 MW each way. The flows on GenX's two lines to
PJM_Rest, from A and C&E, go to ACORN's two western PJM Sources, at buses 66 and 67, in proportion to their static
limits (315 and 660 MW). For a sensitivity run, `--fixed-cap SOURCE=MW` sets one Source's cap in both directions in
every hour, in place of GenX's flows or the tie map's fixed limits.

Offshore wind goes to the lease sites in `src/data/offshore_sites.csv`: the offshore wind projects whose points of
interconnection are in zone J or K and that have a contract or are operating. GenX's capacity sets each pool's total.
Each GenX offshore wind cluster in a pool is split over the pool's sites in proportion to the table's `mw`, one unit per
cluster and site. A site's units sit at the bus of its point of interconnection and take the lease area's centroid as
their coordinates for the weather series. Zone J has one site, Empire Wind 1 at bus 81, so in the least-cost solution of
the inputs_p3 base study all 6,048.7 MW of J's offshore wind goes there. `--offshore-sites` gives another table, and
`--offshore-sites none` spreads offshore wind over the pool's buses like the other wind. `build` stops with an error if
GenX has offshore wind in a pool with no lease site in the table.

Without `--transmission`, a run keeps the reference run's interface and interconnect limits (in `test_run`,
nygrid2sienna's 2040 interface limits). With it, `build` adds the solution's transmission builds to nygrid2sienna's
2030 interface limits (`src/data/interface_limits_2030.csv`, or another table on the same interfaces with
`--interface-limits`) and the reference run's interconnect limits. `build` starts from the 2030 limits because the
2040 table's E to G limit is 1,000 MW above the 2030 table's, which may represent the line GenX can build from C&E to
G-I (up to 1,000 MW in inputs_p3's `Network.csv`); adding that build to the 2040 limits would count it twice. Each
line's new capacity widens the interfaces it crosses, or its interconnect, in both directions (the rules are in
`add_transmission`'s docstring, the line map in `src/data/genx_line_map.csv`). GenX's line from PJM_East to PJM_Rest
instead sets ACORN's interface between them (`IF_14`, `PJM_East-PJM_Rest`) to its existing plus new capacity, 10,778
MW in the least-cost solution. For the least-cost solution, pass `--transmission <GenX case dir>`; for an MGA
solution, pass `--transmission <study>/MGA_Combined_Results/combined_network_expansion_multIter_p3.csv --network
<GenX case dir>` with the same `--mga` and `--iter` as `--genx`. The run's `config/grid/transmission_expansion.csv`
lists the limits changed.

For ACORN's `"neighbors": "nodes"` option, `neighbors` writes the run's `config/neighbors/` from GenX's neighbor zones.
The command below takes them from the least-cost solution in an MGA study's combined table; `--mga Min --iter 7` would
take the Min solution at Iter 7 instead. `--load-dir` holds New York's load series, and `--years` gives the years whose
hours enter the monthly load factors (with `--growth` `ny` or `efs`):

```
julia --project=. -m GenXTools neighbors --genx <study>/MGA_Combined_Results/combined_capacity_multIter_p3.csv \
    --run <ACORN.jl>/runs/<run> --load-dir <load series dir> --years 1982-2019 --case <GenX case dir>
```

The regions are ISONE, PJM_East, PJM_Rest and IESO, with GenX's PJM_East zone on ACORN's buses 124 and 125 and its
PJM_Rest zone on 132, 134 and 138. The run's `bus_config.csv` must give each external bus its region as its zone, as
ACORN.jl's `test_run` does; `neighbors` stops with an error otherwise. Each region's load and capacity are split over
its buses in proportion to their ties' ratings, so a bus without a tie to New York, such as Juniata (132), gets none.
`--bus-shares <table>` sets the shares of the regions the table lists instead: its columns are region, bus_id and share,
and each listed region's shares must sum to 1 over its own buses. Set `"neighbors"` to `"nodes"` and `"zonal_shedding"`
to `true` in the run's `simulation.json`. ACORN also reads the neighbors' hourly load (`neighbor_load_<year>.csv`, with
columns ISONE, PJM_East, PJM_Rest and IESO, as in NY-Energy-Transition/ny-load-model's release `data-2026-12-14`) and
capacity factors (`neighbor_wind_<year>.csv`, `neighbor_solar_<year>.csv`, `neighbor_hydro_<year>.csv`) from
`TIMESERIES_DIR`; this package does not write them.

`--growth` sets how the neighbors' load grows from its 2019 level, through `monthly_factors.csv`. With `ny`, the
default, every region takes New York's monthly factors, and the file has columns month and factor. With `efs`, each
region's factors scale New York's growth in other load, ResStock and ComStock by the region's growth in an EFS
scenario relative to New York's (`--efs-electrification`, `--efs-technology` and `--efs-year`; High, Moderate and
2040 by default), and the file has columns region, month and factor. `--efs-dir` holds the scenario's profiles of New
York and of the regions' states (`EFS_STATES` in `src/efs.jl`), as NY-Energy-Transition/ny-load-model's
`download_efs` writes them. IESO, which EFS does not cover, takes New York's factors. With `genx`, each region's
factors scale its network load (ny-load-model's `neighbor_load_<year>.csv`, which ACORN reads) to the GenX case's
demand month by month, so that in 2012 weather the load in each month equals GenX's demand in the region's zone; other
weather years keep the network's variation with temperature. `genx` needs the case (`--case`, or `--genx` as a case
directory), whose `system/Demand_data.csv` must have all 8760 hours, and the network load in 2012 weather
(`--neighbor-load <neighbor_load_2012.csv>`); it ignores `--load-dir` and `--years`, which the command still
requires. Like New York's fitted load, GenX's demand is gross of distributed PV. It also includes the regions' EV
charging, so a run with these factors should not add the neighbors' EV load. As with `efs`, the file has columns
region, month and factor. ACORN reads the region column from NY-Energy-Transition/ACORN.jl#48 on; earlier versions
need the default. With `genx`, `--additive-growth` lists regions (separated by commas) whose growth to GenX's demand
is added to their network load as a constant MW in each month instead of scaling it: their factor is 1, and the file
gains a column add_mw with the month's growth (0 for the other regions), which ACORN adds to every hour of the month
from NY-Energy-Transition/ACORN.jl#70 on. In 2012 weather the month's energy is the same either way, but the
load's hourly variation stays as large as in the network load.

`--thermal` sets the neighbors' thermal units. With `units`, the default, `thermal_config.csv` has one unit per GenX
technology and bus. With `type`, it has one unit per region, bus, fuel and unit type, named like `ISONE_gas_cc_21`
(`merge_thermal`): capacity and ramps are summed and heat rates and costs averaged weighted by capacity, so a bus's gas
combined cycles become one unit and its gas combustion turbines another. Gas steam units join the combustion turbines.

`--storage` sets the neighbors' storage units. With `units`, the default, `storage_config.csv` has one unit per GenX
technology and bus. With `bus`, it has one unit per bus, named like `PJM_Rest_storage_134` (`merge_storage`), with the
bus's summed power and energy.

`--restore-retired` lists regions (separated by commas) whose resources keep the capacity GenX retired: each takes
EndCap + RetCap from the combined table, and storage EndEnergyCap + RetEnergyCap. GenX can retire IESO's gas but build
nothing in IESO, so its solutions differ in how much Ontario gas they retire; restored, every solution has the same
Ontario fleet.

`--firm <file.json>` adds combustion turbines to regions whose capacity credit falls short of a requirement
(`FirmCapacity`). The file maps each region to a table with these keys:
- requirement_mw: the capacity credit (MW) the region needs in every season;
- credit: each season's credit for each kind of resource (nuclear, gas, hydrogen, biomass, coal, wind, solar, hydro or
  storage), as a fraction of its capacity;
- credit_mw (optional): kinds credited with a fixed MW in a season instead, such as hydro, whose output ACORN takes
  from observed generation, or imports, which the solution does not hold;
- fuel (optional): gas (the default), hydrogen or rng;
- fuel_price (optional): in $/MMBtu, for hydrogen or rng.

```json
{"IESO": {"requirement_mw": 35000, "fuel": "gas",
          "credit": {"summer": {"nuclear": 0.94, "gas": 0.94, "hydrogen": 0.94, "biomass": 0.98, "wind": 0.13,
                                "solar": 0.24, "storage": 0.5},
                     "winter": {"nuclear": 0.94, "gas": 0.94, "hydrogen": 0.94, "biomass": 0.98, "wind": 0.27,
                                "solar": 0, "storage": 0.5}},
          "credit_mw": {"summer": {"hydro": 6500, "imports": 300}, "winter": {"hydro": 7200, "imports": 60}}}}
```

The region gets enough turbines, whatever their fuel, to cover each season's shortfall at that season's gas credit,
rounded up to a whole MW. They are split over its buses like its load, named like `IESO_added_gas_ct_102` and given
the heat rate of a new F-frame gas turbine (9.7 MMBtu/MWh). Gas turbines take the region's gas price column. Hydrogen
turbines have a constant cost of the heat rate times fuel_price, or times the GenX case's hydrogen price without it;
rng turbines (renewable natural gas) need fuel_price. From NY-Energy-Transition/ACORN.jl#71 on, ACORN
counts the rng turbines' CO2 as biogenic. It counts the hydrogen turbines' fuel as it does GenX's hydrogen units': as
hydrogen, with no CO2, or as rng when ACORN's option hydrogen_fuel is "rng". `--thermal type` does not merge the added
turbines, and the summary's added_mw gives their MW.

The regions' hydrogen units are priced as New York's are, at heat rate times hydrogen price with no variable O&M, but
with their GenX resources' heat rates (`resources/Thermal.csv`) and the GenX case's hydrogen price
(`system/Fuels_data.csv`); New York's units all take 6.08 MMBtu/MWh. The regions' nuclear units are priced as `build`
prices New York's, and take their region's output floors (see above). A solution with hydrogen or nuclear in a neighbor
zone therefore needs `--case <GenX case dir>` when `--genx` is an MGA table.

To replace only a run's gas fleet, run `gas` on its own; it writes `thermal_config.csv` and its two reports. Each
command's `--help` (`build`, `gas`, `series`, `ties`, `neighbors`, `goldbook`) lists its options and names the function
whose docstring gives the method and outputs.

To rebuild the Gold Book table from the PDF (here the 2026 edition):

```
pdftotext -layout 2026-Gold-Book-Public.pdf goldbook.txt
julia --project=. -m GenXTools goldbook goldbook.txt --out src/data/goldbook_2026_in_service.csv
```

## Parity with the Python version

The Julia version was checked against the last Python version (`src/genx_tools/` at commit 92ee7df, with numpy 2.5.5
and pandas 3.1.2) on macOS on Apple silicon. On the cases below it writes the same bytes, not just numbers within a
tolerance, because it repeats the Python version's random draws, sums, trigonometric functions and number formats:
- random draws (gas retirement with `build --gas-method random` or `gas --method random`, duplicated gas units and the
  gas units sampled for hydrogen) are numpy's `default_rng(seed)` draws: `src/nprandom.jl` implements numpy's PCG64
  generator, its SeedSequence seeding and the `permutation` and `integers` methods, so with the same seed the Julia
  version picks the units the Python version picked until a pool's gas duplication draws a different number of times
  (below);
- sums are taken in the order numpy and pandas take them: a column's sum is pairwise, a row's sum adds the columns in
  order, and a sum by group is its first value plus the pairwise sum of the rest when the rows are sorted by group and
  hold no NaN, and a Kahan sum otherwise, as pandas 3.1.2 chooses;
- great-circle distances call the C library's `sin`, `cos` and `asin`, as numpy does on macOS; for arguments in the
  range of the genx_lc build's distance computations, Julia's own `sin` and `cos` differ from them in the last bit for
  3 to 4% of arguments, and `asin` for 0.8%;
- tables are written as pandas' `to_csv` writes them, with floats in Python's shortest-repr notation or in the
  fixed-decimal formats (`%.1f`, `%.2f`, `%.4f`) the Python version gave some files.

Two sets of checks back this up:
- `Pkg.test()` runs seven cases, in eleven commands, on a small synthetic GenX case and reference run
  (`test/parity/fixture.jl` and `cases.txt`), including random retirement, split combined zones, anchor siting, plant
  heat rates and fixed tie caps. They write 69 files and 10 links. Each file has the SHA-256 of the Python version's
  file, apart from the files that the departures below change, and each link the same target
  (`test/parity/python/manifest.txt`, written by `test/parity/record_python.sh`, which also copies the outputs under
  64 kB into `test/parity/python/`, to show what differs when a test fails).
- `test/parity/genx_lc.sh` builds the genx_lc run (the least-cost Current Policy solution with its CPA table, weather
  year 1983) as ny-energy-transition's `workflow/build_run.sh` does, and `test/parity/compare.jl` compares it file by
  file with a Python build. All 37 files and links are identical, apart from the files that the departures below
  change: the 15 files of `config/gen/`, 6 of `config/grid/` and 4 of `config/load/`, `simulation.json`, the wind,
  solar, tie-limit, tie-limit summary, day-map and borrowed-series files in `time_series/`, and the run's five links
  to hydro and load series (two in ACORN.jl, three from ny-load-model). `genx_lc.sh` takes, in order, an ACORN.jl
  checkout, ny-energy-transition's `runs/genx_lc/simulation.json`, the GenX case directory, the CPA table,
  ny-load-model's series directory, the Python build and the directory to write:

```
test/parity/genx_lc.sh <ACORN.jl checkout> <genx_lc simulation.json> <GenX case dir> <CPA table> \
    <load series dir> <python run> <out>
```

Both checks build with `--offshore-sites none`, because the Python version had no lease sites and spread offshore wind
over each pool's buses like the other wind. They run `ties` with `--tie-map test/parity/genx_tie_map_python.csv`, the
Python version's tie map, which caps HTP and Linden VFT at 0 and splits the PJM_Rest lines over three PJM Sources,
Ramapo's included, and with `--genx-first-day 2001-01-01`, since the Python version dated GenX's days on a 365-day
year; GenX's year is 2012, the default.

Two files depart from the Python version on purpose. `thermal_config.csv` keeps the fleet's fitted no-load terms
(`HeatRateLM_0`), which the Python version set to 0, and `nuclear_config.csv` has `COST_1`, `floor_practice` and
`floor_engineering` columns, which the Python version did not write. The parity manifest and the copies in
`test/parity/python/` hold the Julia version's six `thermal_config.csv` files and two `nuclear_config.csv` files, with
those columns, and `genx_lc.sh` reports `config/gen/thermal_config.csv` and `config/gen/nuclear_config.csv` as
different. The fixture's GenX case has the `resources/Thermal.csv` and `system/Fuels_data.csv` that `build` reads for
the nuclear costs.

Gas retirement, gas duplication and nuclear retirement differ from the Python version's (decisions of 2026-12-16 in
`docs/design.md`). A gas or nuclear unit is retired, or a drawn gas unit copied, only if that brings its pool closer to
GenX's capacity; the Python version retired units until the excess was covered and copied drawn units until the
shortfall was covered. With a given seed the draws are the Python version's until a pool first draws a different number
of times, more where a drawn unit is not copied and fewer where copying stops before the Python version's last draw, and
the pools after it can then draw other units. The parity manifest and the copies in `test/parity/python/` hold the Julia
version's outputs for the 26 files these change: `thermal_config.csv`, `thermal_config_matching.csv` and
`thermal_config_retired.csv` in the six cases that match gas, `capacity_check.csv`, `nuclear_config.csv` and
`nuclear_report.csv` in `default` and `variant`, and `hydrogen_config.csv` and `hydrogen_report.csv` in `variant`, whose
hydrogen units take the heat rate of the retired gas units. They were written by running the cases of `cases.txt` with
this version and replacing those entries and copies; `record_python.sh` would put the Python version's back. In genx_lc
the changes alter the three thermal files, `capacity_check.csv` and `hydrogen_report.csv`.

On macOS on Apple silicon, numpy's `sin`, `cos` and `asin` give the C library's results, which the Julia version calls,
so the recorded outputs hold for that platform; a build on Linux has not been compared. The Julia version's sums by
group follow pandas 3.1.2, so a Python build with another pandas version can differ from the recorded outputs in the
last digits.

`neighbors` does not come from the Python package. It ports `neighbors.py`, a script written on 2026-12-13 for a set of
61 test runs (the least-cost solution and the Min and Max solutions at Iter 1 to 30 of the inputs_p3 base study). On
those runs, with load series from 1982 to 2019, it wrote the same six files as the script, byte for byte. Two
decisions of 2026-12-14 (`docs/design.md`) make its output differ from the script's: PJM_East and PJM_Rest are separate
regions, where the script summed them as PJM, and hydrogen units take their heat rates and costs from the GenX case.
The script and the comparison are not in this repository.

## Contribution Guidelines

Please report bugs in the repository's
[GitHub issues](https://github.com/NY-Energy-Transition/genx-tools/issues), and propose changes as pull requests.
`julia --project=. -e 'using Pkg; Pkg.test()'` runs the tests in `test/`. The parity tests fail when a change alters any
output of the parity cases; such a change departs from the Python version, and the pull request should say why. The
recorded outputs come from macOS on Apple silicon, so on another platform a parity test can also fail because of the C
library's trigonometric functions.

## API Reference

There is no documentation site. The code is in `src/`:

| File | Main functions | Writes |
|---|---|---|
| `build.jl` | `build_run` | a run's `config/gen/`: every generator and storage file, `sites.csv` and `capacity_check.csv` |
| `gas.jl` | `build_gas`, `match_gas` | `config/gen/thermal_config.csv`, with a matching report and a list of retired units |
| `siting.jl` | `nuclear`, `hydrogen`, `storage`, `wind_solar`, ... | (rules) nuclear, hydrogen, pumped hydro, storage, wind, utility and distributed solar, hydro |
| `floors.jl` | `nuclear_floors` | (reader) a region's nuclear output floors, from `src/data/nuclear_output_floors.csv` |
| `cpa.jl` | `read_cpas` | (reader) CPAs in New York for one GenX solution, scaled to each cluster's capacity |
| `buses.jl` | `read_buses`, `nearest` | (reader) a run's NY buses with baseline load; nearest bus and proportional splits |
| `series.jl` | `borrow_series` | stand-in `wind_<year>.csv` and `solar_<year>.csv` for a new run, copied from the nearest reference units |
| `ties.jl` | `build_ties` | `tie_limits_<label>.csv` (hourly import and export caps per interconnect Source), `genx_day_map_<label>.csv` and `tie_limits_<label>_summary.csv`; `--label` defaults to `--year` |
| `transmission.jl` | `add_transmission`, `read_expansion` | a run's `config/grid/interfaceflow_limits.csv` and `external_interconnects.csv` with a GenX solution's transmission builds added, and `transmission_expansion.csv` |
| `neighbors.jl` | `build_neighbors` | a run's `config/neighbors/`: the load shares of the external buses of ISO-NE, PJM_East, PJM_Rest and IESO, monthly load factors, and the regions' thermal, wind and solar, hydro and storage units |
| `efs.jl` | `efs_growth` | (reader) EFS's growth from 2018 by component for New York and each neighbor region (whole states), from ny-load-model's state files |
| `genx.jl` | `read_capacity` | (reader) one table of NY resources with class and capacity |
| `zones.jl` | | (constants) GenX zones and the NYISO zones each covers |
| `goldbook.jl` | `write_goldbook` | `goldbook_<year>_in_service.csv` from the Gold Book's Table III-2 |
| `acorn.jl` | `sources`, `net_load` | (reader) Sources and net load of an ACORN run |
| `tables.jl` | `read_table`, `write_table` | (helpers) CSV files read and written as pandas reads and writes them, and numpy's and pandas' sums |
| `nprandom.jl` | `NPRandom.default_rng` | (helpers) numpy's random draws |
| `cli.jl` | `run_command` | (command line) the six commands |

The docstrings of the functions in the table give their method, inputs and outputs (in the Julia REPL,
`using GenXTools` and then `?GenXTools.build_run`). The siting rules are in the header comment of `siting.jl`;
`docs/design.md` records how they were chosen.

## License

The code is under the MIT license (`LICENSE`). Files in `src/data/` keep the licenses listed in that directory's
README.
