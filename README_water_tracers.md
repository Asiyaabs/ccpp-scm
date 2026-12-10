# Water Tracers in CCPP-SCM

Water tracers are extra copies of the model's water that follow it through the physics.
They answer questions the model water alone cannot:

- **Where does this water come from?** *Water tagging* marks water by its source (for
  example, evaporation from the local surface) and follows it into vapour, cloud and
  precipitation.
- **What isotopic signal does it carry?** *Water isotopes* (HDO, H₂¹⁸O) follow the same
  paths as the water, with fractionation at phase changes. This lets the model be compared
  with isotope observations. (Equilibrium fractionation in place; kinetic effects and
  surface isotope values next.)

This branch adds water tracers to CCPP-SCM v8.0.0 (merged with NCAR `main` on 2026-11-30) with the
`SCM_GFS_v17_p8_ugwpv1` suite,
following the iCESM / iCAM approach.

| | |
|---|---|
| **SCM** | [Asiyaabs/ccpp-scm](https://github.com/Asiyaabs/ccpp-scm), branch `feature/water-tracers` |
| **Physics** | [Asiyaabs/ccpp-physics](https://github.com/Asiyaabs/ccpp-physics), branch `feature/water-tracers` |
| **Change log and tests** | [`README_water_tracers_changes.md`](README_water_tracers_changes.md) |

> **Status:** water tagging works in every scheme of the suite (PBL, shallow and deep
> convection, Thompson microphysics, water photochemistry); the `H2O` bulk set equals the model
> water in all tested cases, including two very cold, drying NYS Mesonet cases (Fredonia, Burt,
> 2023-03-14) that needed two fixes on 2026-11-24/25 (see the change log). Isotopes (HDO,
> H₂¹⁸O) have equilibrium fractionation. Initial and advected vapour still enter at δ = 0, so
> absolute δ values are not realistic yet. See [Roadmap](#roadmap).
>
> **Noah-MP land (2026-12-04, tested on `gabls3_noahmp` and `flux_clar_2022081500`):** the tracers now also live in the
> Noah-MP water stores (canopy, snow, soil layers, aquifer). Over land the surface flux of each set
> comes from these stores: isotopes with their own surface values (Craig-Gordon for bare-soil
> evaporation, no fractionation for transpiration), and isotope tags take the land flux of their
> bulk set. See [Land (Noah-MP)](#land-noah-mp).
>
> **Ocean and sea ice (2026-12-08; tested 2026-12-09 on `twpice`, `MOSAiC-AMPS`, `flux_clar_2022081500`, SGP A):** over open water,
> isotope sets evaporate with Craig-Gordon (skin temperature and humidity from NSST,
> wind-dependent kinetic effect); over sea ice they sublimate without fractionation. See
> [Ocean and sea ice](#ocean-and-sea-ice).

---

## Contents

- [Key ideas](#key-ideas)
- [Quick start](#quick-start)
- [Namelist options](#namelist-options)
- [Output](#output)
- [Tracer sets and names](#tracer-sets-and-names)
- [Land (Noah-MP)](#land-noah-mp)
- [Ocean and sea ice](#ocean-and-sea-ice)
- [For developers: using the tracers in a scheme](#for-developers-using-the-tracers-in-a-scheme)
- [Roadmap](#roadmap)
- [References](#references)

---

## Key ideas

**No effect on the model answer.** Tracers are passive: the physics moves them but never
reads them back. With tracers switched on or off, the model fields are identical.

**A bulk check set.** Next to the tags, the code carries `H2O`, a full copy of the model
water. If every water transfer is coded correctly, `H2O` stays equal to the model water at
all times. Any difference points to the exact process that is wrong. For isotopes the same
set is required: it is the reference that the isotope ratios are measured against.

**One rule for every transfer.** When a process moves an amount `dq` of water from one
store to another (for example, condensation from vapour to cloud), each tracer moves the
same fraction of its own store:

```
dtracer = dq × (tracer in source / water in source) × α
```

`α` = 1 for water and tags. For isotopes, `α` is the fractionation factor of that process.
Every process that fractionates in nature gets its own `α` hook.

**Switched on at run time.** All of it is set by a namelist group. No rebuild is needed, and
the tracer configuration file stays unchanged.

---

## Quick start

1. Build and run the SCM as usual (see the main [README](README.md)).
2. In `ccpp/physics_namelists/input_GFS_v17_p8_ugwpv1.nml`, set `tagging = .true.` in the
   `&water_tracer_nml` group:
   ```fortran
   &water_tracer_nml
     tagging = .true.
   /
   ```
3. Run a case. With `-v`, the run log shows the water tracers:
   ```bash
   cd scm/bin
   python run_scm.py -c twpice -s SCM_GFS_v17_p8_ugwpv1 -v
   ```
   ```
   water tracers: tagging on, 12 tracers added:
   qv_H2O      ql_H2O      qi_H2O      qr_H2O      qs_H2O      qg_H2O
   qv_H2O_COL  ql_H2O_COL  qi_H2O_COL  qr_H2O_COL  qs_H2O_COL  qg_H2O_COL
   ```

---

## Namelist options

The group `&water_tracer_nml` sits in the physics namelist. It is optional: without it,
tracers are off.

| Option | Default | Meaning |
|---|---|---|
| `tagging` | `.false.` | Master switch |
| `wtr_species` | `'H2O'` | Species to carry: any of `H2O`, `HDO`, `H218O` (isotopes: equilibrium fractionation only, see [Roadmap](#roadmap)) |
| `wtr_tag_names` | `'COL'` | Names of the tags (up to 10) |
| `wtr_tag_source` | `'surface'` | Where each tag's water enters: `surface` = surface evaporation in the column |
| `wtr_bulk_check` | `.true.` | Carry the `H2O` bulk check set |
| `wtr_init_tags` | `'zero'` | Initial tags: `zero`, `bulk` (tag = all water), or `fraction` |
| `wtr_init_frac` | `0.5` | Initial tag fraction when `wtr_init_tags = 'fraction'` |
| `wtr_tag_isotopes` | `.true.` | `.true.`: every tag also for each isotope species (`HDO_COL`, `H218O_COL`). `.false.`: tags for H2O only; isotope species get only their bulk set (fewer tracers) |
| `wtr_tag_moisten` | `.false.` | Test mode: tags get the full large-scale forcing, like the bulk set. With `wtr_init_tags = 'bulk'`, every tag must then equal the bulk set |
| `wtr_lnd_init_dD` | `0.` | Initial δD of the water in the Noah-MP stores (‰) |
| `wtr_lnd_init_d18O` | `0.` | Initial δ¹⁸O of the water in the Noah-MP stores (‰) |
| `wtr_ocn_dD` | `0.` | δD of the ocean surface water (‰), also used for sea ice |
| `wtr_ocn_d18O` | `0.` | δ¹⁸O of the ocean surface water (‰), also used for sea ice |

An invalid option stops the run with a message that starts with `water_tracers_config:`.

---

## Output

With tagging on, `output.nc` gets the water tracers (`qv_H2O`, …, `qg_H2O_COL`), the model
precipitation and surface flux with CAM names (`PRECC`, `PRECSC`, `PRECL`, `PRECSL`, `PRECT`,
`QFLX`), and per set the iCESM-style fields `PRECRC_<set>r`, `PRECSC_<set>s`, `PRECRL_<set>R`,
`PRECSL_<set>S` and `QFLX_<set>`. Lowercase `r`/`s` means convective, uppercase `R`/`S` means
large-scale. With tagging off, `output.nc` is unchanged.

With Noah-MP (`lsm = 2`) there are also the land stores and land fluxes, for the model and for
each set (`_<set>` added to the name):

| Field | Meaning | Units |
|---|---|---|
| `LWCAN`, `LWSNOW`, `LWAQ` | water on the canopy, in the snow pack, in the aquifer | mm |
| `LWSOIL` | water in each soil layer (liquid + ice), dimension `vert_dim_soil` | mm |
| `LECAN`, `LETRAN`, `LRUNOFF` | canopy evaporation, transpiration, runoff (surface + baseflow). Model `LECAN` < 0 is dew on the leaves; for a set, dew is in `LDEW_<set>` and `LECAN_<set>` is evaporation only | kg m-2 s-1 |
| `LEDIR` (model only) | ground evaporation, soil + snow (< 0: dew/frost) | kg m-2 s-1 |
| `LESOIL_<set>`, `LESNOW_<set>`, `LDEW_<set>` | bare-soil evaporation, snow sublimation, dew and frost onto the land | kg m-2 s-1 |
| `LPRCP_<set>` | precipitation reaching the land in this step (the previous step's precipitation) | kg m-2 s-1 |

The δ of a store or flux is `1000 × (field_HDO / field_H2O − 1)`. For example, the δD of the
transpiration is `1000 × (LETRAN_HDO / LETRAN_H2O − 1)`, and the share of the transpiration
made of water from tag `COL` is `LETRAN_H2O_COL / LETRAN_H2O`.

## Tracer sets and names

A **set** is one complete copy of the water, in 6 phases:

| Phase | `qv` | `ql` | `qi` | `qr` | `qs` | `qg` |
|---|---|---|---|---|---|---|
| | vapour | cloud liquid | cloud ice | rain | snow | graupel |

The sets are the bulk set (if `wtr_bulk_check`) and then one set per tag, for each species.
Each tracer is named `<phase>_<species>[_<tag>]`:

| Set | Kind | Tracers |
|---|---|---|
| `H2O` | bulk check | `qv_H2O` … `qg_H2O` |
| `H2O_COL` | tag | `qv_H2O_COL` … `qg_H2O_COL` |
| `HDO` | isotope bulk | `qv_HDO` … `qg_HDO` |
| `HDO_COL` | isotope tag | `qv_HDO_COL` … `qg_HDO_COL` |

Isotopes are carried as the isotope ratio relative to VSMOW times the water (R/R_VSMOW), so an
isotope tracer has the size of the water it belongs to and
δ = 1000 × (`qv_HDO` / `qv_H2O` − 1) ‰. An isotope set always has its bulk set. Surface
evaporation has its own isotope values over land, open water and sea ice; the other sources
(initial water, forcing, photochemistry) enter at δ = 0 for now.

The tracers are appended in memory after the tracers from the tracer file, as generic tracers
(type 0); the tracer file itself is not changed. The convection schemes (samfdeepcnv,
samfshalcnv) transport the vapour tracers, like other generic tracers; the tracer condensate is
not transported, like the model condensate. The PBL scheme
(satmedmfvdifq) mixes them too, and the surface evaporation enters their vapour (`qv_<set>`).

---

## Land (Noah-MP)

Over land the tracers follow the water through Noah-MP's stores: canopy water, snow pack, each
soil layer and the aquifer. Noah-MP itself is not changed: after it has run, one helper
(`wtr_lnd_step` in `physics/tools/water_tracers_land.F90`) rebuilds the step from the model
stores before and after and the fluxes Noah-MP returns, once per set:

| Flux | Store | Fractionation |
|---|---|---|
| Precipitation | enters the canopy, then passes down | ratio of the previous step's tracer precipitation |
| Throughfall, drip, melt, infiltration, drainage, recharge | store to store, top down | none (one net move per interface) |
| Canopy evaporation | canopy | none (caught rain evaporates fully) |
| Transpiration | soil layers, by Noah-MP's root uptake | none (roots take soil water as it is) |
| Bare-soil evaporation | top soil layer | Craig-Gordon, kinetic exponent 0.67 |
| Snow sublimation | snow pack | none (layer by layer) |
| Dew and frost | from the lowest model layer | equilibrium α (liquid / ice) |
| Runoff, baseflow | top soil (rain first) / aquifer | none |

The surface flux each set gives the air over land then comes from these fluxes:

| Set | Land flux |
|---|---|
| `H2O` bulk set | Noah-MP's `evap` (unchanged) |
| Isotope bulk set | sum of its land fluxes (so with its own surface δ) |
| Tag | all of the land evaporation (H2O: `evap`, unchanged; isotopes: at the composition of the isotope bulk set's flux) |

Every set also keeps its own water in the land stores. For a tag this is the tagged water that
fell as precipitation and soaked in, so `LETRAN_H2O_COL / LETRAN_H2O` is the share of the
transpiration that is recycled `COL` water. In a 3D model with regional tags (`ATL`, `AMZ`, ...)
the same gives, for example, the share of the Amazon's transpiration that is Atlantic water.

Example: isotopes, with the soil water starting at δD = −50 ‰, δ¹⁸O = −7 ‰:

```fortran
&water_tracer_nml
  tagging           = .true.
  wtr_species       = 'H2O', 'HDO', 'H218O'
  wtr_tag_names     = 'COL'
  wtr_lnd_init_dD   = -50.
  wtr_lnd_init_d18O = -7.
/
```

Only cases that run Noah-MP use this (`gabls3_noahmp`, the `flux_*` cases). Cases with prescribed
surface fluxes (SGP, LASSO) and ocean cases are unchanged.

---

## Ocean and sea ice

The ocean is not a store in the model: the sea-surface temperature is prescribed and NSST adds
the skin layer. The ocean's isotope ratio is a namelist value (`wtr_ocn_dD`, `wtr_ocn_d18O`,
default 0 ‰ = VSMOW). After the surface schemes, `GFS_surface_composites_post` computes each
isotope set's flux from the open-water and sea-ice parts of the surface evaporation, in the same
proportions as the model's composite `evap`:

| Part | Rule |
|---|---|
| Open-water evaporation | Craig-Gordon: R_E = (1 − k) (R_ocean/α_l(T_s) − h R_v) / (1 − h), with T_s the NSST skin temperature, h = q₁/q_sat(T_s) as in NSST's own flux, R_v the lowest-layer vapour ratio of the species' bulk set, and 1 − k the wind-dependent kinetic factor of Merlivat & Jouzel (1979) (`wiso_kmol`) |
| Sea-ice sublimation | no fractionation, at the ocean ratio |
| Dew and frost on water or ice | each set at its own lowest-layer ratio × α (liquid or ice by the air temperature) |
| Tags | upward parts at the isotope flux of the bulk set (a tag gets all surface evaporation) |

H2O sets (bulk and tags) are unchanged: they still get the model's `evap`. Cases with prescribed
surface fluxes (SGP, LASSO, `_ps` suite) do not run `GFS_surface_composites_post`, so there
isotopes still evaporate at δ = 0.

Example: isotopes with a typical ocean surface value:

```fortran
&water_tracer_nml
  tagging      = .true.
  wtr_species  = 'H2O', 'HDO', 'H218O'
  wtr_ocn_dD   = 0.
  wtr_ocn_d18O = 0.
/
```

---

## For developers: using the tracers in a scheme

The host builds index tables at start-up. A scheme requests them through its `.meta` file by
standard name:

| Standard name | Fortran shape | Meaning |
|---|---|---|
| `flag_for_water_tracers` | scalar logical | tracers on/off |
| `number_of_water_tracer_sets` | scalar | `nset` (0 when off) |
| `number_of_water_tracer_phases` | scalar | 6 |
| `index_of_water_tracers_in_tracer_concentration_array` | `(nset, 6)` | tracer index of each set and phase |
| `index_of_model_water_per_water_tracer_phase_in_tracer_concentration_array` | `(6)` | index of the model water of each phase (0 if absent) |
| `species_of_water_tracer_sets` | `(nset)` | 1 H2O, 2 HDO, 3 H218O |
| `kind_of_water_tracer_sets` | `(nset)` | 1 bulk, 2 tag |
| `bulk_set_of_water_tracer_sets` | `(nset)` | bulk set of each set (0 = model water) |

For example, rain of set `s` is `q(:, :, wtr_idx(s, 4))`, and the matching model rain is
`q(:, :, wtr_model_idx(4))`.

Every water transfer in a scheme is one call of the helper routine, for each set `s`:

```fortran
use water_tracers_utils, only: wtr_transfer, wtr_alpha, wtr_proc_cond_liq

! condensation of dq from vapour to cloud water (qv = model vapour before the transfer)
call wtr_transfer(qv, q(i,k,wtr_idx(s,1)), dq, q(i,k,wtr_idx(s,2)), &
                  wtr_alpha(wtr_species(s), wtr_proc_cond_liq, t(i,k)))
```

Leave out the destination for water that leaves the atmosphere (precipitation at the
surface), and leave out `alpha` when the process does not fractionate. Tracer precipitation
and surface fluxes go into the per-step arrays `wtr_raincd`, `wtr_raincs`, `wtr_rainmp`,
`wtr_snowmp` and `wtr_qflx` (standard names in
[`README_water_tracers_changes.md`](README_water_tracers_changes.md)).

Which helper a scheme calls depends on the move:

| Helper | Use |
|---|---|
| `wtr_transfer` | one-way move of water from one store to another (condensation, rain out, evaporation) |
| `wtr_alpha` | fractionation factor of a process (exactly 1 for H2O and tags) |
| `wtr_exchange` | two-way process between two stores, with the α of each direction |
| `wtr_net` | one net change after many non-fractionating steps at a level (riming, melting, autoconversion, …) |
| `wtr_sediment` | precipitation falling through the column to the surface |
| `wtr_col_ratio` | ratio for water the model creates (floors, cloud tops) |
| `wtr_ratio_limit` | after convection: keeps a tracer's ratio within its pre-scheme column range |
| `wtr_cnv_substep` | after convection, isotope sets: convective transport redone in steps of at most one layer |
| `wtr_alpha_cg` | Craig-Gordon factor for evaporation from a surface water store (bare soil; open water with the optional kinetic factor `akin`) |
| `wtr_lnd_step` (`water_tracers_land`) | one step of a set in the Noah-MP land stores |

The code is in
[`physics/tools/water_tracers_config.F90`](https://github.com/Asiyaabs/ccpp-physics/blob/feature/water-tracers/physics/tools/water_tracers_config.F90),
[`physics/tools/water_tracers_utils.F90`](https://github.com/Asiyaabs/ccpp-physics/blob/feature/water-tracers/physics/tools/water_tracers_utils.F90)
and `physics/tools/water_isotopes.F90` (fractionation factors, ported from iCESM1.2).

---

## Roadmap

| Step | Content | Status |
|---|---|---|
| Framework | Namelist, tracer registration, index tables | ✅ |
| Framework | Helper module: `wtr_transfer`, `wtr_alpha` | ✅ |
| Framework | Initial values, forcing, clipping, output | ✅ |
| Schemes | PBL: mixing and surface evaporation | ✅ |
| Schemes | PBL: condensation in updrafts/downdrafts, negative-water fixes | ✅ |
| Schemes | shallow convection | ✅ |
| Schemes | deep convection | ✅ |
| Schemes | Thompson microphysics | ✅ |
| Schemes | water photochemistry | ✅ |
| Schemes | Noah-MP land: tracer land stores, land isotope values | ✅ |
| Schemes | ocean (Craig-Gordon) and sea ice: isotope surface fluxes | ✅ done (2026-12-09) |
| Isotopes | Step 1: HDO and H₂¹⁸O sets, no fractionation (α = 1, δ = 0 everywhere) | ✅ |
| Isotopes | Step 2a: equilibrium fractionation (liquid, ice); tested on `twpice`, SGP A and X, MOSAiC, NYS Mesonet cases | ✅ |
| Isotopes | Land surface values (Craig-Gordon soil evaporation, transpiration) | ✅ |
| Isotopes | Ocean surface values (Craig-Gordon), sea ice | ✅ done (2026-12-09) |
| Isotopes | Kinetic effects in clouds (step 2b) | ⏳ |

Each scheme is accepted only when the `H2O` bulk set still equals the model water.

---

## References

- Brady, E., et al. (2019). The connected isotopic water cycle in the Community Earth System
  Model version 1. *JAMES*, 11, 2547–2566.
- Craig, H., and L. I. Gordon (1965). Deuterium and oxygen 18 variations in the ocean and the
  marine atmosphere. *Stable Isotopes in Oceanographic Studies and Paleotemperatures*, 9–130.
- Merlivat, L., and J. Jouzel (1979). Global climatic interpretation of the deuterium-oxygen 18
  relationship for precipitation. *J. Geophys. Res.*, 84, 5029–5033.
- Mathieu, R., and T. Bariac (1996). A numerical model for the simulation of stable isotope
  profiles in drying soils. *J. Geophys. Res.*, 101, 12685–12696.
- Wong, T. E., J. Nusbaumer, and D. C. Noone (2017). Evaluation of modeled land-atmosphere
  exchanges with a comprehensive water isotope fractionation scheme in version 4 of the Community
  Land Model. *JAMES*, 9, 978–1001.
- Nusbaumer, J., et al. (2017). Evaluating hydrological processes in the Community
  Atmosphere Model Version 5 (CAM5) using stable isotope ratios of water. *JAMES*, 9, 949–977.
