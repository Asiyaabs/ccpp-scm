# Water Tracers in CCPP-SCM: Change Log

This document records every code change made for water tracers (water tagging now, water
isotopes later) in CCPP-SCM v8.0.0 with the `SCM_GFS_v17_p8_ugwpv1` suite.

| | |
|---|---|
| **SCM repository** | [Asiyaabs/ccpp-scm](https://github.com/Asiyaabs/ccpp-scm), branch `feature/water-tracers` |
| **Physics repository** | [Asiyaabs/ccpp-physics](https://github.com/Asiyaabs/ccpp-physics), branch `feature/water-tracers` (submodule `ccpp/physics`) |
| **Base** | CCPP-SCM v8.0.0 (`70dd01b`), CCPP-Physics v8.0.0 (`2a66945`); merged with NCAR `main` on 2026-11-30 (SCM `23afadd4`, Physics `b332cc84`) and on 2026-12-10 (SCM `0d9d3b2d`, Physics `6902bc7a`), §7 |
| **Overview / user guide** | [`README_water_tracers.md`](README_water_tracers.md) |

---

## Contents

1. [What water tracers are](#1-what-water-tracers-are)
2. [Status](#2-status)
3. [How to switch tracers on](#3-how-to-switch-tracers-on)
4. [Namelist reference](#4-namelist-reference)
5. [Tracer sets, names and index tables](#5-tracer-sets-names-and-index-tables)
6. [Changed files](#6-changed-files)
7. [Tests](#7-tests)
8. [Next steps](#8-next-steps)

---

## 1. What water tracers are

A water tracer is an extra copy of the model's water (`qv, ql, qi, qr, qs, qg`). It is moved
by the same processes as the model water, so it can follow:

- **Bulk check set (`H2O`)**: a full copy of the model water. If the tracer code is right, it
  stays equal to the model water. This is the main correctness test.
- **Tag sets (`H2O_<TAG>`)**: water from one source only. For example, `COL` holds water that
  evaporated from the surface inside the column.
- **Isotope sets (`HDO`, `H218O`)**: heavy-isotope water, carried like the water and
  fractionated at phase changes through the `alpha` hooks (Phase 4; equilibrium fractionation
  since step 2a, surface isotope values over land, ocean and sea ice since steps 12 and 13, kinetic
  effects in clouds still to come).

The physics never reads the tracers back, so **the model answer does not change** when
tracers are switched on.

---

## 2. Status

| Phase / step | Content | Status |
|---|---|---|
| 0 | Base v8.0.0, input data, case namelists, baseline runs | ✅ done |
| 1 – step 4 | Namelist, tracer registration, index tables | ✅ done, tested |
| 1 – step 5 | Helper module (`wtr_transfer`, `wtr_alpha`) | ✅ done, tested |
| 1 – step 6 | Host rules: initial values, forcing, clipping, output | ✅ done, tested |
| 2 – step 7a | PBL (`satmedmfvdifq`): tracers mixed, surface evaporation into tracer vapour | ✅ done, tested |
| 2 – step 7b | PBL: condensation in updrafts (`mfpbltq`) and downdrafts (`mfscuq`), negative cloud water / rain borrowed from vapour | ✅ done, tested |
| 2 – step 8 | Shallow convection (`samfshalcnv`): updraft condensation, rain, rain evaporation, detrained cloud water | ✅ done, tested |
| 2 – step 9 | Deep convection (`samfdeepcnv`): as step 8, plus the downdraft (rain evaporation / condensation in it) | ✅ done, tested |
| 2 – step 10 | Thompson microphysics (`mp_thompson`); ratio limiter in SAMF convection | ✅ done, tested |
| 2 – step 11 | Water photochemistry (`GFS_photochemistry`, `h2o_phys`); `wtr_transfer` uncapped; `wtr_ratio_limit` helper | ✅ done, tested |
| 2 – step 12 | Noah-MP land: tracers in the land stores (canopy, snow, soil layers, aquifer), land isotope values (Craig-Gordon soil evaporation, transpiration and canopy evaporation without fractionation), §7 | ✅ done, tested (2026-12-04) |
| 2 – step 13 | Ocean and sea ice: isotope surface flux over open water (Craig-Gordon with the NSST skin values, wind-dependent kinetic factor) and sea ice (no fractionation), §7 | ✅ done, tested (2026-12-09) |
| 3 | Documentation | ⏳ |
| 4 – step 1 | Isotope sets (HDO, H218O) allowed, no fractionation (α = 1): every isotope set must equal the H2O set with the same tag | ✅ done, tested |
| 4 – step 2a | Equilibrium fractionation: `wtr_alpha` filled (liquid, ice), `wtr_transfer` closed-equilibrium step, isotope losses at their own ratio (forcing, dew); sub-stepped convective transport of isotope vapour; isotope tags against their H2O twin tag and cloud-top ratio limit (2026-11-20); dry-column fixes (2026-11-23) | ✅ done, tested |
| 4 | Isotopes: land surface values: with step 12 | ✅ done, tested |
| 4 | Isotopes: ocean surface values (Craig-Gordon), sea ice: with step 13 | ✅ tested 2026-12-09 |
| 4 – step 2b | Isotopes: kinetic effect for ice growing from vapour (Thompson deposition, frost) and liquid/ice split of convective updraft condensate, §7 | ✅ done, tested (2026-12-10) |
| 4 – steps 2c, 2d | Isotopes: rain–vapour exchange (2c) and kinetic effect of rain evaporation (2d), Thompson and SAMF, §7 | ✅ done, tested (2026-12-10) |

---

## 3. How to switch tracers on

1. Open the physics namelist `ccpp/physics_namelists/input_GFS_v17_p8_ugwpv1.nml`.
2. In the `&water_tracer_nml` group at the end of the file, set:
   ```fortran
   tagging = .true.
   ```
3. Run the case as usual. No rebuild is needed:
   ```bash
   cd scm/bin
   qcmd -V -A <project> --ntasks 1 -l walltime=02:00:00 -- python run_scm.py -c flux_chaz_2022081500 -s SCM_GFS_v17_p8_ugwpv1 > run.log 2>&1
   ```

You don't need to edit the tracer file (`scm/etc/tracer_config/tracers_GFS_v17_p8_ugwpv1.txt`).
The host appends the water tracers to the tracer list in memory.

The `&water_tracer_nml` group is **optional**. Leaving it out of a namelist file has the same
effect as `tagging = .false.`.

Cases with prescribed surface fluxes (e.g. `arm_sgp_summer_1997_A`, `arm_sgp_summer_1997_X`) are run
with `-s SCM_GFS_v17_p8_ugwpv1` as well: `run_scm.py` switches to `SCM_GFS_v17_p8_ugwpv1_ps` by itself
(`-s SCM_GFS_v17_p8_ugwpv1_ps` stops with "does not have defaults set in suite_info.py"). Set the
`&water_tracer_nml` group in both physics namelists, `input_GFS_v17_p8_ugwpv1.nml` and
`input_GFS_v17_p8_ugwpv1_ps.nml`.

---

## 4. Namelist reference

```fortran
&water_tracer_nml
  tagging        = .false.     ! master switch
  wtr_species    = 'H2O'       ! species list: any of H2O, HDO, H218O
  wtr_tag_names  = 'COL'       ! tag names, up to 10
  wtr_tag_source = 'surface'   ! where the water of each tag enters
  wtr_bulk_check = .true.      ! add the H2O bulk check set
  wtr_init_tags  = 'zero'      ! initial tags: 'zero' | 'bulk' | 'fraction'
  wtr_init_frac  = 0.5         ! initial tag fraction when wtr_init_tags = 'fraction'
  wtr_tag_moisten = .false.    ! test mode: tags get the full forcing, like the bulk set
  wtr_tag_isotopes = .true.    ! .false.: tags for H2O only, isotopes only their bulk set
  wtr_lnd_init_dD   = 0.       ! initial delta D of the Noah-MP land water (permil, step 12)
  wtr_lnd_init_d18O = 0.       ! initial delta 18O of the Noah-MP land water (permil, step 12)
  wtr_ocn_dD     = 0.          ! delta D of the ocean surface water (permil, step 13)
  wtr_ocn_d18O   = 0.          ! delta 18O of the ocean surface water (permil, step 13)
/
```

| Variable | Type | Default | Allowed values |
|---|---|---|---|
| `tagging` | logical | `.false.` | |
| `wtr_species` | string list | `'H2O'` | `H2O`, `HDO`, `H218O`, no duplicates (isotopes: equilibrium fractionation since step 2a; surface evaporation with its own δ since steps 12 and 13, other sources at δ = 0) |
| `wtr_tag_names` | string list | `'COL'` | any names, no duplicates, up to 10 |
| `wtr_tag_source` | string list | `'surface'` | `surface` only for now |
| `wtr_bulk_check` | logical | `.true.` | for H2O only; isotopes always get a bulk set |
| `wtr_init_tags` | string | `'zero'` | `zero`, `bulk`, `fraction` |
| `wtr_init_frac` | real | `0.5` | 0 to 1 |
| `wtr_tag_isotopes` | logical | `.true.` | `.false.`: tag sets for H2O only, isotope species only their bulk set (2026-12-04; the 3D tag sum test then covers H2O only) |
| `wtr_tag_moisten` | logical | `.false.` | `.true.` only for testing (see §7, step 6 test C) |
| `wtr_lnd_init_dD`, `wtr_lnd_init_d18O` | real | `0.` | > −1000 ‰: initial δ of the water in the Noah-MP stores (isotope bulk sets; tags as their atmosphere, `wtr_init_tags`) |
| `wtr_ocn_dD`, `wtr_ocn_d18O` | real | `0.` | > −1000 ‰: δ of the ocean surface water (Craig-Gordon), also used for sea-ice sublimation (step 13) |

An invalid value stops the run with a message that starts with `water_tracers_config:`.


---

## 5. Tracer sets, names and index tables

### Sets

For each species, the code creates the optional bulk set and then one set per tag:

| Set | Species | Kind | Bulk set |
|---|---|---|---|
| 1 `H2O` | 1 (H2O) | 1 (bulk) | 1 (itself) |
| 2 `H2O_COL` | 1 (H2O) | 2 (tag) | 1 |

When `wtr_bulk_check = .false.`, H2O tags have bulk set `0`, which means the model water itself.

### Tracer names

Each set has 6 phases, named `<phase>_<set>`:

```
qv_H2O      ql_H2O      qi_H2O      qr_H2O      qs_H2O      qg_H2O
qv_H2O_COL  ql_H2O_COL  qi_H2O_COL  qr_H2O_COL  qs_H2O_COL  qg_H2O_COL
```

With the default namelist this gives 2 sets × 6 phases = **12 tracers**, added in memory after
the tracers from the tracer file (the file itself is not changed). Their type is generic (0),
so the convection schemes (samfdeepcnv, samfshalcnv) transport them with the mass flux, like
other generic tracers (selection `otsptflag` in `gfs_interstitial_setup_tracers`,
`scm/src/CCPP_typedefs.F90`). From step 8 only the vapour tracers are transported: the model
condensate (`ql`, `qi`, `qr`, `qs`, `qg`) is not transported by convection, so neither are the
tracer condensate phases.

With Thompson microphysics, `satmedmfvdifq` mixes only a fixed list of tracers (`nvdiff`, set
in `gfs_interstitial_setup_tracers`, copied in `GFS_PBL_generic_pre`): the water species,
number concentrations, ozone and TKE (10). Step 7a adds the 12 water tracers to this list,
just before TKE, which must stay last (`nvdiff` = 22).

### Index tables

The physics finds the tracers through these tables, which are stored in `GFS_control_type`:

| Field | Shape | Meaning |
|---|---|---|
| `wtr_idx(set, phase)` | (nset, 6) | position of the tracer in `qgrs` / `gq0` |
| `wtr_model_idx(phase)` | (6) | position of the model water (`ntqv, ntcw, ntiw, ntrw, ntsw, ntgl`), 0 if absent |
| `wtr_species(set)` | (nset) | 1 H2O, 2 HDO, 3 H218O |
| `wtr_kind(set)` | (nset) | 1 bulk, 2 tag |
| `wtr_bulk(set)` | (nset) | bulk set of this set (0 = model water) |

The phase order is always `qv, ql, qi, qr, qs, qg`. When tagging is off, `wtr_nset = 0` and
all of these arrays have size zero.

---

## 6. Changed files

### 6.1 Physics repository (`ccpp/physics`)

| File | Change |
|---|---|
| `physics/tools/water_tracers_config.F90` | **New (step 4).** Module `water_tracers_config`: reads `&water_tracer_nml` (`wtr_read_nml`), checks it, and builds sets, names and index tables (`wtr_nset`, `wtr_set_info`, `wtr_tracer_names`, `wtr_index_table`). This is a plain Fortran module, not a CCPP scheme. Step 6 adds the option `wtr_tag_moisten`. |
| `physics/tools/water_tracers_utils.F90` | **New (step 5).** Module `water_tracers_utils`, the helper used inside the schemes: `wtr_transfer(src_q, src_trc, dq, dst_trc, alpha)` moves `alpha × (src_trc / src_q) × dq` from a source tracer to a destination tracer (or out of the atmosphere when `dst_trc` is absent). Not capped (step 11): where the model takes more than a store holds and drives it negative (e.g. a deep-convection cloud top where the saturation value is < 0), the tracer follows at the same ratio, so a bulk set stays equal to the model; tags are reset to ≥ 0 by the host clip. To be revisited for isotopes (α ≠ 1). It is `elemental`. `wtr_alpha(species, process, temp)` is the fractionation hook (1 for H2O and tags; isotope values since step 2a, §7). Process ids `wtr_proc_*`. |
| `physics/tools/water_tracers_config.F90` (isotopes, step 1) | `HDO` and `H218O` are accepted in `wtr_species` (was "not implemented yet"). Isotopes are carried as R/R_VSMOW times the water (`Rstd` = 1, as in iCESM), so δ = 1000 (q_iso / q_H2O − 1) ‰. Nothing else changes: every scheme and host rule treats a set by its kind (bulk or tag), so an isotope bulk set gets the same sources as the H2O bulk set (initial water, forcing, surface evaporation, photochemistry source), i.e. at δ = 0, and the only species-dependent call, `wtr_alpha`, still returns 1. Isotope tags have the isotope bulk set as their bulk set (clip). |
| `physics/PBL/SATMEDMF/satmedmfvdifq.F` / `.meta` | **Step 7a.** New arguments `tagging, wtr_nset, wtr_nphase, wtr_kind, wtr_qflx`. One block after the surface boundary condition of `qv` (`f2(i,1) = q1(i,1,1) + dtdz1*evap`) gives the vapour tracer of each set its surface flux: bulk sets get `evap`; tags get `evap` when it is upward, and lose vapour at their lowest-layer ratio when it is downward (dew/frost: `wtr_transfer`, `wtr_proc_cond_liq` or `wtr_proc_dep_ice` below 273.15 K; fix commit after step 9). Fills `wtr_qflx = rho_a × flux`. `.meta`: the 5 arguments, `water_tracers_config.F90` dependency. **Step 7b.** New argument `wtr_species`, `water_tracers_utils.F90` dependency. (1) After `mfpbltq` / `mfscuq`: the model parcel entrains total water `qv + ql` and splits it into vapour and cloud water at each level; the tracer parcel of each set entrains its own `qv + ql` the same way, is scaled by the model's total-water change in the split, and its cloud water is condensed from it with `wtr_transfer` (`wtr_proc_cond_liq`, α hook). This replaces the passive entrainment of the `qv` and `ql` tracers in `qcko` / `qcdo`. (2) After the solver, where negative cloud water or rain borrows vapour in the same layer, the net vapour given to cloud water and to rain by the two borrowings is moved in one block after both, from each vapour tracer to its cloud-water / rain tracer (one `wtr_transfer` per destination, no fractionation: a numerical fix). **Changed 2026-12-16 (§7):** the two borrowings are repeated on each set's own water instead (the old move left isotope cloud water where the model had none). |
| `physics/tools/water_tracers_utils.F90` (step 10) | Three more helpers. `wtr_exchange`: two-way move between two stores with the α of each direction (one fractionating process, e.g. condensation/evaporation). `wtr_net`: one net, non-fractionating change of n stores after a list of model steps (losers give tracer at their own ratio into a pool, gainers get the pool ratio; water the model creates gets a given ratio). `wtr_sediment`: one net sedimentation of a species in a column (all sub-steps together), rebuilding the flux out of each level from the model mass budget, top down. |
| `physics/MP/Thompson/module_mp_thompson.F90` | **Step 10.** `mp_gt_driver`: new arguments `wtr_nset, wtr_species, wtr_q, wtr_ppt`; copies each column's tracers in and out of the column routine; tracer surface precipitation of the last inner step (like `RAINNCV`); vapour created by the negative-`qv` reset (1e-7) gets the column vapour ratio of each set. `mp_thompson` (column): (1) after the process rates, vapour ↔ ice, snow, graupel are one `wtr_exchange` each (`wtr_proc_dep_ice` / `wtr_proc_subl_ice`), and every other process (autoconversion, accretion, riming, collection, melting, freezing, clipping on entry) is one `wtr_net` per level; (2) cloud condensation/evaporation `prw_vcd`: one `wtr_exchange` (`cond_liq` / `evap_liq`); (3) rain evaporation `prv_rev`: one `wtr_transfer` (`evap_liq`); (4) sedimentation of cloud, ice, rain, snow, graupel: one `wtr_sediment` each, giving the tracer surface precipitation; (5) instant melting/freezing and the final floors/clips: one `wtr_net` per level. An internal routine `wtr_state` gives the model water at each stage. |
| `physics/CONV/SAMF/samfshalcnv.f`, `samfdeepcnv.f` (with step 10) | **Ratio limiter.** The SAMF transport is explicit and its mass flux can move several layers' mass per step (on `twpice` 3–5 layers per 600 s step below 250 hPa). The model vapour stays stable because it is held at saturation, but tracer compositions are not: small bulk − model differences grew 3–4 times per deep-convection call (found with temporary per-scheme checks). After each scheme, each vapour tracer's ratio to the model vapour is now kept within the range it had in the column (levels 1..ktcon) before the scheme. Done by one helper call per column and set, `wtr_ratio_limit` in `water_tracers_utils.F90` (moved there from inline code in both schemes after step 10). Mixing and rain evaporation cannot leave that range, so only the unstable overshoot is cut. Exact for the bulk set (ratio 1); tags stay bounded; tag mass is not exactly conserved where the limiter acts. |
| `physics/MP/Thompson/mp_thompson.F90` / `.meta` | **Step 10.** New arguments `tagging, wtr_nset, wtr_nphase, wtr_idx, wtr_species, gq0, wtr_rainmp, wtr_snowmp`. Converts the tracers to mixing ratio like the model water (vapour always, condensate when `convert_dry_rho`), passes them to `mp_gt_driver`, converts back, writes their tendencies to `ten_q` (applied by `GFS_MP_generic_post`) and adds their surface rain / snow+ice+graupel to `wtr_rainmp` / `wtr_snowmp`. `.meta`: the arguments and the `water_tracers_utils.F90` dependency. |
| `physics/Interstitials/UFS_SCM_NEPTUNE/GFS_photochemistry.F90` / `.meta` | **Step 11.** New arguments `tagging, wtr_nset, wtr_idx, wtr_kind, wtr_tag_moisten`. The scheme updates vapour as `h2o_new = h2o·f + S` (relaxation and production). Two more calls of `h2ophys%run`, on a field of zeros and on a field of ones, give the source `S` and `f + S`; every set keeps the fraction `f` of its vapour (a loss at its own ratio; written as `tracer·f` so it also follows the model where vapour is negative, e.g. a dry tropopause where the forcing pushes `qv` below Thompson's 1e-10 floor). `S` is chemistry water: bulk sets get it, tags only in test mode; a negative `S` is a loss at the set's ratio. Tendencies go to `ten_q` (applied by `GFS_photochemistry_post`). |
| `physics/CONV/SAMF/samfdeepcnv.f` / `.meta` | **Step 9.** Same arguments and pattern as `samfshalcnv` (step 8), with `wtr_raincd`. In addition: `wpwav` = tracer part of the column condensate `pwavo`; the downdraft vapour tracer `ecdo` is entrained like `qcdo` (kept in `wqcd`), then gets rain evaporation at the composition `wpwav/pwavo` (`wtr_transfer`, `wtr_proc_evap_liq`) or condenses where supersaturated (`wtr_proc_cond_liq`) to follow `qrcdo`; `wpwdo` = tracer `pwdo`. The model tendency uses `qcdo` at k-1 and `qrcdo` at k, the tracer loop `ecdo` at both: one block adds the k-1 difference. Tracer rain = updraft + downdraft share; rain evaporation, reset where the model rain is ≤ 0, and detrained ice/liquid as in step 8 (only where the model rain > 0). `GFS_DCNV_generic_post` is unchanged. |
| `physics/CONV/SAMF/samfshalcnv.f` / `.meta` | **Step 8.** New arguments `tagging, wtr_nset, wtr_nphase, wtr_idx, wtr_species, otsptflag, wtr_raincs`; `water_tracers_utils.F90` dependency. The vapour tracer of each set (found in `qtr` from `otsptflag`): (1) on interface levels it is set to the model `qo` times its tracer/model ratio; (2) its updraft value `ecko` is recomputed like `qcko` and gives its share of the condensate removed at each level and at cloud top (`wtr_transfer`, `wtr_proc_cond_liq`); `wrt` keeps that share per level; (3) tracer rain collects `wrt × pwo`, rain evaporation is `wtr_transfer` (`wtr_proc_evap_liq`) back into the vapour tracer, the final rain reset is mirrored and the result goes to `wtr_raincs`; (4) detrained cloud water `wrt × dellal` is split into ice/liquid like the model (a ratio, no fractionation) and returned as tendencies of the `ql`/`qi` tracers (`ten_q`). The tendency, subsidence and feedback code already treats tracers like `q1` and is unchanged. |
| `physics/Interstitials/UFS_SCM_NEPTUNE/GFS_PBL_generic_pre.F90` / `.meta` | **Step 7a.** New arguments `tagging, wtr_nset, wtr_nphase, wtr_idx`. When `nvdiff ≠ ntrac` (e.g. Thompson), copies the water tracers into `vdftra`, just before TKE. |
| `physics/Interstitials/UFS_SCM_NEPTUNE/GFS_PBL_generic_post.F90` / `.meta` | **Step 7a.** Same arguments. Maps the PBL tendencies of the water tracers back to `dqdt` (`ten_q`). |
| `physics/tools/water_tracers_land.F90` | **New (step 12).** Module `water_tracers_land`: `wtr_lnd_step`, one step of one set in the Noah-MP land stores of one point, built from the model stores before and after and Noah-MP's fluxes (§7, step 12). Flux ids `wtr_lflx_*`, `wtr_lnd_nflx` = 7, kinetic exponent of soil evaporation `wtr_lnd_nkin_soil` = 0.67. |
| `physics/tools/water_tracers_utils.F90` (step 12) | New `wtr_alpha_cg(species, ts, h, rs, rv, nkin)`: Craig-Gordon factor R_E/R_s for evaporation from a surface water store; 1 for H2O. |
| `physics/tools/water_tracers_config.F90` (step 12) | namelist `wtr_lnd_init_dD`, `wtr_lnd_init_d18O` (config field `lnd_init_delta`). |
| `physics/SFC_Models/Land/Noahmp/noahmpdrv.F90` / `.meta` | **Step 12.** New arguments `tagging, wtr_nset, wtr_nlnd, wtr_idx, wtr_species, wtr_kind, wtr_bulk, wtr_tag_frac, qgrs, wtr_prcp_prv, wtr_lnd, wtr_lnd_flx, wtr_evap_lnd`; dependencies `water_tracers_config/utils/land`, `water_isotopes`. Two tracer blocks, Noah-MP itself untouched: before the `noahmp_sflx` / `noahmp_glacier` call, the model stores and the root-uptake share of each soil layer (Noah-MP's `btrani`, `opt_btr = 1` form); after the unit change of `evap`, the ratios of every set (precipitation, lowest-layer vapour, dew/frost with α, Craig-Gordon α of soil evaporation from the species' bulk set), one `wtr_lnd_step` per set, and the tracer surface flux `wtr_evap_lnd` (each part of the land evaporation as its latent heat flux / (ρ L_v) × the set's tracer/model ratio of that part). |
| `physics/Interstitials/UFS_SCM_NEPTUNE/GFS_surface_composites_post.F90` / `.meta` | **Step 12.** New arguments `tagging, wtr_frac_lnd`: the weight of the land flux in the composite `evap` (`landfrac` on a fractional grid, else 1 over land, 0 elsewhere). |
| `physics/PBL/SATMEDMF/satmedmfvdifq.F` / `.meta` (step 12) | New arguments `evap_land, wtr_frac_lnd, wtr_evap_lnd`. In the surface-flux block: H2O sets (bulk and tags) unchanged (`evap`); isotope sets get `wtr_frac_lnd × wtr_evap_lnd` over land, and the rest of `evap` (other surfaces) as before. Without land (`wtr_frac_lnd` = 0) the block is the same as before. |
| `physics/tools/water_tracers_config.F90` (step 13) | Namelist `wtr_ocn_dD`, `wtr_ocn_d18O` (config field `ocn_delta`). |
| `physics/tools/water_tracers_utils.F90` (step 13) | `wtr_alpha_cg`: new optional `akin`, the kinetic factor 1 − k itself (used instead of (D_i/D)^n). Land calls do not pass it and compute as before. |
| `physics/Interstitials/UFS_SCM_NEPTUNE/GFS_surface_composites_post.F90` / `.meta` (step 13) | New arguments `wtr_nset, wtr_idx, wtr_species, wtr_kind, wtr_bulk, wtr_tag_frac, wtr_ocn_r, qgrs, wtr_frac_wat, wtr_evap_wat`; dependencies `water_tracers_config/utils`, `water_isotopes`. Keeps `cice` before the compositing (`wcice`); after it, with the open-water and sea-ice weights of the composite `evap`, fills `wtr_frac_wat` (their sum) and `wtr_evap_wat` per isotope set (flux per unit of that part, §7 step 13). The model compositing is unchanged. |
| `physics/tools/water_tracers_utils.F90` (step 2b) | `wtr_alpha(dep_ice)`: α_i × kinetic factor below 253.15 K (`wiso_akci`, Jouzel & Merlivat 1984, as iCESM). New `wtr_alpha_mixed(species, temp, t_ice, t_liq)`: α of condensate that is partly ice, `(1 − f_ice) α(cond_liq) + f_ice α(dep_ice)`, f_ice linear from 0 at `t_liq` to 1 at `t_ice`; exactly α(cond_liq) above `t_liq`, exactly 1 for H2O. |
| `physics/CONV/SAMF/samfdeepcnv.f`, `samfshalcnv.f` (step 2b) | Updraft condensate and cloud-top water: `wtr_alpha_mixed(…, to, tf, tcr)` in place of the liquid α, i.e. the scheme's own liquid/ice split of its detrained cloud water (263.16 K to 233.16 K). No new arguments, no `.meta` change. |
| `physics/tools/water_tracers_utils.F90` (steps 2c, 2d) | New `wtr_alpha_evap(species, temp, rh)` (rain evaporation into unsaturated air, iCESM `wiso_akel`), `wtr_rain_fequil` (fraction of the rain that equilibrates, Lee & Fung adjustment time via `wiso_equil_time`), `wtr_rain_exchange` (rain tracer relaxes by that fraction toward equilibrium with the vapour, no water moved), `wtr_drop_radius` (Marshall-Palmer). |
| `physics/tools/water_isotopes.F90` (step 2c) | `wiso_equil_time`: optional exposure time `texp` (rain held in a layer for a step) in place of the fall time through the layer. |
| `physics/MP/Thompson/module_mp_thompson.F90` (steps 2c, 2d) | Rain evaporation: `wtr_alpha_evap` with rh = qv/qvs. After the rain-evaporation loop, one `wtr_rain_exchange` per level with rain and set (not the H2O bulk set), exposure the time step, drop radius from rain mass and number. The column routine gets `wtr_kind` (argument `wkind`). |
| `physics/CONV/SAMF/samfdeepcnv.f`, `samfshalcnv.f` (steps 2c, 2d) | Rain evaporation below cloud and in the deep downdraft: `wtr_alpha_evap`. Below cloud, wherever the rain could evaporate into the layer (`flg`, k < ktcon): one `wtr_rain_exchange` per set (not the H2O bulk set), fall time through the layer, radius from the rain rate; the vapour change also goes into `wiev`, so the isotope sub-stepping keeps it. No new arguments, no `.meta` change. |
| `physics/CONV/SAMF/samfdeepcnv.f`, `samfshalcnv.f` (tests C/D fix, 2026-12-10) | After the isotope sub-stepping, isotope bulk sets also get `wtr_ratio_limit` (ratio to the model vapour kept within the column range before the scheme), as isotope tags against their H2O tag. |
| `physics/CONV/SAMF/samfdeepcnv.f`, `samfshalcnv.f`, `physics/tools/water_tracers_utils.F90` (fraction-test fixes, 2026-12-10) | Isotope sub-stepping: the twin is the H2O set of the same kind for bulk sets and tags (`wtr_h2o_twin`). `wtr_ratio_limit`: new optional `qsel`, levels selected by the model water > `wtr_qmin_ratio` (1e-7); the column ratio `wrc` uses the same levels for every isotope set. Rain–vapour exchange below cloud: the vapour the rain meets is the level's isotope ratio before the scheme × the model vapour now (it used the scheme's explicit isotope values, which the sub-stepping replaces). Where the twin has no sub-stepped ratio: the isotope keeps its ratio to the twin before the scheme (column ratio where the level has no water). §7. |
| `physics/Interstitials/UFS_SCM_NEPTUNE/GFS_surface_composites_post.F90` / `.meta` (land snow fix, 2026-12-11) | New argument `wtr_lnd`. On a fractional grid the model's land snow of the next step is the composited `weasd` (`landfrac × weasd_lnd` + snow on ice; `GFS_surface_composites_pre` copies it back as `weasd_lnd`), so it changes outside Noah-MP. The tracer snow pack (store 2) follows at its own ratio; snow put into an empty land store gets ratio 1 (bulk sets) or 0 (tags). §7. |
| `scm/src/scm_water_tracers.F90` (tests C/D fix, 2026-12-10) | `wtr_host_forcing` test mode: tags get the forcing of their bulk set (isotope tags dry at their own ratio). |
| `physics/PBL/SATMEDMF/satmedmfvdifq.F` / `.meta` (step 13) | New arguments `wtr_frac_wat, wtr_evap_wat`. Isotope sets where `wtr_frac_wat > 0` take `wtr_frac_wat × wtr_evap_wat` for all of the non-land flux (in place of `evap` or the dew path); land part as in step 12. H2O sets unchanged. Without `GFS_surface_composites_post` (`_ps` suite) `wtr_frac_wat` = 0 and the block is the same as before. |
| `physics/SFC_Models/Land/Noahmp/module_sf_noahmplsm.F90` (2026-12-15) | Diagnostic outputs only, no calculation changed: `vege_flux` returns the ground conductance of `evg` (`cev`) and the canopy-air vapour conductance `rhoair·cpair·caw/gammag`; `bare_flux` the conductance of `evb`; `energy` turns them into mass units (÷ `latheag`) and gives the ground vapour pressures that reproduce `evg` and `evb` exactly (`eah + evg/cev`, `eair + evb/cev`, after the last `tg` update); `noahmp_sflx` passes these 5 values and `eair` out. |
| `physics/SFC_Models/Land/Noahmp/noahmpdrv.F90` (2026-12-15) | Takes the 6 new outputs of `noahmp_sflx` (0 on glacier points). Ground evaporation of isotope sets in iCLM's flux form (internal function `wtr_noahmp_gev_ratio`, canopy-air steady state with `wtr_noahmp_canopy_ratios`) in place of `wtr_alpha_cg`: soil `a_soil` from the species' bulk set, dew on soil of isotope sets. H2O sets unchanged. No `.meta` change. §7. |
| `physics/Interstitials/UFS_SCM_NEPTUNE/GFS_surface_composites_post.F90` (2026-12-15) | Open-water isotope flux in iCESM's flux form with NSST's `chh_wat`, `qss_wat`, `tsfc_wat`, any sign; sea-spray part of `evap_wat` at the ocean ratio; tags from the bulk set's net flux. No new arguments, no `.meta` change. §7. |

### 6.2 SCM repository

| File | Change |
|---|---|
| `scm/src/scm_input.F90` | New routine `add_water_tracers`, called right after `get_tracers` in `get_config_nml`. When tagging is on, it appends the water tracer names (type 0) and prints `water tracers: tagging on, N tracers added:`. Step 6: keeps the namelist settings in `wtr_host_cfg`. |
| `scm/src/GFS_typedefs.F90` | 8 new fields in `GFS_control_type` (step 11: + `wtr_tag_moisten`, copied from the namelist so the physics can use the test mode) (see §5). In `control_initialize`, after the tracer indices are set, it reads `&water_tracer_nml`, fills the index tables and prints the sets (master task only). |
| `scm/src/GFS_typedefs.meta` | Metadata for the 8 new fields (step 11: + `wtr_tag_moisten`, standard name `flag_for_water_tracer_tags_getting_non_surface_water_sources`). Adds `tools/water_tracers_config.F90` and (step 5) `tools/water_tracers_utils.F90` to `dependencies`. |
| `scm/src/scm_water_tracers.F90` | **New (step 6).** Host rules, all called only when tagging is on: `wtr_host_init` (initial values), `wtr_host_forcing` (large-scale forcing of the vapour tracers), `wtr_host_clip` (0 ≤ tag ≤ bulk), `wtr_output_init` / `wtr_output_append` (output fields, §6.4). |
| `scm/src/scm.F90` | Step 6: calls `wtr_host_init` right after `ccpp_physics_init`. |
| `scm/src/scm_time_integration.F90` | Step 6: calls `wtr_host_forcing` after `apply_forcing_DEPHY`, and `wtr_host_clip` after the physics (after the state is copied to time level 1). |
| `scm/src/scm_time_integration.meta` | Step 6: adds `scm_water_tracers.F90` to `dependencies`. |
| `scm/src/scm_output.F90` | Step 6: calls `wtr_output_init` and `wtr_output_append` when tagging is on. |
| `scm/src/CCPP_typedefs.F90` / `.meta` | Step 6: 5 per-time-step arrays in `GFS_interstitial_type`, shape (column, set), filled by the schemes in Phase 2 and reset to 0 every step (§6.3). Zero size when tagging is off. Step 7a: in `gfs_interstitial_setup_tracers`, `nvdiff` grows by `wtr_nset × wtr_nphase` when tagging is on and `nvdiff ≠ ntrac`, before the TKE position (`ntkev`) is set. Step 8: the water tracer phases `ql … qg` are left out of convective transport (`otsptflag`). |
| `scm/src/GFS_typedefs.F90` / `.meta` (step 12) | `GFS_control_type`: `wtr_nlnd` (= `lsoil_lsm` + 3), `wtr_nlflx` (= 7). `GFS_sfcprop_type`: `wtr_lnd(im, wtr_nlnd, nset)` (tracer in the land stores, mm) and `wtr_prcp_prv(im, nset)` (tracer precipitation of the last step, m). Dependency `tools/water_tracers_land.F90`. |
| `scm/src/CCPP_typedefs.F90` / `.meta` (step 12) | Per-step arrays `wtr_evap_lnd(im, nset)`, `wtr_frac_lnd(im)`, `wtr_lnd_flx(im, 7, nset)`, reset to 0 every step. |
| `scm/src/CCPP_typedefs.F90` / `.meta` (step 13) | Per-step arrays `wtr_evap_wat(im, nset)`, `wtr_frac_wat(im)`, reset to 0 every step. |
| `scm/src/GFS_typedefs.F90` / `.meta` (step 13) | `GFS_control_type`: `wtr_ocn_r(nset)` = 1 + `ocn_delta`/1000 of the set's species (1 for H2O). |
| `scm/src/scm_water_tracers.F90` (step 12) | New `wtr_host_land_init` (after `wtr_host_init`: tracer land stores = model stores × (1 + δ/1000) for bulk sets, tags by `wtr_init_tags`; Noah-MP only) and `wtr_host_land_save` (after the clip: the step's tracer precipitation into `wtr_prcp_prv`). Output: land stores and fluxes of the model and of each set (§6.4). `wtr_output_init` gets the soil dimension. |
| `scm/src/scm.F90`, `scm_time_integration.F90`, `scm_output.F90` (step 12) | Calls of `wtr_host_land_init`, `wtr_host_land_save`; soil dimension passed to `wtr_output_init`. |
| `ccpp/physics_namelists/input_GFS_v17_p8_ugwpv1.nml` | `&water_tracer_nml` group appended, `tagging = .false.` (step 6: `wtr_tag_moisten = .false.`; step 13: `wtr_ocn_dD`, `wtr_ocn_d18O` = 0.) |
| `ccpp/physics_namelists/input_GFS_v17_p8_ugwpv1_ps.nml` | same |
| `.gitmodules` | `ccpp-physics` URL points to `Asiyaabs/ccpp-physics` |
| `scm/etc/case_config/flux_chaz_2022081500.nml` | **New** case (August) |
| `scm/etc/case_config/flux_chaz_2023011500.nml` | **New** case (January) |
| `scm/etc/case_config/flux_chaz_2023031400.nml` | **New** case (March) |

### 6.3 New CCPP standard names

| Standard name | Field |
|---|---|
| `flag_for_water_tracers` | `tagging` |
| `number_of_water_tracer_sets` | `wtr_nset` |
| `number_of_water_tracer_phases` | `wtr_nphase` |
| `index_of_water_tracers_in_tracer_concentration_array` | `wtr_idx` |
| `index_of_model_water_per_water_tracer_phase_in_tracer_concentration_array` | `wtr_model_idx` |
| `species_of_water_tracer_sets` | `wtr_species` |
| `kind_of_water_tracer_sets` | `wtr_kind` |
| `bulk_set_of_water_tracer_sets` | `wtr_bulk` |
| `lwe_thickness_of_deep_convective_precipitation_amount_of_water_tracers` | `wtr_raincd` (m per step) |
| `lwe_thickness_of_shallow_convective_precipitation_amount_of_water_tracers` | `wtr_raincs` (m per step) |
| `lwe_thickness_of_explicit_rain_amount_of_water_tracers` | `wtr_rainmp` (m per step) |
| `lwe_thickness_of_explicit_frozen_precipitation_amount_of_water_tracers` | `wtr_snowmp` (snow + ice + graupel, m per step) |
| `surface_upward_water_flux_of_water_tracers` | `wtr_qflx` (kg m-2 s-1) |
| `number_of_water_tracer_land_stores` | `wtr_nlnd` (step 12) |
| `number_of_water_tracer_land_fluxes` | `wtr_nlflx` (step 12) |
| `water_tracers_in_land_water_stores` | `wtr_lnd` (mm, step 12) |
| `lwe_thickness_of_precipitation_amount_of_water_tracers_on_previous_timestep` | `wtr_prcp_prv` (m, step 12) |
| `land_water_fluxes_of_water_tracers` | `wtr_lnd_flx` (mm s-1, step 12) |
| `kinematic_surface_upward_water_flux_of_water_tracers_over_land` | `wtr_evap_lnd` (kg kg-1 m s-1, step 12) |
| `land_weight_of_surface_upward_water_flux_for_water_tracers` | `wtr_frac_lnd` (step 12) |
| `isotope_ratio_of_ocean_water_for_water_tracer_sets` | `wtr_ocn_r` (R/R_VSMOW, step 13) |
| `kinematic_surface_upward_water_flux_of_water_tracers_over_water_and_sea_ice` | `wtr_evap_wat` (kg kg-1 m s-1, step 13) |
| `water_and_sea_ice_weight_of_surface_upward_water_flux_for_water_tracers` | `wtr_frac_wat` (step 13) |

### 6.4 Host rules and output (step 6)

| Rule | What happens |
|---|---|
| Initial values | Bulk sets = model water. Tags = 0, model water, or `wtr_init_frac` × model water (`wtr_init_tags`). Set after `ccpp_physics_init`, so they start from the same water as the physics. |
| Forcing | With `dqv = dt × qv_force_tend` (the increment the model vapour gets): bulk sets get `+ dqv`; tags lose vapour at their own ratio when `dqv < 0` and get nothing when `dqv > 0` (advected vapour did not evaporate in the column). With `wtr_tag_moisten = .true.`, tags get `+ dqv` like the bulk set. |
| Clipping | After the physics: `0 ≤ tag ≤ max(bulk, 0)` for each phase. The bulk set is the H2O bulk set, or the model water if there is none. The H2O bulk set is not clipped. **2026-12-17:** isotope bulk sets: negative water → 0, all phases, as iCESM's `qneg3` (§7). |

New fields in `output.nc` (instantaneous, only when tagging is on):

| Field | Meaning | Units |
|---|---|---|
| `qv_<set>` … `qg_<set>` | water tracers | kg kg-1 |
| `PRECC` | model convective precipitation (deep + shallow) | m s-1 |
| `PRECSC` | model convective snow (`PRECC` where `tsfc < 273.15 K`, as in `GFS_MP_generic_post`) | m s-1 |
| `PRECL` | model large-scale (microphysics) precipitation | m s-1 |
| `PRECSL` | model large-scale snow + ice + graupel | m s-1 |
| `PRECT` | model total precipitation | m s-1 |
| `QFLX` | model surface upward water flux | kg m-2 s-1 |
| `PRECRC_<set>r`, `PRECSC_<set>s` | convective rain / snow of each set | m s-1 |
| `PRECRL_<set>R`, `PRECSL_<set>S` | large-scale rain / snow + ice + graupel of each set | m s-1 |
| `QFLX_<set>` | surface upward water flux of each set | kg m-2 s-1 |
| `LWCAN`, `LWSNOW`, `LWSOIL` (soil dim), `LWAQ` [`_<set>`] | Noah-MP stores of the model [of each set] (step 12, Noah-MP only) | mm |
| `LECAN`, `LETRAN`, `LRUNOFF` [`_<set>`] | canopy evaporation, transpiration, runoff | kg m-2 s-1 |
| `LEDIR` | model ground evaporation (soil + snow; < 0 dew/frost) | kg m-2 s-1 |
| `LESOIL_<set>`, `LESNOW_<set>`, `LDEW_<set>`, `LPRCP_<set>` | soil evaporation, snow sublimation, dew + frost, precipitation reaching the land (previous step's) of each set | kg m-2 s-1 |

The per-set precipitation and flux fields stay 0 until the scheme that produces them is done
(convection, Thompson, surface).

### 6.5 Not tracked in git

Input data (`scm/data/processed_case_input`, `physics_input_data`, `comparison_data`),
`scm/run/` and private notes (`notes/`) are listed in `.git/info/exclude`.

NYS Mesonet test cases other than Chazy are local only (not committed): the drivers
`flux_<site>_<date>_SCM_driver.nc` are copied from the earlier ufscasegen output
(`ccpp-scm_dev_NOAH_mp/scm/data/processed_case_input`), and each case has a config in
`scm/etc/case_config/` with the same settings as the Claryville configs (land, `model_ics`, 2 h
relaxation; the old configs' `input_type=1` left out). Sites: Claryville (`clar`, August, January,
March), and for 2023-03-14 only Ontario (`onta`), Warsaw (`wars`), Staten Island (`stat`),
Fredonia (`fred`), Burt (`burt`), Redfield (`redf`), Voorheesville (`voor`) and Southold (`sout`).
Before running them, load the model environment (`source setup_scm.sh` in the repository top);
without it `run_scm.py` stops with `No module named 'f90nml'`.

> **Build note:** in v8, capgen runs only when cmake runs. After adding a file or changing a
> `.meta` file, re-run `cmake -DCCPP_SUITES=SCM_GFS_v17_p8_ugwpv1,SCM_GFS_v17_p8_ugwpv1_ps ../..` in
> `scm/bin` before `make`. Both suites are needed: the SGP and LASSO cases run the `_ps` suite
> (otherwise the run stops with `ccpp_register: unknown suite: SCM_GFS_v17_p8_ugwpv1_ps`).

---

## 7. Tests

Build: Intel oneAPI 2025.3.1, spack-stack 2.1.1 (`module load derecho_intel/2.1.1`), Derecho.

### Step 4, test 1: tagging off gives the same answer (✅ passed, 2026-11-02)

All six cases were run with `tagging = .false.` using the step-4 executable and compared
with the v8.0.0 baseline (`/glade/work/asiyab/SWI_NCAR/baseline_v8/`) by `cmp`:

| Case | Run length (s) | Status | `output.nc` vs baseline |
|---|---|---|---|
| `flux_chaz_2022081500` | 172800 | 0 | byte-identical |
| `flux_chaz_2023011500` | 172800 | 0 | byte-identical |
| `flux_chaz_2023031400` | 172800 | 0 | byte-identical |
| `gabls3_noahmp` | 86400 | 0 | byte-identical |
| `MOSAiC-AMPS` | 604800 | 0 | byte-identical |
| `twpice` | 2138400 | 0 | byte-identical |

### Step 4, test 2: tagging on (✅ passed, 2026-11-02)

Result for `flux_chaz_2022081500`: status 0, `output.nc` byte-identical to the baseline, and the log shows

```
water tracers: tagging on, 12 tracers added:
qv_H2O      ql_H2O      qi_H2O      qr_H2O      qs_H2O      qg_H2O
qv_H2O_COL  ql_H2O_COL  qi_H2O_COL  qr_H2O_COL  qs_H2O_COL  qg_H2O_COL
...
water tracers: tagging on, 2 sets
set     H2O     species 1 kind 1 bulk set 1 tracer idx 13 14 15 16 17 18
set H2O_COL     species 1 kind 2 bulk set 1 tracer idx 19 20 21 22 23 24
```

The 12 tracers from the tracer file come first (24 tracers in total).

How to repeat the test:

Run `flux_chaz_2022081500` with `tagging = .true.`. Add `-v` to `run_scm.py`, because
without it the model's own printout (including the water-tracer lines) is not written to the log:

```bash
cd scm/bin
qcmd -V -A <project> --ntasks 1 -l walltime=02:00:00 -- python run_scm.py -c flux_chaz_2022081500 -s SCM_GFS_v17_p8_ugwpv1 -v > run_flux_chaz_2022081500_tagon.log 2>&1
grep -A3 "water tracers" run_flux_chaz_2022081500_tagon.log
```

Expected:

- The log lists 12 tracers (`qv_H2O … qg_H2O_COL`) and 2 sets with their tracer indices.
- The model fields in `output.nc` are the same as the baseline, because the tracers are not
  written to the output until step 6 and they don't feed back on the physics.

### Steps 5 and 6 (✅ passed, 2026-11-02)

Cases `flux_chaz_2022081500` (dry: no clouds, no precipitation) and `twpice` (wet). Checks done with a small
netCDF script comparing `output.nc` with the baseline.

**Test A, tagging off:** `flux_chaz_2022081500` and `twpice`, `output.nc` byte-identical to the baseline.

**Test B, tagging on** (`wtr_init_tags = 'zero'`):

| Check | Result |
|---|---|
| Model fields vs baseline | none differ |
| Bulk = model water at t = 0 (`qv`, `ql`, `qi`) | max difference 0 |
| `qv_H2O_COL` | stays 0 (no source of tagged water yet) |
| Tags ≥ 0 and ≤ bulk | yes |
| `PRECT - PRECC - PRECL` | 0 (this case has no precipitation) |

`qv_H2O` drifts away from `qv` and goes negative (down to −1.3e-2) after about 5 h. This is
expected: the bulk set gets the forcing but not yet the physics sources (surface evaporation
through the PBL), and the PBL does not mix the tracers yet. Phase 2 closes this gap.

**Test B on a wet case** (`twpice`, 595 hourly outputs, convection and rain), tagging on,
`wtr_init_tags = 'zero'`:

| Check | Result |
|---|---|
| Model fields vs baseline | none differ |
| Bulk = model water at t = 0 | max difference 0 |
| `PRECT` vs the existing `tprcp_rate_inst` | identical |
| `PRECT - PRECC - PRECL` | ≤ 5.7e-14 m s-1 (float rounding), with `PRECT` up to 2.3e-6 m s-1 (8 mm h-1) |
| `PRECSC`, `PRECSL` | 0 (tropical case: no frozen precipitation at the surface) |
| `QFLX × L_v` vs `lhf` | equal to 3e-5 W m-2 (`lhf` up to 425 W m-2) |
| Tracer precipitation and flux fields | 0 (no scheme fills them yet) |
| `ql_H2O` … `qg_H2O` | 0 (no cloud at t = 0, and no scheme condenses into the tracers yet) |

`qv_H2O` is already 1.2e-2 away from `qv` after the first hour and grows to 0.27 kg kg-1:
the bulk vapour gets the strong moistening of the forcing but never condenses or rains out.
This is the expected state before Phase 2.

**Test C, test mode** (`wtr_init_tags = 'bulk'`, `wtr_tag_moisten = .true.`): wherever the bulk
set is ≥ 0, `qv_H2O_COL = qv_H2O` exactly (difference 0.0). The only differences (989 of 6223
points) are where the bulk set is negative and the clip sets the tag to 0, as intended.

### Step 7a, PBL mixing and surface evaporation (✅ passed, 2026-11-04)

Case `flux_chaz_2022081500` (dry: no clouds, no precipitation, so only the forcing and the PBL
change the water), 48 h, hourly output.

**Test A, tagging off:** `flux_chaz_2022081500` and `twpice`, `output.nc` byte-identical to the
baseline (`cmp`, run with the 7b build).

**Test B, tagging on** (`wtr_init_tags = 'zero'`):

| Check | Result |
|---|---|
| Model fields vs baseline | none differ |
| `qv_H2O` vs `qv`, troposphere, first 39 h | column totals equal to ~1e-6 (before 7a: off by up to 1.3e-2) |
| `qv_H2O` vs `qv`, model top | up to 1e-7: stratospheric water photochemistry (`h2o_phys`), not yet applied to the tracers |
| `QFLX_H2O` vs `QFLX` | equal to 0.3 % (2e-7 of 1.1e-4 kg m-2 s-1): `QFLX_H2O` uses the air density inside the PBL scheme, `QFLX` the density at the end of the step |
| `qv_H2O_COL` | grows from 0 (column sum 0.034 after 24 h); `QFLX_H2O_COL` ≥ 0 except for dew |
| Tags ≥ 0 and ≤ bulk | yes |

After 40 h the forcing dries the whole column (model vapour column from 0.27 to 3e-6) and
pushes `qv` below zero. Thompson microphysics resets negative `qv` to 1e-7
(`module_mp_thompson.F90`, l. 1634), which adds water; the bulk set does not follow this reset
and goes down to −1.4e-3 at 974 hPa. This is a Thompson step item, not a PBL error.

**Test C, test mode** (`wtr_init_tags = 'bulk'`, `wtr_tag_moisten = .true.`): wherever the bulk
set is ≥ 0, `qv_H2O_COL = qv_H2O` exactly (difference 0.0), and `QFLX_H2O_COL = QFLX_H2O`
exactly. The only differences (406 points, all in the last hours) are where the bulk set is
negative and the clip sets the tag to 0.

### Step 7b, PBL condensation and negative-water fixes (✅ passed, 2026-11-04)

**Test A, tagging off:** see step 7a (same build).

**Test C, test mode** (`wtr_init_tags = 'bulk'`, `wtr_tag_moisten = .true.`), `twpice`:

| Check | Result |
|---|---|
| Model fields vs baseline | none differ |
| Tag vs bulk, every phase, where bulk ≥ 0 | 0.0 |
| Tag vs bulk where bulk < 0 | 2 points, bulk −5e-20 (`ql`) and −3e-26 (`qr`): rounding at zero, clipped |
| `ql_H2O`, `qr_H2O` | now non-zero (up to 3.6e-3 and 4.5e-7 kg kg-1); before 7b they stayed 0 |
| `QFLX_H2O_COL` vs `QFLX_H2O` | 0.0 |

`flux_chaz_2022081500` test C gives the same result as in step 7a.

On `twpice` the bulk set still differs from the model water (`qv` up to 3.3e-2, `ql_H2O` up to
3.6e-3 against 9.5e-4 in the model, `qi_H2O` = 0): convection and Thompson do not condense,
rain out or freeze the tracers yet. This closes with those steps.

### Step 8, shallow convection (✅ passed, 2026-11-04)

**Test C, test mode**, `twpice`:

| Check | Result |
|---|---|
| Model fields vs baseline | none differ |
| Tag vs bulk, every phase, where bulk ≥ 0 | 0.0 |
| Tag vs bulk where bulk < 0 | 6 points, bulk ≥ −9e-19: rounding at zero, clipped |
| Convective precipitation, tag vs bulk | 0.0 |
| `QFLX_H2O_COL` vs `QFLX_H2O` | 0.0 |

**Test B** (`wtr_init_tags = 'zero'`), `twpice`: model fields unchanged; tracer convective
precipitation is now non-zero (bulk up to 1.9e-7 m s-1, mean 4.6e-9, against model `PRECC`
mean 9.5e-8 m s-1, which is mostly deep convection); `H2O_COL` precipitation ≤ bulk.

The bulk set is still far from the model water on `twpice` (`qv_H2O` up to 0.11, `ql_H2O` up to
0.17 kg kg-1): deep convection does not condense the tracer vapour yet and Thompson does not
convert the tracer cloud water to rain, so tracer water piles up. Because shallow-convective
rain is computed from the tracer's share of the updraft water, the too-moist bulk set can rain
more than the model at some times (bulk convective precipitation exceeds `PRECC` by up to 8e-8
m s-1). Both close with the deep convection and Thompson steps.

**Test A, tagging off:** `flux_chaz_2022081500` and `twpice`, `output.nc` byte-identical to the
baseline (`cmp`).

### Step 9, deep convection (✅ passed, 2026-11-04)

**Test A, tagging off:** `flux_chaz_2022081500` and `twpice`, `output.nc` byte-identical to the
baseline (`cmp`).

**Test B** (`wtr_init_tags = 'zero'`), `twpice`, compared with step 8:

| Check | Step 8 | Step 9 |
|---|---|---|
| Model fields vs baseline | none differ | none differ |
| max\|`qv_H2O` − `qv`\| after 1 h | 1.3e-2 | 3.5e-4 |
| max\|`qv_H2O` − `qv`\| over the run | 9.7e-2 | 4.5e-2 |
| Bulk convective precipitation, run mean (model `PRECC` 9.5e-8 m s-1) | 4.6e-9 | 7.1e-8 |
| `qi_H2O` | 0 | up to 4.3e-3 (detrained convective ice) |

The rest of the gap is Thompson: tracer cloud water is not yet converted to rain or evaporated
(`ql_H2O` up to 0.14 kg kg-1), so the bulk set is too moist and its convective precipitation
can exceed `PRECC` at some times (by up to 6.7e-8 m s-1). `flux_chaz_2022081500` (no convection)
is unchanged from step 7.

**Test C, test mode**, `twpice`: tag = bulk wherever bulk ≥ 0 (`ql` … `qg` 0.0, `qv` ≤ 8.5e-22,
rounding next to zero); convective precipitation tag vs bulk 0.0; `QFLX` tag vs bulk 0.0.

### Fix after step 9: helper use and grouping

Rule: every fractionating process is its own `wtr_transfer` call with an α hook; non-fractionating
moves are applied once, as a net change after the model steps.

| Scheme | Change |
|---|---|
| `satmedmfvdifq` | Dew/frost is now a `wtr_transfer` call with an α hook (was an inline ratio). The two negative-water borrowings (cloud water, rain) are moved in one block after both (was one block after each). |
| `samfshalcnv`, `samfdeepcnv` | The ice/liquid split of detrained cloud water is a ratio (was a `wtr_transfer` call with `wtr_proc_freeze`): it does not fractionate. |

Tests (✅ passed, 2026-11-05): tagging off, `flux_chaz_2022081500` and `twpice` byte-identical
to the baseline; test C on `twpice`: tag = bulk wherever bulk ≥ 0 (`qv` ≤ 8.5e-22, rounding next
to zero; other phases 0.0), convective precipitation and `QFLX` tag vs bulk 0.0. Bulk-vs-model
numbers equal to step 9 within rounding (e.g. bulk convective precipitation max 1.259e-6 against
1.263e-6 m s-1).

### Step 10, Thompson microphysics (✅ passed, 2026-11-05)

**Test B** (`wtr_init_tags = 'zero'`), `twpice`, 595 h: with all schemes so far, the bulk set now
follows the model water.

| Check | Result |
|---|---|
| Model fields vs baseline | none differ |
| max\|`qv_H2O` − `qv`\|, below 150 hPa | 1.2e-8 (once, hour 188, 283 hPa, `qv` 1.7e-4); before step 10: 4.5e-2 |
| max\|`qv_H2O` − `qv`\|, above 150 hPa | 9.6e-7 (model top, end of run): water photochemistry (`h2o_phys`), not yet applied to the tracers |
| max\|`ql_H2O` − `ql`\|, max\|`qi_H2O` − `qi`\| | 1.7e-10, 8.6e-10 (before: 1.4e-1, 4.3e-3) |
| Convective precipitation, bulk vs `PRECC` | identical (max difference 0.0) |
| Large-scale precipitation, bulk vs `PRECL` | max difference 1.7e-13 m s-1 (mean 2.060e-8 both) |

The small difference below 150 hPa comes from deep convection mixing down air from near 100 hPa,
where the photochemistry difference exists.

Development notes: a first version gave the tracers ×1e10 jumps where Thompson creates water
from almost nothing (fixed in `wtr_net`), and a slow drift from hour 22 that temporary
per-scheme checks traced to the SAMF transport (fixed by the ratio limiter, §6.1).

**Test C, test mode**, `twpice`: tag = bulk (`qv`, `qg` 0.0; `ql`, `qi`, `qr`, `qs` ≤ 1.7e-21, rounding
next to the clipped points where the bulk set is −1e-20 or so); convective and large-scale
precipitation and `QFLX`, tag vs bulk 0.0. (A first test C failed: in the process-rate stage the
model snapshot was overwritten inside the loop over sets, so only the first set was right; fixed.)

**Test A, tagging off:** `flux_chaz_2022081500` and `twpice`, `output.nc` byte-identical to the
baseline.

### Step 11, water photochemistry (✅ passed, 2026-11-05)

**Test B** (`wtr_init_tags = 'zero'`), `twpice`, 595 h, all schemes so far: the bulk set equals the
model water everywhere.

| Check | Result |
|---|---|
| Model fields vs baseline | none differ |
| max\|`qv_H2O` − `qv`\| | 1.9e-9 (float32 output rounding at `qv` ≈ 0.017); step 10: 9.6e-7 |
| max\|`ql_H2O` − `ql`\|, max\|`qi_H2O` − `qi`\| | 7.1e-12, 1.5e-11 |
| Convective precipitation, bulk vs `PRECC` | identical |
| Large-scale precipitation, bulk vs `PRECL` | max difference 1.4e-14 m s-1 |

Found on the way (temporary per-scheme checks, removed): the last differences came from a
deep-convection cloud top where the scheme's saturation value is negative and the model detrains
more ice than the parcel holds; `wtr_transfer` was capped at the source and gave the tracer less.
It is now uncapped (§6.1).

**Test C, test mode**, `twpice`: tag = bulk (`qv`, `qg` 0.0; `ql`, `qi`, `qr`, `qs` ≤ 3.4e-21, rounding next to
clipped points); convective and large-scale precipitation and `QFLX`, tag vs bulk 0.0.

**Test A, tagging off:** `flux_chaz_2022081500` and `twpice`, `output.nc` byte-identical to the
baseline.

### Fraction test (test D)

Test C (tag = bulk) only checks the ratio 1. Test D checks that every process keeps any tag
ratio: with `wtr_init_tags = 'fraction'`, `wtr_init_frac = f` and `wtr_tag_moisten = .true.`,
tags start at `f × bulk` and get `f ×` each source they get directly (forcing moistening, surface
evaporation in the PBL, photochemistry source). Nothing inside the schemes changes; the tag
must then stay at `f × bulk` everywhere, to rounding, for any `0 < f ≤ 1`.

| File | Change |
|---|---|
| `scm/src/GFS_typedefs.F90` / `.meta` | Field `wtr_tag_frac` (standard name `fraction_of_water_sources_given_to_water_tracer_tags`): `wtr_init_frac` in the fraction test, exactly 1 otherwise. |
| `scm/src/scm_water_tracers.F90` | Test-mode forcing moistening of tags × `wtr_tag_frac`. |
| `physics/PBL/SATMEDMF/satmedmfvdifq.F` / `.meta` | Upward surface evaporation of tags × `wtr_tag_frac`. |
| `physics/Interstitials/UFS_SCM_NEPTUNE/GFS_photochemistry.F90` / `.meta` | Test-mode photochemistry source of tags × `wtr_tag_frac`. |

Outside the fraction test the factor is exactly 1, so normal runs do not change.

Results, `twpice`, 595 h (2026-11-06):

| f | max\|tag − f·bulk\| / max bulk, all phases, precipitation, `QFLX` |
|---|---|
| 0.5 | 0 for `qv`, precipitation, `QFLX`; ≤ 1.3e-15 for the condensate |
| 0.3 | 1.5e-8 to 2.2e-8, the same for every field: float32 rounding of the output file |

The test B output with test-mode settings `'bulk'` was byte-identical before and after this
change (`wtr_tag_frac` = 1).

What this shows: every tracer operation used in this case scales with the tracer (a tag that is
a fixed fraction of the bulk set stays that fraction). What it does not show: in test D the ratio
is the same everywhere, so it does not test the mixing of air with different tag ratios, and the
convection ratio limiter never acts; differences below ~2e-8 relative are hidden by the float32
output; only the processes active in `twpice` were exercised. A tag water budget and runs of
other cases are still to do.

Fraction test on more cases (final build, f = 0.5, 2026-11-13): max |tag − 0.5 × bulk| relative to
max |bulk|, over all six phases and convective and large-scale precipitation (phases with no water,
max < 1e-12 kg/kg, skipped):

| Case | Length | max \|tag − 0.5·bulk\| (relative) |
|---|---|---|
| `twpice` | 594 h | 1.3e-15 |
| `arm_sgp_summer_1997_X` | 696 h | 5.4e-18 |
| `MOSAiC-AMPS` | 168 h | 1.2e-17 |
| `gabls3_noahmp` | 24 h | 0 |
| `flux_clar_2022081500` / `2023011500` / `2023031400` | 48 h each | 7e-20 / 8e-24 / 2e-19 |

The tag stays exactly half of the bulk set (to rounding) in every case, over ocean, land with
prescribed fluxes, Noah-MP land, and Arctic sea ice, including the cases that exercise the
created-water rule (SGP X). The bulk set equals the model water in all of them.

### Fix after step 11: water the model creates (✅ passed, 2026-11-12)

Found in the first tagging run over land, `arm_sgp_summer_1997_X` (29 days, prescribed surface
fluxes, suite `SCM_GFS_v17_p8_ugwpv1_ps`). The bulk set equalled the model water exactly for
174 h, then fell below it. Cause (temporary prints, removed): a deep-convection cloud top at
~100 hPa where the updraft parcel water is already < 0 (`qcko` = −9.8e-7) and the saturation
value is < 0 (`qrch` = −4.0e-6). The model still detrains cloud-top water
`qlko_ktcon = qcko − qrch` = 3.0e-6 as ice, i.e. it creates that water. `wtr_transfer` moved
nothing from a source that holds ≤ 0, so the bulk set got no ice; Thompson then sublimated the
model's ice into vapour the bulk set never had.

Rule: water the model takes beyond what a store holds (all of it if the store holds ≤ 0), or
creates by a floor, has no ratio to follow and gets the column vapour ratio of the set (levels
with vapour > 0): 1 for a bulk set, the column tag fraction for a tag.

A first version gave the column ratio only to water taken from a store holding ≤ 0. SGP X then
stayed exact to hour 218 but failed at hour 219, and once the rule was widened to every overdraw,
`twpice` failed too. Cause: the column ratio summed over all levels, but the convection schemes
fill their tracer copy `ctr` only up to `kmax` (shallow convection: only in convective columns);
above it the values are undefined. The column ratio now uses levels `1:kmax` only.

| File | Change |
|---|---|
| `water_tracers_utils.F90` | `wtr_transfer`: new optional `rdef`. With it, where the model takes more than the source holds (`dq > max(src_q, 0)`), the source tracer gives all it holds and the part beyond is created water at the ratio `rdef`; without it, unchanged (the whole `dq` at the source ratio, not capped). New `wtr_col_ratio(q, t, rdef)`: tracer/model ratio over the levels with model water > 0, `rdef` if there is none |
| `samfdeepcnv.f` / `.meta`, `samfshalcnv.f` / `.meta` | New argument `wtr_kind`, `water_tracers_config.F90` dependency. Column ratio `wrc` of each set (default 1 for a bulk set, 0 for a tag), given as `rdef` to the updraft condensation and cloud-top transfers. The interface fallback where the model vapour is ≤ 0 is now `ctro = ctr + (qo − q1) × wrc` (was the whole increment at ratio 1: right for the bulk set, but a tag got the created water as if all of it were tagged) |
| `module_mp_thompson.F90` | The ratio for created water (`wrv`) uses `wtr_col_ratio`, i.e. only levels with vapour > 0 (was the sum over all levels). Default when no level has vapour: 1 for every set, as before (cannot happen in a column with vapour near the surface) |

Results with tagging on (`'zero'` tags, 2026-11-12), max |bulk − model| over the run:

| Case | `qv` | `ql` | `qi` | convective / large-scale precipitation |
|---|---|---|---|---|
| `arm_sgp_summer_1997_X` (land, 29 days) | 1.9e-9 | 5e-20 | 7e-12 | 0 / 1.8e-14 |
| `twpice` (ocean, 24.75 days) | 1.9e-9 | 7e-12 | 1.5e-11 | 1.8e-15 / 1.4e-14 |

`qv` differences are float32 output rounding. Before the fix, SGP X reached 4.4e-4 in `qv` after
hour 175. `twpice` tag results are unchanged by the fix (precipitation recycling ratio 0.257,
mean tag fraction of the column vapour 0.354); 0 ≤ tag ≤ bulk in both cases. Test A (tagging off, final build): `flux_chaz_2022081500` and `twpice` byte-identical to the baseline.

More cases with tagging on (final build, `'zero'` tags, 2026-11-12); bulk set = model water in all
of them (max |bulk − model|, qv / ql / qi; precipitation exact or ≤ 1e-13; 0 ≤ tag ≤ bulk):

| Case | What it adds | qv / ql / qi |
|---|---|---|
| `MOSAiC-AMPS` (168 h) | Arctic: snow, ice, graupel, sea ice | 0 / 3e-20 / 2e-28 |
| `gabls3_noahmp` (24 h) | Noah-MP land surface | 0 / 3e-21 / 0 |
| `flux_clar_2022081500` (48 h) | NYS Mesonet Claryville, August (ufscasegen) | 0 / 1e-20 / 2e-22 |
| `flux_clar_2023011500` (48 h) | Claryville, January | 0 / 3e-20 / 2e-25 |
| `flux_clar_2023031400` (48 h) | Claryville, March | 0 / 2e-20 / 3e-21 |

The Claryville cases (input copied from the ufscasegen output used before, not in git) have
strong horizontal moisture advection in January and March (column total up to +219 mm/day with
5–10 mm of column vapour): the model's column vapour rises to ~75 mm in both, so these two runs
test the tracer code but not realistic winter weather. August is the case without clear forcing
issues (column vapour 20–43 mm).

### Isotopes, step 1: isotope sets with α = 1 (✅ passed, 2026-11-16)

With `wtr_species = 'H2O', 'HDO', 'H218O'` and one tag there are 6 sets (36 tracers): `H2O`, `H2O_COL`,
`HDO`, `HDO_COL`, `H218O`, `H218O_COL`. With α = 1 and all sources at δ = 0, every isotope set must
be bit-identical to the H2O set with the same tag, in all 6 phases, precipitation and `QFLX`
(δ = 0 ‰ everywhere), and adding the isotope sets must not change any other field.

| Test | Run | Pass if |
|---|---|---|
| A | tagging off | `output.nc` byte-identical to the baseline (the change only acts with tagging on) |
| E | `arm_sgp_summer_1997_A`, `--n_itt_out 1`, `'zero'` tags, 3 species | `notes/check_iso.py <new> <H2O-only run>`: every isotope set = its H2O set (max diff 0), and all fields of the H2O-only run (model and H2O sets) identical |

Reference for test E: the same case run with `wtr_species = 'H2O'` (saved before the rebuild).
The column budget (`notes/budget_tags.py`) of that run closes to 0.35 mm for the bulk set and
0.05 mm for the tag over 96 h, with output every step.

Result of test E (`arm_sgp_summer_1997_A`, 96 h, output every 600 s, 6 sets):

| Set | vs | max\|diff\|, 6 phases + precipitation + `QFLX` | δ(qv) |
|---|---|---|---|
| `HDO` | `H2O` | 0 | 0 ‰ |
| `HDO_COL` | `H2O_COL` | 0 | 0 ‰ |
| `H218O` | `H2O` | 0 | 0 ‰ |
| `H218O_COL` | `H2O_COL` | 0 | 0 ‰ |

All 165 fields of the H2O-only run (model fields and H2O sets) are bit-identical in the run with
isotopes. Test A not repeated: the change acts only with tagging on.

### Isotopes, step 2a: equilibrium fractionation (✅ passed, 2026-11-17)

Every phase change already calls `wtr_alpha`; step 2a gives it values for the isotopes. H2O
(bulk and tags) is unchanged by construction: `wtr_alpha` is exactly 1 for H2O and every new
branch is taken only for isotope sets.

| File | Change |
|---|---|
| `physics/tools/water_isotopes.F90` | **New.** Fractionation factors and isotope helpers ported from iCESM1.2 (`water_isotopes.F90`, `water_types.F90`, CAM `water_tracers.F90`); isotopes carried as R/R_VSMOW (`Rstd` = 1). Step 2a uses only `wiso_alpl`, `wiso_alpi`. |
| `physics/tools/water_tracers_utils.F90` | `wtr_alpha`: vapour → liquid α_l(T) (Horita & Wesolowski 1994); vapour → ice α_i(T) (Merlivat & Nief 1967 for HDO, Majoube 1971b for H218O); liquid → vapour 1/α_l; ice → vapour 1 (layer-by-layer sublimation, as iCESM); freezing, melting, surface, sea ice 1; exactly 1 for H2O. `wtr_transfer` with α ≠ 1: the water moved is in equilibrium with the water left in the source (`dtrc = trc·α f / (1 + (α−1) f)`, f = dq/src_q), equal to α·f·trc for small f and never more than the source holds; where the model takes all of a store or more (f ≥ 1, overdraw with `rdef`) the tracer follows at the source ratio without α. With α = 1 the arithmetic is the same as before (bit-identical). Uses `water_isotopes`. |
| `physics/PBL/SATMEDMF/satmedmfvdifq.F` | Dew/frost: isotope bulk sets now lose vapour at their own ratio with α (like tags); only the H2O bulk set takes `evap` directly. Upward evaporation enters isotope sets at δ = 0 until the surface step. |
| `scm/src/scm_water_tracers.F90` | Forcing: isotope bulk sets get moistening `+dqv` (advected vapour at δ = 0 for now) and lose vapour at their own ratio when drying; isotope bulk sets take the part beyond what a level holds at the column ratio (`rdef = wtr_col_ratio`, fix of 2026-11-23 below). H2O bulk set unchanged. |
| `.meta` of `satmedmfvdifq`, `samfshalcnv`, `samfdeepcnv`, `mp_thompson`, `GFS_photochemistry`, `GFS_typedefs` | `water_isotopes.F90` added to `dependencies` (re-run cmake). |

**Convective transport of isotope vapour (fix, 2026-11-17).** The first 2a runs showed isotope
noise wherever deep convection acts (`twpice` from hour 22, SGP A): vapour δ alternating level by
level, independently in HDO and H218O, so vapour d-excess of +100 to +450 ‰ (equilibrium only: ~0)
and a few impossible values (δ¹⁸O −630 ‰). Cause: SAMF moves the environment (subsidence/uplift,
TVD flux limiter) in one explicit step of up to 3–5 layers; the TVD scheme is monotone only below
one layer per step. The model vapour is kept in check by saturation (it is itself rough at those
hours, 2–3 % level to level); a ratio has nothing to restore it. The ratio limiter only caps this
noise; widening it for isotopes (tried, removed) cannot remove it. Fix: for isotope sets the
convective transport is redone sub-stepped (`wtr_cnv_substep`, first-order upwind, at most one
layer per sub-step, the scheme's own source terms and mass fluxes) for the isotope and for the model
vapour; their quotient is the new isotope ratio, applied to the model's transported vapour, plus
the isotope of the rain evaporated below cloud. So the isotope amount follows the model vapour and
its composition is smooth. Toy column, 200 steps at Courant 4: the scheme's single explicit step
flips sign at 27 of 27 levels and diverges; sub-stepped: smooth, monotone δ (−114 to −207 ‰). H2O
sets: unchanged (limiter as before).

| File | Change |
|---|---|
| `physics/tools/water_tracers_utils.F90` | New `wtr_cnv_substep`: sub-stepped upwind convective transport of one vapour field in a column, with the scheme's source tendencies, net cloud mass flux and kb/jmin corrections. |
| `physics/CONV/SAMF/samfdeepcnv.f`, `samfshalcnv.f` | Keep the source tendencies before the environment term (`wsq` model vapour, `wse` each set) and the rain evaporated below cloud (`wqev`, `wiev`). At the end, H2O sets first (ratio limiter, unchanged), then isotope sets (deep: where it rains): new isotope vapour = (twin's new vapour − its evaporated rain) × (sub-stepped isotope / sub-stepped twin) + the isotope's evaporated rain. The twin is the model vapour for an isotope bulk set and the matching H2O tag for an isotope tag set (2026-11-20; before, isotope tags also used the model vapour, so their δ against the H2O tag mixed two different transports: tagged δ alternating level by level, δD and δ¹⁸O off by the same amount, e.g. −685 … +129 ‰ on `flux_clar_2022081500`). After that, each isotope tag's ratio to its H2O tag is kept within the range it had in the column (levels 1..ktcon) before the scheme: one `wtr_ratio_limit` call per isotope tag, deep and shallow (2026-11-20, see the cloud-top fix below). |
| `physics/tools/water_tracers_config.F90` | New `wtr_h2o_twin(m, set_species, set_kind)`: the H2O set matching set m (same kind; for a tag, the same tag). |

Results (2026-11-17; `arm_sgp_summer_1997_A` 96 h with output every step, `twpice` 594 h hourly;
3 species, `'zero'` tags; spin-up 24 h left out of means; plots by `notes/plot_isotopes.py`):

| Check | `twpice` | SGP A |
|---|---|---|
| H2O sets and model fields vs H2O-only run | — | 165 of 165 fields bit-identical |
| Isotope values finite, 0 ≤ isotope tag ≤ isotope bulk | yes | yes |
| Vapour d-excess, median (1–99 %), below 150 hPa | −2.6 ‰ (−14 … +28) | −0.5 ‰ (−26 … +54) |
| Vapour δD–δ¹⁸O slope (equilibrium theory ~8) | 7.1 | 7.4 |
| Mean vapour δD at 500 hPa: model / Rayleigh | −91 / −157 ‰ | −42 / −178 ‰ |
| Cloud liquid enrichment over vapour / equilibrium (median) | 1.19 | 1.42 |
| Cloud ice enrichment over vapour / equilibrium (median) | 0.84 | 0.62 |
| Amount effect, corr(precip rate, precip δ) | −0.62 | −0.60 |
| Column budget, max \|R\| H2O / HDO / H218O | (hourly output) | 0.35 / 0.40 / 0.36 mm |

Further tests (2026-11-20, hourly output): `MOSAiC-AMPS` and `flux_clar_2022081500`: vapour d-excess
median −1.4 / −1.1 ‰, δD–δ¹⁸O slope 8.7 / 7.8, cloud ice enrichment 1.02 / 0.94 of equilibrium, cloud
liquid 1.69 / 1.06 (MOSAiC: mixed-phase cloud, liquid partly evaporating while ice grows; to look
at), H2O bulk = model water (round-off ≤ 1e-20 kg/kg in ql, qi). They showed the isotope-tag
inconsistency fixed above (twin = matching H2O tag). Rerun with the fix (2026-11-20): SGP A still
165 of 165 fields bit-identical; tagged vapour δ¹⁸O on `flux_clar_2022081500` −74 … 0 ‰ (was −323 …
+786), smooth in height (hour 18: −0.3 … −3.6 ‰, was alternating +21/−7/+22), tagged d-excess median
−3.3 ‰; isotope tag budgets now close like the H2O tag (SGP A max |R| 0.047–0.050 mm, was ~0.2).

**Isotope tags at the deep-convection cloud top (fix, 2026-11-20).** With the twin fix, SGP X
(`arm_sgp_summer_1997_X`, 29 days) still had a few impossible tagged values (tagged vapour δ¹⁸O down
to −843 ‰, some 0 or negative isotope tags). A temporary debug run (removed) found all of them in deep
convection, in raining columns, at cloud top or up to 3 levels below it (57–107 hPa); shallow
convection printed nothing. There the vapour is tiny compared with what the scheme adds or removes
at cloud top, so the sub-stepped H2O tag and isotope tag the ratio is taken from end up near zero or
negative, and their quotient is 0 or negative. Fix: after the twin calculation, the isotope tag / H2O
tag ratio is kept within its pre-scheme column range by `wtr_ratio_limit` (one call per isotope tag,
`samfdeepcnv.f` and `samfshalcnv.f`). Only isotope-tag sets pass through it, so H2O sets, the model
and isotope bulk sets cannot change. Checks (2026-11-20, hourly output):

| Check | SGP X (29 d) | `twpice` (25 d) |
|---|---|---|
| H2O sets and model fields | 165 of 165 identical to the H2O-only run (`saved_tag_zero_20261112`) | compared with the 2026-11-17 run: 191 fields identical (incl. isotope bulk sets), only the 18 isotope-tag fields differ |
| Tagged vapour δ¹⁸O (tag > 5 % of the vapour) | −133 … 0 ‰ (was down to −843; bulk −132 … +73) | −179 … 0 ‰ (bulk −188 … 0) |
| Largest hour-to-hour change of the tag ¹⁸O ratio above 200 hPa | 0.12 (bulk 0.10; before: 0.5–0.8 collapses) | 0.02 (bulk 0.06) |
| Level-to-level zigzag of tagged δ¹⁸O (share of levels) | 0.06 (bulk 0.07) | 0.07 (was 0.36 before the twin fix; bulk 0.13) |

What is left above 200 hPa (60 points on SGP X, 134 on `twpice`): isotope tags more than 100 ‰
lighter than the isotope bulk set, changing slowly and inside the bulk range. That is physics, not
a bug: the tag is surface water lifted and distilled by deep convection, while the bulk set also
holds initial and advected water at δ = 0.

Equilibrium checks on SGP X (`arm_sgp_summer_1997_X`, 2026-11-20, spin-up 24 h left out): vapour
δD–δ¹⁸O slope 7.5, intercept −6.3 ‰; cloud ice enrichment 0.63 of equilibrium (convective ice made
with the liquid α, step 2b), cloud liquid 1.13; amount effect −0.57 (HDO) / −0.61 (H218O); column
budget max |R| H2O / HDO / H218O 18.3 / 19.5 / 18.4 mm (hourly output, 29 days: sampling error).

**Isotope bulk sets in a drying or dried-out column (fix, 2026-11-23).** The created-water rule
of the fix after step 11 (water the model takes beyond what a store holds, or creates by a floor,
gets the set's column ratio) was not applied on the paths step 2a gave the isotope bulk sets, and
the column ratio itself is meaningless in a column dried to floor values. Isotope bulk sets are
the only non-H2O sets nothing bounds: the H2O bulk set takes the model's own increments, and every
tag is clipped by the host to 0 ≤ tag ≤ bulk. Three failures, all in isotope bulk sets only (H2O
bulk = model water throughout):

| Case | What happened | Cause |
|---|---|---|
| `flux_chaz_2022081500`, hour 5 (no cloud, no rain) | isotope vapour −2e8 kg/kg at 271 hPa, rest of the column set to 0 | Forcing dries the model vapour below 0; the PBL negative-moisture fixer resets each set on its own, so the isotope ends up at a different tiny value than the model (4e-22). Next drying step: `wtr_host_forcing` removed `dq × isotope/qv_old` with qv_old ~ 1e-22. The PBL fixer then found more negative than positive isotope water in the column and zeroed the positive levels. |
| `flux_chaz_2022081500`, hour 45 | ratio ×1e7 per hour | Column below 600 hPa dried out (see step 7a). Each step the forcing takes ~1e-4 from levels holding 1e-7 and Thompson resets the negative vapour to 1e-7. The tracer increment `+ (1e-7 − qv_neg) × ratio` is exact only if the set holds `qv_neg × ratio`; for an isotope set it does not (PBL fixer), so a remainder ~1e-4 stayed on a 1e-7 level and fed the next column ratio. |
| `flux_onta_2023031400` (Ontario), hour 19–21; `flux_wars_2023031400` (Warsaw) | column ratio 1e8, then −1e13; Ontario: model crash after hour 21 (overflow) | Column below ~700 hPa at Thompson's floors (`max(1e-10, …)` in `module_mp_thompson.F90`, 1e-7 reset). The column ratio summed over levels with q > 0, i.e. mostly those floor levels, and divided by almost nothing. |

Rule (isotope bulk sets only): water the model takes beyond what a level holds, or creates or
drops at a floor, follows the set's column ratio taken over levels with real water
(q > `wtr_qmin_ratio` = 1e-7 kg/kg; 1 if there is none), and at Thompson's negative-vapour reset
the set is reset with the model (set to `qv_new × ratio`, its negative vapour dropped with the
model's). H2O sets and all tags (H2O and isotope) keep the rule of the fix after step 11 unchanged,
so every isotope tag stays on the path of its H2O twin tag.

| File | Change |
|---|---|
| `physics/tools/water_tracers_utils.F90` | `wtr_col_ratio(q, t, rdef, qmin)`: new optional `qmin` (levels with q > qmin; default 0, as before). New parameter `wtr_qmin_ratio` = 1e-7. |
| `scm/src/scm_water_tracers.F90` | `wtr_host_forcing`, drying: isotope bulk sets pass `rdef = wtr_col_ratio(…, 1, wtr_qmin_ratio)` (model vapour before the forcing) to `wtr_transfer`. Other sets unchanged. |
| `physics/MP/Thompson/module_mp_thompson.F90`, `mp_thompson.F90` / `.meta` | New argument `wtr_kind` (standard name `kind_of_water_tracer_sets`), `water_tracers_config.F90` dependency. Negative-`qv` reset: isotope bulk sets set to `qv_new × wtr_col_ratio(…, 1, wtr_qmin_ratio)`; other sets: the increment as before. (The created-water ratio `wrv` inside the column routine is unchanged.) |
| `physics/CONV/SAMF/samfdeepcnv.f`, `samfshalcnv.f` | Column ratio `wrc`: `qmin = wtr_qmin_ratio` for isotope bulk sets, 0 (as before) for the others. |

How this was reached (2026-11-23; the first versions were patched case by case and are
superseded): (1) the forcing `rdef` alone fixed hour 5; (2) a Thompson reset that set every isotope
set fixed hour 45 on Chazy; (3) `qmin` for every isotope set fixed Ontario. Versions (2) and (3)
also acted on isotope tags, which broke the twin rule: in a fully dry column the isotope tag got the
bulk default ratio 1 and held the whole 1e-7 level while its H2O twin held 10–40 % of it (tagged
δ up to +7970 ‰ at ~100 points on Ontario, 40 on Warsaw, at 1e-7 levels only). The final version
restricts both to isotope bulk sets, as above.

Results with the superseded versions (hourly output): Chazy August stable for 48 h, isotope values
finite, vapour δD–δ¹⁸O slope 8.9 (no cloud or rain in this case, so it tests the dry-column handling,
not fractionation); Ontario and Warsaw run 48 h, isotope bulk sets finite and their column water
equal to H2O's (no precipitation leaves, the forcing empties the column at the column ratio),
isotope bulk budget max |R| 4.3 / 3.0 mm against 14.7 / 26 mm for H2O (the model's own floors create
and drop water); `flux_stat_2023031400` (Staten Island, stays moist, cloud and 27 mm of rain):
vapour δD–δ¹⁸O slope 7.99, d-excess −2.5 ‰, cloud ice 0.93 of equilibrium, precipitation δD +29 ‰
over vapour −37 ‰, amount effect −0.76, column δD down to −123 ‰ as rain removes heavy water,
isotope budgets close like H2O (2.1–2.4 mm). `notes/budget_tags.py`: isotope bulk forcing now uses
the column ratio over q > 1e-7 where q ≤ 1e-7, as the host.

Tests with the final version (2026-11-23):

| Test | Run | Result |
|---|---|---|
| E | `arm_sgp_summer_1997_A`, `--n_itt_out 1` | ✅ 0 of 165 reference fields differ (H2O sets and model unchanged); isotope values finite, 0 ≤ isotope tag ≤ isotope bulk |
| dry column | `flux_onta_2023031400` (48 h) | ✅ runs to the end; isotope bulk finite; tagged δ bounded: 0 points with isotope tag > 2 × its H2O tag (was ~100); isotope tag budgets now close like the H2O tag (max \|R\| 12.6 mm both isotopes vs 13.3 mm H2O tag; was 22.9) |
| dry column | `flux_chaz_2022081500` (48 h) | ✅ runs to the end; isotope bulk = H2O bulk where there is water (δ = 0, no cloud or rain); 1 point (hour 35, 695 hPa, tag 5 % of the vapour) with isotope tag 3 × its H2O tag: tags are not touched by this fix; open |
| moist | `flux_stat_2023031400` (48 h) | ✅ unchanged: slope 7.99, cloud ice 0.93 of equilibrium, amount effect −0.76, column δD −41 → −123 → −42 ‰ |

Column budgets (hourly output, so with sampling error in dried columns), max |R| H2O / HDO / H218O:
Ontario 14.7 / 4.3 / 4.3 mm, Chazy 0.57 / 3.3 / 3.3 mm, Staten Island 2.1 / 2.4 / 2.1 mm.

**More NYS Mesonet cases, 2023-03-14 (2026-11-24).** Same build as the tests above, 48 h, hourly
output, 3 species, `'zero'` tags. Checks: `notes/check_all.py` (H2O bulk vs model),
`notes/check_iso.py --alpha`, `notes/plot_isotopes.py` (24 h spin-up left out).

| Case | H2O bulk vs model (max \|diff\| qv / ql / qi) | Isotopes |
|---|---|---|
| `flux_redf_2023031400` (Redfield) | ✅ 0 / 7e-21 / 8e-22; precipitation ≤ 5e-12 | ✅ finite, 0 ≤ tag ≤ bulk; slope 7.99, intercept −1.9 ‰; cloud ice 0.83 of equilibrium; amount effect −0.91; budgets max \|R\| 1.43 / 1.41 / 1.43 mm |
| `flux_sout_2023031400` (Southold) | ✅ 0 / 1e-19 / 8e-22; precipitation ≤ 2e-12 | ✅ finite, 0 ≤ tag ≤ bulk; slope 8.18, intercept −0.7 ‰; cloud ice 0.86; amount effect −0.63; budgets 2.6 / 2.8 / 2.6 mm |
| `flux_voor_2023031400` (Voorheesville) | ✅ 6e-17 / 3e-21 / 8e-22; precipitation ≤ 3e-12 | ✅ finite, 0 ≤ tag ≤ bulk; slope 8.23, intercept 0.0 ‰; cloud ice 0.77. The forcing dries the whole column from hour 39 (122–127 of 127 levels at ≤ 1e-7): isotope ratios on those floor levels mean nothing (up to 4.6e3 × H2O), and the hourly isotope budget is not usable (HDO R 1177 mm vs H2O 15 mm, although dW of HDO = dW of H2O) |
| `flux_burt_2023031400` (Burt) | ❌ before the fixes (✅ after the fix of 2026-11-25, below): from hour 33 (1544 points): qv up to 1.3e-5 (735 hPa, hour 48: 4.41e-4 vs 4.55e-4); bulk cloud liquid up to 8.6e-6 where the model has none (1006 hPa, hour 47) | follow the H2O error: all 209 cloud-liquid points with δD < −500 ‰ are where the model has no cloud liquid; slope 4.88 |
| `flux_fred_2023031400` (Fredonia) | ❌ before the fixes (✅ after the fixes of 2026-11-24/25, below): from hour 17 (693 hPa: bulk 1.1e-5 vs model 2.0e-5); from hour 37 `qv_H2O` grows ×1e7 per hour at 900–910 hPa, on levels at Thompson's 1e-7 reset; the run stops at hour 40 writing the output (`NetCDF: Numeric conversion not representable qv_H2O`) | — |

**H2O bulk set at near-empty levels in convection (fix, 2026-11-24).** Found with temporary
per-scheme checks on `flux_fred_2023031400` (removed). The PBL negative-vapour fixer is not the
cause: the model and the H2O bulk set get the same fixer factor and the PBL output is equal to
1e-18. The first difference that stays comes from deep convection at step 95 (hour 15.8):

| | Value |
|---|---|
| k34 before deep convection | model vapour 3.4e-21, H2O bulk 0 (rounding left by the PBL fixer) |
| interface value `ctro = qo × ctr/q1` (`samfdeepcnv.f`) | bulk 0, model `qo` 3.8e-5 |
| `wtr_ratio_limit` range of the bulk set | 0 (from k34) to 1, instead of 1 to 1: the limiter keeps the error and changes the column sum |

At a near-empty level the tracer/model ratio is rounding, not a composition; the interface value
and the limiter multiply it by real water. Cold, drying columns (Fredonia, Burt) make such levels;
the other cases did not. Once the bulk set differs, Thompson's 1e-7 reset on the dried levels near
900 hPa makes it grow ×1e7 per hour (Fredonia crash at hour 40).

Rule: a level with model vapour ≤ `wtr_qmin_ratio` (1e-7) gives no ratio. Tracer code only; the
model is unchanged.

| File | Change |
|---|---|
| `physics/CONV/SAMF/samfdeepcnv.f`, `samfshalcnv.f` | Interface values: the ratio `ctr/q1` only where `q1 > wtr_qmin_ratio`; elsewhere the existing fallback `ctr + (qo − q1) × wrc` (exactly `qo` for a bulk set). The `wtr_ratio_limit` call for H2O sets passes `qmin = wtr_qmin_ratio` (isotope-tag calls unchanged) |
| `physics/tools/water_tracers_utils.F90` | `wtr_ratio_limit`: new optional `qmin`, the range is taken from levels with model water > `qmin` (default 0, as before) |

Results (2026-11-24, hourly output except SGP A):

| Test | Before the fix | With the fix |
|---|---|---|
| `flux_fred_2023031400` | bulk ≠ model from hour 16; crash at hour 40 | ✅ runs 48 h; bulk = model exactly to hour 30. ❌ From hour 31 small differences remain (qv 2.2e-8 at 988 hPa, relative 3e-5; bulk cloud liquid up to 6e-8 where the model has none, 788 hPa, 238 K): open |
| `flux_burt_2023031400` | bulk ≠ model from hour 33 | ❌ unchanged (same numbers): a different cause, open |
| E, `arm_sgp_summer_1997_A`, `--n_itt_out 1` | — | Model fields identical to the reference. The H2O sets change at rounding level only (`qv_H2O` 1.9e-9 at qv 0.023; tag 1.1e-8), so the bit-identical check of test E no longer applies; bulk vs model is as good as in the reference (qv 1.9e-9 vs 2.8e-9, convective precipitation 0 vs 1e-13, the same 8 rounding points from hour 47) |

**PBL negative-vapour fix and cloud-water borrowing (fix, 2026-11-25).** In both remaining cases
the H2O bulk set gets cloud liquid where the model has none. Found with temporary checks of all
six phases before and after each scheme (removed): at the first bad step (Burt step 74, hour 12.3;
Fredonia step 183, hour 30.5) everything entering the PBL scheme and the solver result are exact;
the difference appears in `satmedmfvdifq` after the solver (Burt: bulk vapour −1.2e-10, cloud
liquid +1.6e-10 in the column; Fredonia −1.7e-7 / +1.2e-7). Cause, the known limit of step 7b
(§8): the model fixes its negative vapour (column borrowing) before it borrows vapour for
negative cloud water and rain; the tracer vapour gets that fix only later, in the tracer loop.
The tracer move in between, `wtr_transfer(wqv, tracer vapour, wdql, …)`, takes the ratio tracer
vapour (not yet fixed) / model vapour (fixed). Where the fix changed the level, that ratio is not
1 for the bulk set, so it moves more vapour into cloud liquid than the model. This needs negative
model vapour in the column (the fix is active) and negative cloud water at the same step: cold,
drying columns.

Rule: before the borrowing moves, every set's vapour gets the model's fix as its factor per level
(fixed / solver vapour, between 0 and 1: a loss at the set's own ratio, no fractionation). The
bulk set is then exactly at the model's stage, and the tracers' own fix after the borrowing finds
nothing left to do where the model's fix left no negative vapour. Tracer code only; the model is
unchanged.

| File | Change |
|---|---|
| `physics/PBL/SATMEDMF/satmedmfvdifq.F` | New local `wqs`: model vapour after the solver. In the tracer block before the borrowing moves, each set's vapour × `wqv/wqs` at every level (`wqv` = model vapour after its fix) |

Results (2026-11-25, both fixes, hourly output, 48 h):

| Case | max \|bulk − model\| qv / ql / qi | Bad points | Isotopes (`notes/check_iso.py --alpha`) |
|---|---|---|---|
| `flux_burt_2023031400` | ✅ 0 / 3e-20 / 4e-22 (was 1.3e-5 / 8.6e-6 / 1.2e-6) | 0 (was 1544) | ✅ finite, 0 ≤ tag ≤ bulk; cloud liquid δD +105 … +415 ‰ (was down to −1000 ‰ where the bulk set had liquid the model had not) |
| `flux_fred_2023031400` | ✅ 2e-21 / 7e-21 / 8e-22 (was 2.2e-8 / 6.4e-8 / 1.1e-9; before the fix of 2026-11-24 a crash at hour 40) | 0 (was 1334) | ✅ finite, 0 ≤ tag ≤ bulk |

Precipitation, bulk vs model: ≤ 2e-14 m s-1.

More cases with both fixes (2026-11-25, 3 species, `'zero'` tags; `notes/check_all.py`,
`notes/check_iso.py --alpha`):

| Case | What it adds | max \|bulk − model\| qv / ql / qi | Bad points | Isotopes |
|---|---|---|---|---|
| `twpice` (594 h) | tropical ocean, deep convection | 9e-10 / 2e-17 / 7e-12 | 0 | ✅ |
| `arm_sgp_summer_1997_X` (696 h) | land, prescribed fluxes, water created in convection | 2e-9 / 1e-19 / 7e-12 | 0 | ✅ |
| `MOSAiC-AMPS` (168 h) | Arctic, ice and snow, sea ice | 0 / 3e-20 / 2e-28 | 0 | ✅ |
| `flux_onta_2023031400` (48 h) | dried-out March column | 4e-22 / 1e-19 / 2e-24 | 0 | ✅ |
| `flux_chaz_2022081500` (48 h) | dry August column, no cloud | 3e-21 / 0 / 0 | 0 | ✅ (δ = 0: no phase change) |
| E: `arm_sgp_summer_1997_A` (96 h, output every step) | | 1.2e-10 / 1e-19 / 7e-21 | 0 (8 rounding points before) | ✅ |

`qv` differences of 1e-9 are float32 output rounding. Precipitation bulk vs model ≤ 1e-13 m s-1,
0 ≤ tag ≤ bulk in all, isotope values finite. Test E against the H2O-only reference: model fields
identical; the H2O bulk set changes at rounding level (`qv_H2O` 2.8e-9 at qv 0.023) and now
follows the model more closely; the tag changes by up to 4.9e-8 (`qv_H2O_COL`, max 9.4e-3):
tags now get the model's negative-vapour fix before the borrowing, too. Test A
(`flux_chaz_2022081500`, tagging off, final build): `output.nc` byte-identical to the baseline
(`cmp`).

Before the transport fix the same runs had vapour d-excess of +100 to +450 ‰ in convection and
δ¹⁸O down to −630 ‰. Vapour lies between no depletion and Rayleigh (mixing, re-evaporation);
cloud liquid is more enriched than equilibrium with the local vapour (formed lower, from heavier
vapour, and carried up), cloud ice less (convective ice still made with the liquid α, step 2b).
Isotope tags close their budget like the H2O tag (0.05 mm) since the twin fix of 2026-11-20.

Sources still at δ = 0 in 2a: initial values, surface evaporation, forcing moistening,
photochemistry. So absolute δ values are not yet realistic (too heavy near the surface); 2a
tests the fractionation itself.

Tests (`arm_sgp_summer_1997_A`, `--n_itt_out 1`, 3 species, `'zero'` tags):

| Check | Tool | Pass if |
|---|---|---|
| H2O sets and model unchanged | `notes/check_iso.py <new> scm/run/output_sgpA_h2o_only_ref.nc --alpha` | 0 of 165 reference fields differ; isotope values finite; 0 ≤ isotope tag ≤ isotope bulk |
| Isotope budget | `notes/budget_tags.py <new>` | R of HDO and H218O as small as that of H2O (0.35 mm) |
| Physics vs theory | `notes/plot_isotopes.py <new>` | fresh cloud condensate on the equilibrium line ε = 1000(α(T) − 1); vapour depleted with height, between no depletion and Rayleigh; rain enriched over vapour; vapour d-excess near 0 (no kinetic effects yet) |

### Update to NCAR `main` (2026-11-30)

Both repositories were merged with NCAR `main`: SCM 20 commits (RAS removed, `GFS_typedefs` renames,
GitHub templates), Physics 2 commits (ufs/dev PR384, PR387/395: SAMF precision kind `conv_wp` in the
new `mo_conv_kind.F90`, RAS and `cu_ntiedtke_post` removed, interstitial changes). Git merged all
files except `samfdeepcnv.f/.meta` and `samfshalcnv.f/.meta` (13 conflicts, all where tracer lines
sit next to model lines NCAR rewrote): resolved by taking NCAR's model lines and keeping every
tracer line in the same place (tracer block before the rain reset, and between `ten_t` and
`ten_q`/`dqtr` at the end). Both files then differ from NCAR `main` by exactly the tracer additions
they had before (+302/−1 deep, +243/−1 shallow: the tracer arguments before `errmsg, errflg`).
Needs cmake (new file, `.meta` changes).

| Test | Result |
|---|---|
| Tagging off, `flux_chaz_2022081500` and `twpice` | ✅ `output.nc` byte-identical to the v8.0.0 baseline: the update does not change this suite's answers |
| Tagging off vs on, same cases | ✅ all model fields identical (143 / 137 fields) |
| SGP A model fields, before vs after the update | ✅ 137 of 137 identical |
| Tagging on: `flux_chaz_2022081500`, `twpice`, `flux_burt_2023031400`, `flux_fred_2023031400`, `arm_sgp_summer_1997_A` (output every step) | ✅ H2O bulk = model (0 bad points), isotopes pass; same numbers as before the update |

### Step 12, Noah-MP land (2026-12-04; built and tested)

Goal: the tracers follow the water through the Noah-MP stores, so the land gives each set its
own surface flux: isotopes with their own surface values; isotope tags take the land flux of
their bulk set (in 3D: regional isotope tags). Noah-MP is not changed:
tracer blocks in the driver `noahmpdrv` and one new helper module.

**Stores** (mm, as Noah-MP's own water balance check `errwat`): 1 canopy (liquid + ice), 2 snow
pack (all layers, or the bulk snow), 3..`km`+2 soil layers (total water), `km`+3 aquifer `wa`.
Kept per point and set in `Sfcprop%wtr_lnd`.

**One step** (`wtr_lnd_step`, once per land point and set, after Noah-MP):

| Move | Rule | α |
|---|---|---|
| Precipitation in (`prcp` of Noah-MP: last step's convective + microphysics precipitation) | at the ratio of the last step's tracer precipitation (`wtr_prcp_prv`, saved by the host) | 1 |
| Between stores (throughfall, drip, melt, infiltration, percolation, recharge, capillary rise) | one net flux per interface from the model mass budget, top down; down: ratio of the water above (incl. its inflow); up: ratio of the store below at the start of the step | 1 |
| Canopy evaporation `ecan` > 0 | canopy | 1 |
| Transpiration `etran` | soil layers, share `btrani` (Noah-MP's root uptake, recomputed from the soil water before the step, `opt_btr = 1` form) | 1 |
| Ground evaporation `edir` > 0 | split as Noah-MP: snow sublimation `min(edir, sneqv/dt)` from the snow pack, the rest from soil layer 1 | snow 1; soil Craig-Gordon `wtr_alpha_cg`, n = 0.67, h = q1/q_sat(T_g), R_s of soil layer 1 and R_v of the lowest layer, both of the species' bulk set |
| Dew / frost (`ecan` < 0, `edir` < 0) | onto the canopy, onto the snow pack if there is snow, else onto soil layer 1; at the set's lowest-layer vapour ratio | α_l (T ≥ 273.15 K) or α_i at the leaf / ground temperature |
| Surface runoff | first the water reaching soil layer 1 (rain, melt), the rest from the layer | 1 |
| Baseflow `runsub` | aquifer | 1 |
| Rest below the aquifer (Noah-MP's balance error) | drains at the aquifer ratio, or is created at the land column ratio | 1 |

Water the model takes from an empty store gets the land column ratio of the set (`rdef`, as
`wtr_col_ratio`). Glacier points (`noahmp_glacier`) use the same step (no canopy, no
transpiration).

**Surface flux to the air** (`wtr_evap_lnd`, in the units of `evap`): each part of the land
evaporation is its latent heat flux (`evcw`, `trans`, `evbs`) / (ρ L_v), so the parts add up to
Noah-MP's `evap` exactly as the model does it (sublimation has the latent heat of sublimation in
`evbs`); times the set's tracer/model ratio of that part. Upward parts: a bulk set its own (from
its land fluxes); a tag all parts at the ratio of its bulk set (1 for H2O tags without a bulk
set) × `wtr_tag_frac`. Dew/frost: every set at its own ratio × α (the same amount
the land store gets). H2O sets (bulk and tags) get `evap` itself, so
for them nothing changes and tests A–D keep their meaning. In `satmedmfvdifq` the land part
enters as `wtr_frac_lnd × wtr_evap_lnd`, the rest of `evap` (ocean, sea ice on a fractional grid)
as before.

What a tag's land stores mean: the tagged water that fell as precipitation and soaked in. With
tag `COL`, `LETRAN_H2O_COL / LETRAN_H2O` is the share of the transpiration that is recycled
column water. The flux a tag gives the air does not come from its own stores (a tag relabels all
surface evaporation).

Rules checked against the design rules of this document:

- Non-fractionating moves are one net move per interface (no process-by-process tracking); every
  fractionating flux (soil evaporation, dew, frost) is its own `wtr_transfer` with an α.
- H2O: every α is 1, so the H2O bulk set's land stores must equal the model stores (new check,
  `LW*_H2O` = `LW*`), and its surface flux is `evap` as before.
- Created water (store taken below 0, Noah-MP balance error) gets the land column ratio.
- Tags: land tag stores start like the atmosphere (`wtr_init_tags`), so tests C and D also hold
  in the land (tag = bulk or f × bulk in every store).
- Model unchanged: only tracer lines; with tagging off every new array has size 0.

Known simplifications (to look at after the first runs):

- All precipitation passes through the canopy store (Noah-MP sends part of it straight to the
  ground); no effect on H2O, small mixing of the canopy δ with the throughfall δ.
- Rain and snow reach the land at one ratio (the last step's total tracer precipitation).
- Root-uptake shares use the `opt_btr = 1` formula for every `iopt_btr` (the suite uses 1).
- Soil evaporation: Craig-Gordon without the soil resistance; h uses the lowest model layer;
  α kept within [0, 2]; equilibrium where h ≥ 0.98.
- Leaf water is not a store (transpiration at the root-water δ: steady state).
- Isotope tags include their own dew in the land part; their H2O twin keeps
  the old rule (`evap`). Differs only at steps with dew and evaporation at the same time.

Tests (2026-12-04):

| Test | Run | Pass if | Result |
|---|---|---|---|
| Build | cmake (new file, `.meta` changes), then make | builds | ✅ |
| A | `flux_chaz_2022081500`, `twpice`, tagging off | `output.nc` byte-identical to the baseline | ✅ byte-identical to `baseline_v8` |
| B land + isotopes | `gabls3_noahmp`, `flux_clar_2022081500`, tagging on, 3 species + `COL`, `wtr_lnd_init_dD = -50.`, `wtr_lnd_init_d18O = -7.` | H2O bulk = model in the air; `LWCAN_H2O`, `LWSNOW_H2O`, `LWSOIL_H2O`, `LWAQ_H2O` = the model stores (rounding); `LETRAN_H2O` = `LETRAN`; land δ finite; soil layer 1 enriched over time | ✅ `qv_H2O` = `qv` exact; land stores and `LETRAN` exact; `LECAN`/`LEDIR` differ only by canopy dew (the sets put dew in `LDEW`); `LWSNOW_H2O` residual 4e-28 with no model snow (harmless). Isotopes: soil layer 1 enriches and its d-excess falls; transpiration δ ≈ root-zone δ |
| C / D | same cases, test mode, `'bulk'` / `'fraction'` | tag = bulk / f × bulk in the air and in every land store | not run |
| E | `arm_sgp_summer_1997_A`, `--n_itt_out 1`, 3 species | `_ps` suite, no Noah-MP: model identical; H2O sets as the 2026-11-25 run | ✅ model and `QFLX_H2O` identical; H2O sets differ ~1e-9 (rounding, from the 11-23/24 fixes); `_ps` has no `GFS_surface_composites_post`, so `wtr_frac_lnd` = 0, isotope flux path unchanged, `L*` fields 0 |

Caveats seen in the land runs: the bare-soil evaporation is very light (δD −250 to −370 ‰,
some values clamped at α = 0) and rain is heavy (δD about +138 ‰), because the air vapour
starts and is advected at δ = 0 (step 2f, advected vapour δ). Not a bookkeeping error.

### Step 13, ocean and sea ice (2026-12-08; built and tested 2026-12-09, all tests passed)

Goal: isotope sets get their own surface flux over open water and sea ice, as over land since
step 12, so ocean-sourced water (in 3D: ocean regional tags such as `ATL`, `IND`) carries a
realistic isotope signal from its source. NSST, sea ice and the compositing are not changed: one
tracer block after the compositing in `GFS_surface_composites_post`, and one branch in the
surface-flux block of `satmedmfvdifq`. All of it is physics code, so it is the same in the 3D UFS;
the 3D host only has to declare `wtr_ocn_r`, `wtr_evap_wat` and `wtr_frac_wat` like the SCM.

**Weights.** The composite `evap` is `txl·evap_lnd + txi·evap_ice + txo·evap_wat` on a fractional
grid (`txi = cice·(1 − landfrac)`, `txo = 1 − landfrac − txi`), and on a non-fractional grid
`evap_wat` (open water, lakes), or `cice·evap_ice + (1 − cice)·evap_wat` (sea ice). The tracer block
uses the same weights (with `cice` kept from before the compositing, which can set it to 0) and
gives `wtr_frac_wat = txo + txi` and `wtr_evap_wat = (txo·F_o + txi·F_i)/(txo + txi)`.

**Fluxes of an isotope set** (kinematic, as `evap`):

| Part | Flux | Inputs |
|---|---|---|
| Open water, `evap_wat` > 0 | `evap_wat × R_ocn × wtr_alpha_cg(…, akin)` | `R_ocn` = `wtr_ocn_r`; T_s = `tsfc_wat` (NSST skin); h = max(q₁, 1e-8)/`qss_wat` (as NSST's `evap`); R_v = lowest-layer vapour of the species' bulk set / model q₁; 1 − k = `wiso_kmol` (Merlivat & Jouzel 1979, Brutsaert smooth/rough, Charnock roughness) with ρ, z₁ of the lowest layer and `uustar_wat` (≥ 0.01 m s-1) |
| Sea ice, `evap_ice` > 0 | `evap_ice × R_ocn` | no fractionation (layer-by-layer sublimation, as iCESM) |
| Dew / frost, flux < 0 | flux × own lowest-layer ratio × α | α_l (air T ≥ 273.15 K) or α_i, as the PBL dew path |
| Tags, upward parts | as the bulk set × `wtr_tag_frac` | a tag gets all surface evaporation; in 3D a regional tag will take it only inside its region |

In `wtr_alpha_cg` (shared with the land): equilibrium 1/α_l where h ≥ 0.98, factor kept in [0, 2].
`satmedmfvdifq`: an isotope set with `wtr_frac_wat > 0` gets `wtr_frac_wat × wtr_evap_wat` for the
whole non-land part, plus the land part of step 12.

Rules checked against this document: H2O sets (bulk and tags) do not use the new arrays, so the
H2O bulk set still equals the model water and tests A–D keep their meaning; tagging off: all new
arrays have size 0 or are not used; the model code is unchanged (the only lines inside the model
routine are the `wcice` copy before the compositing and the tracer block after it).

Known simplifications:

- Sea spray (`lseaspray = .true.` in this suite) is part of `evap_wat` and gets the Craig-Gordon
  ratio, although spray evaporates without fractionation.
- Lakes (non-fractional grid, `use_lake_model`) use the ocean ratio.
- Sea ice has no tracer store: it sublimates at the ocean ratio (real sea ice is a few ‰ heavier).
- One ocean value per species, not a map (in 3D a field can replace `wtr_ocn_r` later).
- The kinetic factor uses the open-water friction velocity, floored at 0.01 m s-1 (below that the
  smooth-regime formula is not defined).
- In the SCM the vapour R_v near the surface is partly advected air at δ = 0 (forcing), so the
  flux is lighter than with realistic vapour (unit check: HDO flux δ −287 ‰ against vapour at
  δ = 0, −48 ‰ against vapour at −80 ‰, h = 0.75, 300 K). In 3D the dynamical core brings
  realistic vapour.

Unit check (scratch, 2026-12-08): 1 − k = 0.997 (HDO) / 0.997 (H218O) at u* = 0.3 m s-1, 0.994 /
0.993 at 0.01 m s-1. Both changed schemes compile (`ifx`, outside the build).

Tests to run (cmake needed: new `.meta` arguments and dependencies):

| Test | Run | Pass if |
|---|---|---|
| Build | cmake with both suites, then make | builds ✅ 2026-12-09 |
| A | `flux_chaz_2022081500`, `twpice`, tagging off | `output.nc` byte-identical to the baseline ✅ 2026-12-09 (`cmp`, both cases) |
| E | `arm_sgp_summer_1997_A`, `--n_itt_out 1`, 3 species | `_ps` suite: model and H2O sets identical to the step 12 run (no `GFS_surface_composites_post`, so nothing changes) ✅ 2026-12-09: model fields identical to the 2a run; H2O sets differ only as already listed for the 2026-11-25 fixes (`qv_H2O` 2.8e-9, `qv_H2O_COL` 4.9e-8); isotope sets identical to 2a (δ = 0 flux) |
| Ocean | `twpice` (open ocean), 3 species + `COL`, `'zero'` tags | H2O bulk = model; `QFLX_H2O` unchanged; isotope values finite, 0 ≤ isotope tag ≤ isotope bulk; `QFLX_HDO/QFLX_H2O` < 1 (flux lighter than the ocean), surface vapour δ falls from 0 and its d-excess rises above 0 (kinetic effect) ✅ 2026-12-09: model fields identical to 2a; bulk − model `qv` 9e-10 (float32 output rounding, as before); isotopes finite, 0 ≤ tag ≤ bulk; evaporation (594 h, median) δD −80 ‰, δ¹⁸O −14.0 ‰, d-excess +26 ‰ (2a: 0); lowest-level vapour mean δD −61 ‰, δ¹⁸O −8.9 ‰, d-excess +9.9 ‰ (2a: −22 / −2.6 / −1.2) |
| Sea ice | `MOSAiC-AMPS` | as Ocean; sublimation δ = ocean δ ✅ 2026-12-09: point is all sea ice (`slmsk` 2, `fice` 1), so no Craig–Gordon; model fields identical to 2a, bulk − model `qv` 0; isotopes finite, 0 ≤ tag ≤ bulk; sublimation δ = 0 = ocean δ. With δ_ocean = 0 this matches the old path, so the ocean value test is needed to show the sea-ice path is used |
| Land | `flux_clar_2022081500` | unchanged from step 12 (land point, `wtr_frac_wat` = 0) ✅ 2026-12-09: `landfrac` 1, no sea ice, so `wtr_frac_wat` = 0 and the isotope flux is the step 12 land flux; model fields and H2O sets identical to the 2a run (0); isotopes finite, 0 ≤ tag ≤ bulk |
| Ocean value | `twpice` and `MOSAiC-AMPS` with `wtr_ocn_dD = -10.`, `wtr_ocn_d18O = -1.` | `twpice`: evaporation δ shifts by about the ocean δ; `MOSAiC-AMPS`: sublimation δ = −10 / −1 ‰ exactly; H2O sets and model unchanged ✅ 2026-12-09 (vs the same runs at 0 ‰): model and H2O fields identical (`twpice` 195, `MOSAiC-AMPS` 201 fields); isotopes finite, 0 ≤ tag ≤ bulk. `MOSAiC-AMPS`: sublimation δD −10.00 ‰, δ¹⁸O −1.00 ‰ at every upward-flux output (sea-ice path in use). `twpice`: evaporation shift median −13.1 ‰ δD, −1.39 ‰ δ¹⁸O (5–95 %: −27…−10.6 and −2.9…−1.1); more than the ocean shift because Craig–Gordon divides the ocean term by 1 − h, less than 1/(1 − h) times it because the near-surface vapour follows (lowest-level vapour −6.4 / −0.69 ‰) |

### Update to NCAR `main` (2026-12-10)

After step 13 was committed (Physics `760f4e30`, SCM `2deb7455`), both repositories were merged with
NCAR `main` again: Physics 1 commit (`6902bc7a`), SCM 5 commits (`0d9d3b2d`). Both only move the
Python version of the CI and tool environments to 3.13 (spack-stack) and update GitHub templates
and workflows; no Fortran, `.meta` or namelist file changes. Physics merged without conflicts
(`bc770515`); in the SCM (`2fe5f9ac`) only the `ccpp/physics` submodule pointer conflicted,
resolved by pointing it to the physics merge, which contains NCAR's physics commit. Both branches
are 0 commits behind NCAR `main` and pushed to the forks. Pushing needs a GitHub token with the
`workflow` scope, because the merge changes files in `.github/workflows/`.

| Test | Result |
|---|---|
| Tagging off, `flux_chaz_2022081500`, after `make` | ✅ 2026-12-10 (with the step 2b build): `output.nc` byte-identical to the baseline (`cmp`) |

### Update to NCAR `main` of 2026-12-22 (merged, built and tested 2026-12-30)

Physics merged with `e8f22e2b` (the commit NCAR's SCM uses), SCM with `57c485db`. This replaces the
"0 commits behind" status of the 2026-12-10 update above.

- Conflicts: `satmedmfvdifq.F` (NCAR's `if (.not. mlm)` around the `mfscuq` call, then our updraft
  and downdraft tracer block, unchanged) and `satmedmfvdifq.meta` (both dependency lists kept).
- **`mlm = .true.` is not supported with tagging.** `mfscuq_mlm` changes the tendencies of vapour,
  cloud water, ice and snow directly and has no tracer code. It is off by default and in all
  our namelists.
- NCAR changes that could affect other cases or settings: Thompson initial condensate is converted
  back to moist values, shallow convection no longer resets the convective cloud and mass fluxes
  where it is not active, and radiation is updated. Of the four cases below, only `MOSAiC-AMPS`
  changed, slightly.
- New test namelists: `input_wtrOFF.nml` (test A) and `input_wtrC.nml` (test C). New
  [user guide](README_water_tracers_user_guide.md).

| Test | `twpice` (594 h) | `flux_clar_2022081500` (48 h) |
|---|---|---|
| Output vs the version before the merge, tagging on | ✅ model 141 of 141, H2O sets 44 of 44, isotope sets 88 of 88 fields identical | ✅ 147 of 147, 44 of 44, 88 of 88 |
| A: model fields, tagging on vs off | ✅ 127 of 127 identical | not run |
| B: H2O bulk vs model water; 0 ≤ tag ≤ bulk | ✅ `qv` ≤ 9.3e-10 (output rounding) | ✅ `qv` 0 |
| C: tag = bulk (relative difference) | ✅ ≤ 8.9e-8 | not run |
| D: tag = 0.3 × bulk (relative difference) | ✅ ≤ 2.4e-8 | ✅ ≤ 2.5e-8 (`LWSNOW` 6.2e-6, almost no snow) |

| Test | `MOSAiC-AMPS` (sea ice, 168 h) | `arm_sgp_summer_1997_A` (`_ps` suite, 96 h) |
|---|---|---|
| Output vs the version before the merge, tagging on | model changes slightly (T ≤ 0.007 K, `qv` ≤ 1.6e-7), see below | ✅ hourly model and H2O fields identical, except the land stores, which are now 0 (fix of 2026-12-16, not the merge); isotopes ≤ 5e-17 |
| B: H2O bulk vs model water; 0 ≤ tag ≤ bulk | ✅ `qv` 0 | ✅ `qv` ≤ 1.2e-10 (output rounding) |
| D: tag = 0.7 × bulk (relative difference) | ✅ ≤ 5.8e-8 | not run |

`MOSAiC-AMPS` starts with cloud, so NCAR's Thompson fix (initial condensate converted back to moist
values) acts there: at hour 0, new / old `ql` and `qi` = 1 − `qv` at every cloudy level (0.9992 to
0.9994), and `qv` and `T` are identical. `twpice` and SGP A start without cloud. Use one version for
all runs of a case that starts with cloud.

### Isotopes, step 2b: kinetic effect for ice (2026-12-10; built and tested)

Goal: ice that grows from vapour in supersaturated air takes up fewer heavy isotopes than in
equilibrium, because the heavy molecules diffuse more slowly to the crystal (Jouzel & Merlivat
1984). This sets the d-excess of cold-cloud vapour, snow and polar precipitation. Second, the
SAMF updraft condensate was made with the liquid α at all temperatures (2a: convective cloud ice
0.63–0.84 of equilibrium); it now uses the scheme's own liquid/ice split. Physics code only, so
the same in the 3D UFS; no new arguments, no `.meta` change, no namelist option.

| Process | Before (2a) | Step 2b |
|---|---|---|
| Vapour → ice (`wtr_proc_dep_ice`): Thompson vapour–ice/snow/graupel exchange, PBL frost, Noah-MP frost, frost over water and sea ice | α_i(T) | α_i × α_k below 253.15 K, α_k = S_i / (1 + α_i (S_i − 1) D/D_i), S_i = 1 − 0.002 (T − 273.16) (Jouzel temperature form, tuned by iCESM to Antarctic d-excess), at most 2; α_i above 253.15 K |
| SAMF updraft condensate and cloud-top water (`samfdeepcnv`, `samfshalcnv`) | α_l(T) | `wtr_alpha_mixed`: (1 − f) α_l + f α_i α_k, f = (263.16 − T)/30 within [0, 1], the split the scheme uses for its detrained cloud water |

As iCESM (`wiso_akci`): S_i from temperature, not from the model's own supersaturation
(iCESM's option `wtrc_use_ice_supsat` is off by default); the kinetic effect switches on at
253.15 K, so α of vapour → ice jumps there (HDO −9 ‰, H₂¹⁸O −1.8 ‰).

Unit check (scratch, 2026-12-10), α of vapour → ice, HDO / H₂¹⁸O:

| T (K) | 263.16 | 253.16 | 253.14 | 243 | 233 |
|---|---|---|---|---|---|
| equilibrium α_i | 1.151 / 1.0169 | 1.173 / 1.0187 | 1.173 / 1.0187 | 1.199 / 1.0207 | 1.228 / 1.0228 |
| with kinetic effect | 1.151 / 1.0169 | 1.173 / 1.0187 | 1.164 / 1.0169 | 1.183 / 1.0179 | 1.205 / 1.0189 |
| ε_D − 8 ε_18 (‰), equilibrium / kinetic | 15.8 / 15.8 | 23.4 / 23.4 | 23.4 / 29.2 | 33.2 / 40.6 | 45.4 / 53.5 |

`wtr_alpha_mixed` is exactly α_l at T ≥ 263.16 K (warm convection unchanged bit for bit) and exactly
1 for H2O. All changed files compile (`ifx`, outside the build).

Rules checked against this document: H2O sets (bulk and tags) have α = 1 exactly, so the H2O
bulk set still equals the model water and H2O output must be bit-identical to the step 13 runs;
no model line changes; every fractionating process keeps its own call (only the α changes).

Known simplifications:

- S_i from temperature only (no dependence on the actual vapour excess in the model).
- The SAMF condensate of one level is one transfer with a blended α, not separate liquid and ice
  transfers; detrained ice and liquid then share one composition (as before).
- The supersaturated SAMF downdraft condenses with the liquid α.
- Freezing of liquid (riming, homogeneous freezing) does not fractionate (as iCESM).

Tests to run (no `.meta` change: `make` only, no cmake). Reference for the tagging-on runs: the
step 13 runs kept as `scm/run/step13_ocn0_<case>_SCM_GFS_v17_p8_ugwpv1` (`twpice`, `MOSAiC-AMPS`):

| Test | Run | Pass if |
|---|---|---|
| Build | `make` | builds ✅ 2026-12-10 |
| A | `flux_chaz_2022081500`, tagging off | `output.nc` byte-identical to the baseline (also checks the NCAR update of 2026-12-10) ✅ 2026-12-10 (`cmp`) |
| Warm/no ice | E: `arm_sgp_summer_1997_A`, `--n_itt_out 1` | model and H2O sets identical to step 13; isotopes change only where there is convective ice or deposition |
| Convective ice | `twpice`, tagging on | model and all H2O fields identical to `step13_ocn0_twpice…`; isotopes finite, 0 ≤ tag ≤ bulk; d-excess of cloud ice and snow higher where T < 253 K |
| Cold cloud, deposition | `MOSAiC-AMPS`, tagging on | model and all H2O fields identical to `step13_ocn0_MOSAiC…`; isotopes finite, 0 ≤ tag ≤ bulk; cloud ice below 253 K on the kinetic line (enrichment over the local vapour = α_i α_k − 1) |

Results (2026-12-10, `make` only; tagging on, 3 species + `COL`, `'zero'` tags, ocean at 0 ‰;
reference: the step 13 runs):

| Check | `twpice` | `MOSAiC-AMPS` | SGP A (`--n_itt_out 1`) |
|---|---|---|---|
| Model and H2O fields vs step 13 | ✅ 195 of 195 identical | ✅ 201 of 201 identical | ✅ 195 of 195 identical |
| Isotopes finite, 0 ≤ isotope tag ≤ isotope bulk | ✅ | ✅ | ✅ |
| Isotope fields changed | 40 of 88 | 40 of 88 | 40 of 88 |
| Cloud ice HDO enrichment over the local vapour, T 240–253 K, / α_i α_k − 1 (step 13) | 0.65 (0.72) | **1.02** (1.10) | 0.50 (0.56) |
| Same, T < 240 K | 0.66 (0.78) | **1.03** (1.15) | 0.36 (0.42) |
| Same, T ≥ 263 K (unchanged by design) | 0.93 (0.93) | — | 0.76 (0.77) |
| Cloud ice d-excess, T < 253 K, median | +13.4 ‰ (+6.6) | +7.6 ‰ (+3.8) | −14.0 ‰ (−20.3) |
| Snow d-excess, median | +2.9 ‰ (+0.9) | +7.0 ‰ (+4.4) | −6.9 ‰ (−8.8) |
| In-cloud vapour d-excess, T < 240 K | −8.0 ‰ (+2.4) | −16.0 ‰ (−12.4) | −13.3 ‰ (−18.4) |
| Surface precipitation, median δD / d-excess | rain (microphysics) +124.7 / +14.8 ‰ (+124.5 / +13.9) | snow +60.8 / +6.0 ‰ (+65.0 / +3.3) | rain (microphysics) +164.5 / +14.8 ‰ (+168.5 / +13.9) |

What this shows:

- **Bookkeeping:** H2O sets and the model are bit-identical to step 13 in all three cases (α = 1
  exactly for H2O), so the H2O bulk set still equals the model water.
- **Deposition (Thompson, `MOSAiC-AMPS`):** the cloud ice below 253 K is now on the kinetic line
  (1.02–1.03 of α_i α_k − 1, was 1.10–1.15 of it, i.e. on the equilibrium line); between 253 and
  263 K, where there is no kinetic effect, it is unchanged (0.93–0.95).
- **d-excess:** ice and snow get higher d-excess in all three cases (as the unit check, ε_D − 8 ε_18
  larger with the kinetic effect). The cold in-cloud vapour gets lower d-excess where ice grows in
  place (`MOSAiC-AMPS`, `twpice`), as mass balance requires; on SGP A it rises (−18.4 → −13.3 ‰),
  where the cold vapour is mostly detrained from convective updrafts that now distil with the ice α.
- **Convective ice (`twpice`, SGP A)** is lighter than equilibrium with the local vapour, before
  and after 2b (0.4–0.8). This is not a test of α: convective ice is made in the updraft parcel
  from vapour that has already been distilled on the way up (Rayleigh), and is compared here with
  the environment vapour. A larger α (ice instead of liquid below 263 K) depletes the parcel
  faster, so the detrained ice is lighter still. The expectation written before the runs
  ("convective ice closer to equilibrium") was wrong for this reason.
- Warm processes (T ≥ 263 K) do not change, as designed.

### Isotopes, steps 2c and 2d: rain–vapour exchange and kinetic rain evaporation (2026-12-10; built and tested)

Goal: falling rain exchanges molecules with the vapour around it and tends toward isotopic
equilibrium with it (2c), and rain evaporating into unsaturated air fractionates more than in
equilibrium because the heavy molecules diffuse more slowly (2d). Together they set the δ and
d-excess of rain and of the vapour below cloud, and the amount effect. Physics code only (same in
3D UFS); no namelist option, no `.meta` change.

| Process | Before | Steps 2c, 2d |
|---|---|---|
| Rain evaporation (Thompson `prv_rev`; SAMF below cloud; deep-convection downdraft) | `wtr_transfer` with 1/α_l | with 1/α_eff, α_eff = α_l h′ / (1 + α_l (D/D_i)^0.58 (h′ − 1)), h′ = 0.75 + 0.25 rh (iCESM `wiso_akel`); 1/α_l at rh ≥ 1 |
| Exchange of rain with the vapour (Thompson every level with rain; SAMF below cloud where the rain could evaporate) | none | rain tracer relaxes by `fequil` toward equilibrium with the vapour (rain ratio = α_l × vapour ratio), total tracer kept, no water moved |
| `fequil` | | 1 − exp(−t_exposure/t_adjust): drop adjustment time of Lee & Fung (2008), as iCESM `wtrc_equil_time`. SAMF: fall time through the layer, radius from the rain rate (Marshall-Palmer). Thompson: the time step (rain is a store), mean-volume radius from rain mass and number |

Sets: every set except the H2O bulk set. H2O tags have α = 1: no fractionation, but the tagged
shares of rain and vapour mix in proportion, like the model water (as iCESM, which applies its
equilibration to every tracer but the bulk one). So the H2O bulk set and the model are unchanged
bit for bit, and the **H2O tag fields change** against step 2b (by design). Isotope tags go through
the same exchange as their H2O twin tag. The deep-convection downdraft gets only the kinetic
evaporation, no exchange: its rain is the column's rain pool, far larger than the downdraft
parcel it would exchange with.

Different from iCESM: in `wtrc_liqvap_equil` the part of the rain that does *not* equilibrate is set
to the vapour ratio (complete mixing without fractionation), so all rain mixes with the vapour in
every layer whatever the drop size. Here that part keeps its own composition, which is what the
adjustment time describes (a 1.5 mm drop falling 200 m equilibrates 12 %). Stewart (1975) is not
used (iCESM also has it switched off).

Unit check (scratch, 2026-12-10):

| Check | Result |
|---|---|
| α of rain evaporation, HDO, 293 K, rh 0.3 / 0.6 / 0.9 / 1.0 | 0.902 / 0.912 / 0.920 / 0.922 (equilibrium 1/α_l = 0.922); H₂¹⁸O 0.985 / 0.987 / 0.990 / 0.990; H2O exactly 1 |
| `fequil` HDO, 290 K, 900 hPa, radius 0.1 / 0.5 / 1.5 mm: falling 200 m; held 600 s | 1.00 / 0.61 / 0.12; 1.00 / 1.00 / 0.95 |
| Full exchange, HDO: vapour −100 ‰ (0.01), rain 0 ‰ (0.001) | rain −18.7 ‰, vapour −98.1 ‰, rain/vapour = α_l exactly; tracer kept to 1e-18 |
| H2O tag, vapour 20 % tagged, rain 40 %; fequil 0 / 0.5 / 1 | rain 40 / 30.9 / 21.8 %, tracer kept exactly |
| Tag = bulk (ratio 1 everywhere), fequil 0.7 | ratio stays 1 to 6e-16 (test C holds to rounding) |

All changed files compile with the build's flags (`ifx -fpp -real-size 64`, outside the build).

Known simplifications:

- SAMF exchange uses the layer-mean vapour (as the model's own rain evaporation); no exchange in
  the updraft (the condensate forms there in equilibrium with the parcel).
- Thompson: drops of one size per level (mean volume radius), exposure = time step.
- Snow and graupel do not exchange (as iCESM: ice does not equilibrate).

Tests to run (no `.meta` change: `make` only). References: the step 2b runs, kept as
`scm/run/step2b_<case>_SCM_GFS_v17_p8_ugwpv1` (`twpice`, `MOSAiC-AMPS`, `arm_sgp_summer_1997_A`):

| Test | Run | Pass if |
|---|---|---|
| Build | `make` | builds ✅ 2026-12-10 |
| A | `flux_chaz_2022081500`, tagging off | `output.nc` byte-identical to the baseline ✅ 2026-12-10 (`cmp`) |
| Rain, ocean | `twpice`, tagging on | model and H2O bulk fields identical to step 2b; H2O tag fields change; isotopes finite, 0 ≤ tag ≤ bulk; surface rain closer to equilibrium with the lowest-layer vapour (2b: rain δD +125 ‰ against vapour −61 ‰, equilibrium about +20 ‰); rain d-excess lower, sub-cloud vapour d-excess higher where rain evaporates |
| Rain, land | E: `arm_sgp_summer_1997_A`, `--n_itt_out 1` | as `twpice`; isotope budget closes as before (`notes/budget_tags.py`) |
| Snow | `MOSAiC-AMPS` | model and H2O bulk identical to step 2b; little change (little rain) |

Results (2026-12-10, `make` only; tagging on, 3 species + `COL`, `'zero'` tags; reference: the
step 2b runs). Rain: surface rain of the set with H2O rain > 1e-8 m s-1 (hourly output for
`twpice`, every step for SGP A); "equilibrium" = α_l(T₁) × the lowest-layer vapour.

| Check | `twpice` | SGP A (`--n_itt_out 1`) | `MOSAiC-AMPS` |
|---|---|---|---|
| Model and H2O bulk fields vs 2b | ✅ 173 of 173 identical | ✅ 173 of 173 identical | ✅ 179 of 179 identical |
| H2O tag fields changed (mixing, by design) | 9 of 22 | 10 of 22 | 10 of 22 |
| Isotopes finite; tags ≥ 0 and ≤ max(bulk, 0) | ✅ | ✅ | ✅ |
| Column budget max \|R\| H2O / HDO / H218O / tags | — (hourly) | ✅ 0.35 / 0.42 / 0.36 / 0.04–0.05 mm (2b: 0.35 / 0.40 / 0.36 / 0.04–0.05) | — |
| Microphysics rain δD, median: model / equilibrium | +36.8 / +24.4 ‰ (2b: +73.0 / +19.9) | +89.7 / +79.3 ‰ (2b: +156.1 / +67.8) | (no rain) |
| Convective rain δD, median: model / equilibrium | +19.8 / +15.9 ‰ (2b: +48.0 / +5.3) | +84.9 / +78.3 ‰ (2b: +125.6 / +72.8) | |
| Rain d-excess, microphysics / convective | +6.8 / +8.2 ‰ (2b: +5.3 / +11.2) | +7.7 / +5.5 ‰ (2b: +14.1 / +11.3) | |
| Lowest 10 levels vapour, mean δD / d-excess | −53.4 / +10.0 ‰ (2b: −60.3 / +9.5) | +3.1 / +1.1 ‰ (2b: −4.2 / −0.2) | −90.4 / −9.7 ‰ (2b: −90.8 / −9.7) |
| `COL` share of microphysics rain | 0.114 (2b: 0.048) | 0.195 (2b: 0.121) | |
| corr(rain rate, rain δD), microphysics / convective | −0.42 / +0.16 (2b: −0.64 / −0.54) | +0.84 / +0.60 (2b: +0.64 / −0.86) | |

Isotope bulk condensate has rounding-level negative values where the model water is 0 (down to
−1.2e-11 in `qr_HDO` on SGP A); the same sizes are in the step 2b runs (fewer points now), and the
clip sets the tag to 0 there.

What this shows:

- **Bookkeeping:** model and H2O bulk bit-identical to 2b; isotope and tag budgets close as before.
- **Exchange works:** surface rain is now within 4–12 ‰ δD of equilibrium with the near-surface
  vapour (2b: 25–90 ‰ heavier). The rain gives heavy isotopes to the sub-cloud vapour (δD up by
  7 ‰), and its `COL` share moves toward that of the near-surface vapour, which is mostly surface
  water. The rest of the offset is the kinetic enrichment of evaporating drops (2d).
- **Amount effect is weaker or reversed** (corr from −0.5…−0.9 to −0.4…+0.8). Small drops in
  light rain now equilibrate with the vapour and lose the enrichment from evaporation, while large
  drops in heavy rain keep some of their cloud signal. In nature the amount effect comes mostly
  from the vapour being depleted by convective downdrafts and recycling, which the rain then takes
  up (Lee & Fung 2008); in the SCM the large-scale forcing brings vapour at δ = 0 all the time,
  which damps that vapour signal. So the SCM amount effect is not a test of this step; to look at
  again with realistic advected vapour (3D, or an SCM option for the δ of the forcing).

### Tests C and D with land and isotopes (2026-12-10)

First run of tests C and D with the Noah-MP tracer stores (step 12) and with isotopes whose δ
varies (land water at δD −50 ‰, enriched rain). Cases `flux_clar_2022081500` (summer: soil
evaporation, transpiration, canopy, dew) and `flux_clar_2023011500` (winter: snow, frost), 48 h,
3 species + `COL`. Check: every tag field = f × its bulk field (air, all phases, precipitation,
`QFLX`, the 4 land stores `LW*` and 7 land fluxes `L*`), H2O, HDO and H218O.

Test C found two bugs, both fixed:

| Bug | Where | Effect | Fix |
|---|---|---|---|
| In test mode, tags got `+ dqv` also where the forcing dries the air; isotope bulk sets dry at their own ratio | `scm/src/scm_water_tracers.F90`, `wtr_host_forcing` | Test mode only: HDO tag vs HDO bulk 14 % off after 48 h (summer), invisible before because δ was 0 everywhere | In test mode tags get the forcing of their bulk set: `+ dqv` (× `wtr_tag_frac`) where it moistens, and isotope tags dry at their own ratio (column ratio beyond), as isotope bulk sets. Normal runs and H2O tags unchanged |
| After the convective sub-stepping of isotopes, isotope tags were limited to the column range of their ratio to the H2O tag (`wtr_ratio_limit`); isotope bulk sets were not limited | `samfdeepcnv.f`, `samfshalcnv.f` | Normal runs too: where downdraft rain evaporation makes vapour heavier than any level before the scheme, the tag was cut back and the bulk set was not (first at step 105, 660 hPa, HDO tag 0.1 % below the bulk set) | The same limiter for isotope bulk sets, against the model vapour. Isotope bulk results change where it acts (see below); model and H2O sets unchanged |

Results after the fixes (2026-12-10, max |tag − f·bulk| relative to max |bulk|, points with bulk ≥ 0):

| Test | `flux_clar_2022081500` | `flux_clar_2023011500` |
|---|---|---|
| C (`'bulk'`, test mode) | ✅ 0 in every land store and flux; air ≤ 2e-17 | ✅ 0 land; air ≤ 4e-14 |
| D (`'fraction'`, f = 0.5) | ✅ 0 in every land store and flux; air ≤ 1.5e-15, except one point of HDO rain at 2.3e-9 (4e-8 of the local value: float32 output) | ✅ 0 land; air ≤ 6e-14 |

The only other value above 1e-12 in test C, H2O `LWSNOW` 5.4e-6, is relative to a store that never
holds more than 4e-28 mm in August (model snow 0): the tag differs by 2e-33 mm, rounding.

What this shows: with varying δ, every process in the land, the surface fluxes, convection and the
microphysics keeps a tag that is a fixed fraction of its bulk set at that fraction, for the H2O
and the isotope sets. Outputs kept as `scm/run/testC_flux_clar_<date>_…` and `testD_…`.

Effect of the limiter fix on normal runs (`'zero'` tags, compared with the step 2c/2d runs kept as
`scm/run/step2cd_<case>_…`, 2026-12-10):

| Check | `twpice` | SGP A (`--n_itt_out 1`) | `MOSAiC-AMPS` |
|---|---|---|---|
| Model and H2O sets (bulk and tags) | ✅ 195 of 195 identical | ✅ 195 of 195 identical | ✅ 201 of 201 identical |
| Isotope fields changed | 40 of 88 | 31 of 88 | 0 (no deep convection with rain) |
| Vapour δD change, mean over time, below 500 hPa | 1–4 ‰ (heavier) | 1–2 ‰ (lighter near the surface) | 0 |
| Vapour δD change near cloud top (q < 0.2 g/kg) | mean 9–22 ‰, max 276 ‰ | mean up to 49 ‰ at 200 hPa, max 242 ‰ | 0 |
| Level-to-level noise of vapour δD (mean \|2nd difference\|) | 5.1 ‰ (was 6.8) | 3.3 ‰ (was 4.1) | |
| Surface rain δD, median | conv. +21.1 (was +19.8), micro. +39.7 (was +36.8) ‰ | conv. +82.5 (was +84.9), micro. +87.8 (was +89.7) ‰ | |
| Isotope budget max \|R\| HDO / H218O | | ✅ 0.29 / 0.35 mm (was 0.42 / 0.36) | |

The large changes are where the limiter is meant to act: near cloud top, where the sub-stepped
fields are tiny and their quotient is noise; the bulk sets now get the same cap as the tags, and
the vertical noise and the time spread of δD there go down. In the lower and middle troposphere
the change is a few ‰.

Fraction test f = 0.3 on `twpice` and SGP A (2026-12-10; SGP A reads
`input_GFS_v17_p8_ugwpv1_ps.nml`, which needs the same test settings). SGP A failed at the first
deep convection (step 287): HDO tag up to 35 % off 0.3 × bulk at the cloud-top levels, H2O tags
exact. Two more places where isotope tags and isotope bulk sets took different paths in the SAMF
isotope sub-stepping, both fixed (`samfdeepcnv.f`, `samfshalcnv.f`, `water_tracers_utils.F90`):

| Difference | Fix |
|---|---|
| Twin of the sub-stepping: the model vapour and its sources (`dellaq`) for isotope bulk sets, the H2O tag and its tracer sources for isotope tags. The H2O tag ends equal to f × model (H2O limiter), but its sources at cloud top differ from the model's | The H2O set of the same kind for both (`wtr_h2o_twin`: H2O bulk set for an isotope bulk set); the model vapour only if there is no H2O bulk set |
| Levels that set the range of the isotope ratio limiter, and of the column ratio `wrc`: every level for tags, levels with water > 1e-7 for bulk sets (`wrc`) or every level for both (limiter). Levels the scheme had at its floor (1e-10) have meaningless ratios | Levels where the model water > `wtr_qmin_ratio` (1e-7), for tags and bulk sets alike (new optional argument `qsel` of `wtr_ratio_limit`) |
| (also) Where the twin has no sub-stepped ratio, a tag was set to its evaporated rain only, a bulk set kept the scheme's value | The scheme's value for both (then limited). Replaced after the f = 0.7 test, see below |

Results after the fixes (max |tag − 0.3·bulk| / max |bulk|):

| Case | H2O | HDO | H218O |
|---|---|---|---|
| SGP A | ✅ ≤ 2.8e-8 | ✅ ≤ 2.8e-8 | ✅ ≤ 2.8e-8 |
| `twpice` | ✅ ≤ 2.2e-8 | ✅ ≤ 2.8e-8, snowfall 2.8e-6 | ✅ ≤ 2.2e-8, snowfall 3e-7 |

2e-8 is the float32 output (0.3 is not exact in binary). The `twpice` snowfall values are 8 of 544
steps with large-scale snowfall ~3e-16 m s-1 (absolute error 4e-20; the H2O tag there is exactly
0.3). Model and all bulk sets of the test runs are identical to the normal runs of the same build.
Outputs kept as `scm/run/testD03_<case>_…`.

These fixes change the isotope bulk sets of normal runs (twin and levels), not the model or the
H2O sets. Normal runs with the final build, compared with the runs before these fixes (`lim_<case>`):

| Check | `twpice` | SGP A | `MOSAiC-AMPS` |
|---|---|---|---|
| Model and H2O sets | ✅ 195 of 195 identical | ✅ 195 of 195 identical | ✅ 201 of 201 identical |
| Vapour δ change | ≤ 0.02 ‰ everywhere | 0 below 230 hPa; at the top cloud level (167 hPa) mean 10.5 ‰, max 130 ‰ | 0 |
| Surface rain δ | unchanged (≤ 0.01 ‰) | unchanged | |
| Isotope budget max \|R\| HDO / H218O | | ✅ 0.29 / 0.35 mm (unchanged) | |

So the fixes act only at the near-empty levels at the top of deep convection (SGP A), where the
bulk set had used ratios of the scheme's floor water.

Fraction test f = 0.7 (2026-12-10). `twpice` passed; SGP A failed: 1.2e-5 over the run, up to
7 % at step 287 (first deep convection, cloud top level 73), levels 65–66. Found with a temporary
per-stage check in deep convection, Thompson and the host (ratio tag × H2O bulk / (isotope bulk ×
H2O tag) − 1 after each stage, printed where > 1e-9; removed after the fix). The input to deep
convection was exact; the rain–vapour exchange below cloud (step 2c) gave the tag and the bulk
set evaporated-rain amounts (`wiev`) of opposite sign. Cause and fix (`samfdeepcnv.f`,
`samfshalcnv.f`):

| Cause | Fix |
|---|---|
| The exchange read the isotope vapour from `new_qtr`, which at that point holds the scheme's explicit isotope values. Those are what the sub-stepping replaces: at the cloud-top levels they are far off (HDO tag 4 × its H2O tag at level 65). The exchange of tags and bulk sets, and of normal runs, used a wrong vapour composition there | The vapour the rain meets = the level's isotope ratio to the model vapour before the scheme × the model vapour now (`qtr/q1 × new_q1`); no exchange where the model vapour ≤ `wtr_qmin_ratio` |
| Where the twin has no sub-stepped ratio (sub-stepped twin ≤ 0), the isotope kept the scheme's explicit value | The isotope keeps its own composition: the twin's new vapour × the isotope/twin ratio of the level before the scheme (the column's where the level has no water), + its evaporated rain. Proportional for tags and bulk sets by construction |

Full set after the fixes (2026-12-10, one build; max |tag − f·bulk| / max |bulk| over every field:
air, all phases, precipitation, `QFLX`, land stores and fluxes; temporary namelist copies with the
test settings, passed with `-n`, so the default namelists stay unchanged):

| Test | `twpice` | SGP A | `MOSAiC-AMPS` | `flux_clar_2022081500` |
|---|---|---|---|---|
| D, f = 0.3 | ✅ ≤ 2.2e-8 * | ✅ ≤ 2.8e-8 | | |
| D, f = 0.5 | ✅ ≤ 4.5e-8 * | ✅ ≤ 2.0e-8 | | |
| D, f = 0.7 | ✅ ≤ 5.4e-8 * | ✅ ≤ 5.6e-8 (was 1.2e-5) | | |
| D, f = 0.9 | ✅ ≤ 8.0e-8 * | ✅ ≤ 8.1e-8 | ✅ ≤ 8.3e-8 | ✅ ≤ 9e-8 (land stores and fluxes too) ** |
| C (`'bulk'`) | | | | ✅ 0 or ≤ 1e-17 ** |

\* Except the large-scale snowfall of the isotope sets, 2.8e-6 to 8.3e-6: the model's snowfall
in `twpice` is exactly 0, the sets carry ≤ 1.3e-14 m s-1 (1e-6 mm/day, already in the `final_`
and step 2b runs), and the largest error is at 1.5e-16 m s-1. \*\* Except the H2O `LWSNOW` store
(1.4e-5, test C 3.3e-6), which never holds more than 4e-28 mm in August.

Normal runs (`'zero'` tags) of the same build against the `final_<case>` runs before these two
fixes:

| Check | `twpice` | SGP A | `MOSAiC-AMPS` |
|---|---|---|---|
| Model fields | ✅ 141 of 141 identical | ✅ 141 of 141 identical | ✅ 147 of 147 identical |
| H2O bulk fields | ✅ 19 of 19 identical | ✅ 19 of 19 identical | ✅ 19 of 19 identical |
| Vapour δD change, mean / max | 0.15 / 16.8 ‰ (563 hPa) | 0.22 / 19.3 ‰ (92 hPa) | 0 |
| Vapour δ¹⁸O change, max | 11.0 ‰ | 3.4 ‰ | 0 |
| Total rain δ change (convective, microphysics) | HDO +0.12, −0.21 ‰; H218O ≤ 0.02 ‰ | HDO +0.96, +0.10 ‰; H218O ≤ 0.14 ‰ | (no rain) |

So tags follow their bulk set at any fraction, through every scheme and surface; the isotope bulk
sets change only where convective rain exchanges with the vapour.

Open points from these tests:

- **Ratio limiter in convection.** The range is that of the column before the scheme. While the
  column has one ratio (δ = 0 at the start of a run, or the SCM forcing at δ = 0), the range is a
  single value and the limiter undoes the fractionation convection made (seen in the stage
  check: every level reset to ratio 1 in the first convection steps of SGP A). To measure how
  often and how much it acts, then decide.
- Thompson rain: at two levels, with rain of 1e-9 to 1e-7 kg/kg, tag and bulk differ by up to
  7e-5 of the local value on entry to the microphysics (SGP A, f = 0.7). Not visible in any output
  field; not traced.

### Fix: land snow on coastal grid points (2026-12-11)

Found in the science runs of the 14 March 2023 nor'easter (`flux_sout_2023031400`, Southold,
land fraction 0.6): the H2O bulk soil water rose above the model's (4.4 mm after 48 h, top two
layers, growing while it rained); `flux_voor_2023031400` (land fraction 1) was exact. A temporary
check in `noahmpdrv` (removed) showed the model's land snow at the start of each step was 0.600 of
its value at the end of the step before, while the tracer snow was unchanged: on a fractional grid
`GFS_surface_composites_post` sets `weasd = landfrac × weasd_lnd` (+ snow on ice) and
`GFS_surface_composites_pre` takes it back as `weasd_lnd`. The model loses that snow (model
behaviour, not changed); the extra tracer snow melted into the soil. Fix: the tracer snow pack
follows in `GFS_surface_composites_post` (§6.1). `.meta` change: cmake.

| Check (2026-12-11) | Result |
|---|---|
| `flux_sout_2023031400`: model fields vs before the fix | ✅ 147 of 147 identical |
| `flux_sout_2023031400`: H2O bulk land stores − model | ✅ snow 6e-8 mm (was 0.13), soil 8e-6 mm (was 3.5), canopy 2e-6, aquifer 0 |
| `flux_voor_2023031400` (land fraction 1) | ✅ model identical; land stores unchanged |
| Test D, f = 0.7, `flux_sout_2023031400` | ✅ ≤ 6.5e-8 in every field, land stores and fluxes included |

Seen at the same time (model setup, not tracers): Noah-MP starts these casegen cases with its
default aquifer (`wa` = 4900 mm), which then feeds the soil 30–160 mm in 48 h
(`flux_clar_2022081500` 160 mm). The soil water δ there is mostly aquifer water (at the initial
land δ).


### Surface isotope fluxes in iCESM's flux form (2026-12-15; built and tested 2026-12-16)

Why: the gabls3_noahmp analysis (2026-12-15) showed night soil evaporation at δD −972…−1000 ‰
(hours 8–11, h ≈ 0.93–0.99), then a jump to −121 ‰ where h ≥ 0.98. Both come from the ratio form
of Craig-Gordon in `wtr_alpha_cg`, R_E = (1−k)(R_s/α − h R_v)/(1−h): the 1/(1−h) blows up near
saturation, so it is clamped to [0, 2] and replaced by 1/α above h = 0.98. iCESM does not use this
form. It writes the isotope flux as a conductance times a vapour difference, which has no
singularity, needs no clamp, and can have either sign:

- Ocean, iCESM1.2 `models/csm_share/shr/water_isotopes.F90`, `wiso_flxoce` (also
  `SourceMods/src.drv_debugwiso/water_isotopes.F90` l.526–636 of the local iCESM1.3 copy):
  `delq = wtbot − ssq·Roce/alpha; qflx = tau·alpkn·re·delq/ustar`, i.e.
  F_i = (ρ C_E U)(1 − k)(q_s R_ocean/α_l(T_s) − q_i). The Schmidt (1999) ratio form is
  commented out there.
- Bare soil, iCESM1.2 `models/lnd/clm/src/clm4_0/biogeophys/BareGroundFluxesMod.F90`:
  `wtr_qflx_evap_soi = wtr_raiw·(RSoilWater·qg/alpeq − forc_wtr_q)` (fsoieq = 1),
  `wtr_raiw = ρ/(alpk·raw)` (× `soilbeta`), `alpk = wiso_alpkin_m78(isp, 0.67)` = (1/difrm)^0.67;
  alpeq = α_l(T_grnd) for evaporation above 0 °C and for dew, alpeq = 1 and no kinetic factor
  for evaporation at or below 0 °C. (The local iCESM1.3 copy uses an MJ79 fit for alpk instead;
  we follow iCESM1.2, the version linked by the user, which matches our exponent 0.67.)
- Ground under the canopy, iCESM1.2 `CanopyFluxesMod.F90` (ground component) with the canopy
  vapour from `HydrologyTracerCanopy` (local `SourceMods/src.clm/HydrologyTracer.F90`): the same
  flux form into the canopy air, with the canopy-air ratio from its steady state.

**Ocean (`GFS_surface_composites_post`).** For each isotope bulk set:
F_i = (`chh_wat`/ρ) · `wiso_kmol` · (`qss_wat`·R_ocean/α_l(`tsfc_wat`) − q_i) + spray part, with
ρ = `prsl1`/(R_d T₁ (1 + 0.608 q₀)), q₀ = max(q₁, 1e-8) (both exactly as in `sfc_nst`), q_i the
set's lowest-layer vapour. `chh_wat`/ρ·(`qss_wat` − q₀) is NSST's diffusive evaporation
(`sfc_nst.f90` l.327–336, 628), so for water (R = α = 1 − k = 1) the formula gives it exactly.
Any sign: dew over water uses the same formula (iCESM). The kinetic factor, ocean ratio and
α are those of step 13.

**Sea spray (assumption).** NSST adds a spray term to `evap` (`sfc_nst.f90` l.641–659,
`lseaspray = .true.` in this suite). Its size is the rest, `evap_wat − chh_wat/ρ·(qss_wat − q₀)`
(0 without spray). It is given the ocean ratio without fractionation, as if the drops evaporate
completely. This is the hypothesis of Thurnherr et al. (2020, ACP 20, 5811), not a measured
result (they call it difficult to measure and still an open question); iCESM has no spray.
A negative rest (air supersaturated over the drops, rare) takes vapour at the bulk set's own
ratio. Rough size from NSST's constants: < 2 % of the open-water evaporation below 10 m s⁻¹,
about 10 % at 15 m s⁻¹, as large as the diffusive part at 20–25 m s⁻¹.

**Land (Noah-MP).** Noah-MP's ground evaporation is `fgev = fveg·evg + (1 − fveg)·evb`
(`module_sf_noahmplsm.F90`, `energy`), with `evg = cev·(estg·rhsur − eah)` into the canopy air
(`vege_flux`) and `evb = cev·(estg·rhsur − eair)` into the forcing air (`bare_flux`); only the sum
reached the driver. Noah-MP now passes out (no calculation changed) each part's conductance,
the canopy-air conductance, the ground vapour pressure that gives `evg` / `evb` exactly (the
Newton update of `tg` makes them differ slightly from `estg·rhsur`) and `eair`. The isotope ratio
of the ground evaporation, for the species' bulk set, is then

  R_E = [fveg·G_g·k·(e_gv R_s/α − eah R_c) + (1 − fveg)·G_b·k·(e_gb R_s/α − eair R_a)] / (same with R = α = k = 1)

(without vegetation: the bare part alone, weight 1, as `fgev = evb`). R_s: top soil layer of the
bulk set; R_a: lowest-layer vapour; α = α_l and k = difrm^0.67 above 0 °C and for dew, 1 and 1
for evaporation at or below 0 °C (each part at its own ground temperature, `tgv` / `tgb`). R_c, the
canopy air, from its steady state:
fveg·G_a·(x − eair R_a) = E_can R_can + E_tr R_tr + fveg·G_g·k·(e_gv R_s/α − x), and R_c = x / x_water
(as iCLM's `RCanopyVaporSteady = numer/denom`), with R_can the canopy store (dew ratio when
E_can < 0) and R_tr the root-zone soil water weighted as the transpiration takes it.
`a_soil = R_E/R_s` replaces `wtr_alpha_cg` in `wtr_lnd_step`; dew on soil without snow: the bulk set
at R_E, a tag at R_E × its share of the bulk set's vapour. Frost on snow, leaves and transpiration
are unchanged. Where Noah-MP and iCLM differ: Noah-MP has no litter layer (iCLM: no kinetic
effect through it, so nothing is lost) and a soil surface resistance `rsurf` inside the
conductance (iCLM: `soilbeta`); the kinetic factor is applied to the whole conductance in both.
iCLM's leaf-water model (steady-state Craig-Gordon in the leaves) is not added: transpiration
stays at the root-zone ratio, which is what iCLM forces as its steady state
(`wtr_qflx_tran_veg = RXylemWater·qflx_tran_veg`).

**Tags.** As the H2O tags (`satmedmfvdifq`) and iCESM's tags: the net flux of the species' bulk
set × `wtr_tag_frac` where it is upward, × the tag's share of the bulk set's vapour where it is
downward. A tag that is f × its bulk set stays so (tests C and D).

Rules checked against both READMEs: H2O sets (bulk and tags) do not use any of the changed code,
so the H2O bulk set still equals the model water and tests A–D keep their meaning; tagging off:
nothing new runs (Noah-MP's extra outputs are computed but not used); the model is unchanged
(Noah-MP's new outputs are copies or ratios of its own values after they are computed).
Prescribed-flux cases (`_ps` suite) do not run either routine: unchanged.

Note on δ of the soil flux: with h → 1 the net water flux goes to 0 while the isotope flux stays
finite (unit check, HDO, soil −50 ‰, vapour −150 ‰, 290 K: δ of the flux −120 ‰ at h = 0.5,
+279 ‰ at 0.95, +2049 ‰ at 0.99, −1271 ‰ at 1.02; the old ratio form gave −128 ‰ from h = 0.98 on).
The land step moves the isotope flux itself (`a_soil × R_s × seva` = F_i), so the stores stay
smooth. Canopy-air check (same values, G_a = 1e-4, G_g = 2e-5, fveg 0.6): canopy vapour −146 ‰,
between the air (−150 ‰) and the transpiration (−50 ‰), as expected for a well-ventilated canopy.

Removed from use: `wtr_alpha_cg` (kept in `water_tracers_utils.F90`, no caller now), its
h ≥ 0.98 switch and [0, 2] clamp.

Tests to run (no `.meta` change: `make` only). Baselines copied to `scm/run/pre1215_<case>_…`
(outputs of the code before this change):

| # | Test | Run | Pass if |
|---|---|---|---|
| 1 | Build | `make` | builds |
| 2 | Land, vegetated + bare | `gabls3_noahmp` | model fields identical to `pre1215`; H2O bulk = model; land stores of the H2O bulk set = model; isotopes finite, 0 ≤ tag ≤ bulk; the isotope soil flux (`LESOIL_HDO`) continuous through the night (no jump at h = 0.98, no clamp to 0). Its δ may be very large or negative where the net water flux is near 0: the isotope exchange flux stays finite there (a property of the flux form, also in iCESM), so judge the flux and the soil-water δ, not the δ of a near-zero flux |
| 3 | Land, summer | `flux_clar_2022081500` | as 2 |
| 4 | Land, winter (frozen ground, snow, frost) | `flux_clar_2023011500` | as 2 (model fields vs `testC_flux_clar_2023011500_…`) |
| 5 | Ocean | `twpice` | model fields identical; H2O sets identical; isotope flux close to `pre1215` (same formula without the clamp; spray small at these winds) |
| 6 | Coast, storm (land 0.6, ocean, wind, spray) | `flux_sout_2023031400` | as 2 and 5; spray share of `evap_wat` reported |
| 7 | Sea ice | `MOSAiC-AMPS` | everything identical to `pre1215` (all sea ice: open-water code not used) |
| 8 | Prescribed fluxes | `arm_sgp_summer_1997_A` | everything identical to `pre1215` |
| 9 | Test D, f = 0.7 | `flux_sout_2023031400` with `input_wtrD07.nml` | every tag field = 0.7 × its bulk field (air, land stores and fluxes) |

**Results (built and run by the user 2026-12-16; checked with `notes/check_1215.py`; logs
`f1215_*.log` in the scm_logs folder). All 9 pass.**

| # | Result |
|---|---|
| 1 | built; all 8 runs status 0 |
| 2 | `gabls3_noahmp`: model fields 147/147 identical; H2O bulk = model (qv 0, land stores 0); H2O tracer fields 44/44 identical to `pre1215`; isotopes finite, no negative land stores. Soil layer 1 δD −50 → −34.6 ‰ (was −39.4), smooth. Soil-flux δD time mean −248 ‰ (was −195), δ18O −43.4 (was −40.8). Flux δD beyond ±1000 ‰ at 5 of 21 times, all where the water flux is ≤ 2e-6 kg m-2 s-1 (together 1 % of the soil evaporation); the most negative is −287 000 ‰ (a near-zero net flux, as expected). Dew δD +1700 to +4100 ‰ (net dew 0.4–0.9 mg m-2 s-1, an isotope exchange flux larger than the net flux near saturation) |
| 3 | `flux_clar_2022081500`: as 2 (147/147, 44/44). Soil layer 1 δD end +8.8 ‰ (was +7.6). Soil-flux δD time mean −182 ‰ (was −155); beyond ±1000 ‰ at 8 times, ≤ 0.65 % of the soil evaporation. Dew δD mostly +2800 to +8400 ‰ at net dew 0.1–1 mg m-2 s-1 |
| 4 | `flux_clar_2023011500` vs `testC_…`: model fields 147/147 identical; H2O bulk = model. (The H2O tag fields differ from `testC_…` only because that run used the tag = bulk namelist.) Soil-flux δD median −83.0 ‰ (−83.2), no value beyond ±1000 ‰: frozen ground, α = k = 1 |
| 5 | `twpice`: model fields 141/141 identical; H2O sets 44/44 identical; flux δD median −98.4 ‰ (was −98.6), 5–95 % −174.6 to −69.8 (was −174.7 to −69.8) |
| 6 | `flux_sout_2023031400`: as 2 and 5 (147/147, 44/44). Flux δD median −113.7 ‰ (was −131.6); soil layer 1 δD end +9.6 ‰ (was +7.1); dew δD +25 to +33 ‰. The `qr` isotope minimum of −2e-10 is the same as in `pre1215`. The spray share of `evap_wat` was not reported: it is not an output field |
| 7 | `MOSAiC-AMPS`: all model, H2O and 88/88 isotope fields identical to `pre1215` |
| 8 | `arm_sgp_summer_1997_A`: all model, H2O and 88/88 isotope fields identical to `pre1215` |
| 9 | Test D: worst max\|tag − 0.7 bulk\|/max\|bulk\| = 1.0e-6 (`qr_HDO_COL`, the same as `pre1215`); the land stores ≤ 6e-8 |

The "tags > bulk" flags of the check script (`ql_*_COL` in gabls3, `LWSNOW_*_COL` in flux_clar
August, `qr_HDO_COL` in flux_sout) are in `pre1215` too: round-off where the bulk is ~ −1e-27.
The check script now skips points with |bulk| < 1e-18 (iCESM `wtrc_qmin`,
`water_tracer_vars.F90`) and has a new check: water of a set left where the H2O bulk set is
< 1e-18.

### Water left in the isotope sets where the model has none (2026-12-16; built and tested 2026-12-16)

The new check found isotope and tag water where the model's water is 0, in every case and in
`pre1215` too (older than the change above): cloud water up to 1.7e-6 kg/kg (SGP A, one step,
levels 1–21; `twpice` 80 points), rain −7e-10 to +1e-11 (`flux_sout`, SGP A, `twpice`).
iCESM's rule is that a set follows the water to 0 (`wtrc_ratio`: below `wtrc_qmin` the ratio is
not taken from the near-zero water). Found with temporary checks (removed) at the entry of the
PBL scheme, after its borrowing, and at the entry and exit of the Thompson microphysics:

1. **PBL borrowing** (`satmedmfvdifq.F`, all cloud-water leftovers). The solver can leave the
   model's cloud water slightly negative while a set's cloud water is positive (or negative by a
   different amount: it holds the set's own ratio). The model fills its negative cloud water from
   vapour; the tracer code moved the model's amount at the vapour ratio, so the set kept its own
   value plus that difference (e.g. step 280 of SGP A: model −6.5e-9 → 0, HDO +2.8e-9 → +9.3e-9,
   growing to +1.7e-6 at level 21). No leftover rain came from here.
   **Fix:** the model's two borrowings are repeated on each set's own water. Where the model's
   negative cloud water (rain) is set to 0, the set's cloud water (rain) goes into its vapour;
   where the model's vapour is used up instead, the set's vapour goes into its cloud water
   (rain). No fractionation (a numerical fix, as before); each set keeps its mass; for the H2O
   bulk set it is the model's own arithmetic. New local `wqr0` (model rain before the
   borrowing); `wdql`, `wdqr` and the two `wtr_transfer` calls are gone.
2. **Thompson microphysics, final step** (`module_mp_thompson.F90`, all rain leftovers: not
   present at the entry, present at the exit; all sets but the H2O bulk set, tags too). The
   model sets rain, snow and graupel ≤ `R1` to exactly 0. The tracer step (`wtr_net`) moves the
   set's water out with `wtr_transfer`, which does nothing where the set's water is ≤ 0 or the
   model's was ≤ 0 before the step, so rounding left from the earlier steps of the scheme stays.
   **Fix:** after `wtr_net`, in a condensate store the model leaves at exactly 0, the set's water
   still in it (either sign) joins the set's vapour, no fractionation. Linear, so test D holds.

Tracer code only; no model value changes.

| File | Change |
|---|---|
| `physics/PBL/SATMEDMF/satmedmfvdifq.F` | the borrowing move as above |
| `physics/MP/Thompson/module_mp_thompson.F90` | the leftover move after the final `wtr_net` |

Tests to run: the 8 runs of the table above, against `pre1215_*`. Pass if: model fields
identical; H2O bulk = model; test D ≤ 1e-6; "isotope left where H2O ~0": none.

Results (2026-12-16, `f1216_*` logs, `notes/check_1215.py` against `pre1215_*`; `flux_clar_2023011500`
against `testC_…`): all 8 runs status 0; model fields identical in all; H2O bulk = model as
before (round-off; MOSAiC `LWSNOW`: bookkeeping, fixed below); tags < 0
and tags > bulk: none; **"isotope left where H2O ~0": none in all 8** (was cloud water up to
1.7e-6 and rain to −7e-10); test D (f = 0.7) worst 6.5e-8 (was 1e-6). The surface and soil
δ statistics are those of the flux form above (the baseline is older than it).
Note: these runs still had the removed Thompson diagnostic compiled in (the restored
`mp_thompson.F90` kept its old date, so `make` skipped it); it only wrote a text file and
changed no value. The file has been touched so the next `make` rebuilds it.

### Land stores only where there is land (2026-12-16; built and tested 2026-12-16)

MOSAiC (all sea ice) showed `LWSNOW_H2O` 200 mm against the model's `LWSNOW` 43 mm. A
bookkeeping error, not physics: `wtr_host_land_init` filled the sets' land stores from the
model's `weasd` in every column, and the output wrote `weasd` as the model's `LWSNOW` in every
column. Over sea ice `weasd` is the snow on the ice; Noah-MP does not run there, so the set's
store never changed while the model's snow did.
**Fix** (`scm/src/scm_water_tracers.F90`, `lnd_stores`): the model's land stores are 0 in a
column with no land, by the model's own rule for `dry(i)` in `GFS_surface_composites_pre`
(`landfrac` > 0 with `frac_grid`, else `slmsk` = 1). Used by both the set-up and the output, so
over sea ice the sets' and the model's land stores are both 0. Host code only; no model value
and no `.meta` change (`make` only).
Not done (kept for the 3D UFS model): an isotope store for the snow and ice on sea ice, after
CICE's `ice_isotope.F90` (`update_isotope`); until then sea-ice sublimation keeps the ocean
ratio (stand-in, documented).

Tests to run: MOSAiC-AMPS (expect `LWSNOW` = `LWSNOW_H2O` = 0; all else as `f1216`), and
gabls3_noahmp, flux_clar_2022081500 (land: expect identical to `f1216`).

Results (`f1216b_*` logs, check against `pre1215_*`): all 3 status 0. MOSAiC: land stores of
the H2O set = model (`LWSNOW` 0 = 0; was 160 mm apart); the only model output fields that
changed are the four land-store diagnostics, now 0 (before: `weasd`, the soil default and
the fill value ~1e21 for canopy and aquifer, none of them Noah-MP water); everything else as
`f1216`, "isotope left": none. gabls3 and flux_clar_2022081500: model fields identical, all
checks as `f1216`. The rebuilt executable no longer has the Thompson diagnostic.

### Wider tests, and negative isotope water clipped to 0 (2026-12-17; built and tested 2026-12-17)

13 more runs (`f1217_*` logs), all status 0: test D with f = 0.3 (new
`input_wtrD03.nml`) on gabls3_noahmp, flux_clar_2022081500, twpice, MOSAiC-AMPS (worst
2.6e-8; the 6e-6 of `LWSNOW_H2O_COL` in clar is against a store of 4e-28 mm, no snow); land
sites flux_chaz_2023011500, flux_voor/redf/wars/onta_2023031400, flux_stat_2026112500 against
their older outputs (copied to `pre1217_*`; model fields identical); MOSAiC-SS, COMBLE,
atomic_Jan16T22Jan18T06 (no baseline). H2O bulk = model in all; "isotope left": none in all.
Flux δD −18 to −141 ‰; voor +36 ‰ (canopy evaporation of rain formed from vapour that starts
at δ = 0, the known limit). Check script: skips the baseline statistics of outputs without
isotope fields.

**Found:** HDO and H218O vapour below 0 where the model and H2O are at Thompson's floor
(1e-10) in wars, onta, stat, voor (HDO down to −4.8e-5, H218O −4.6e-6; stat 310 points).
Traced with temporary prints (removed) through forcing, PBL and Thompson in flux_wars, step
114, level 1: the case forcing takes 6.6e-5 kg/kg more vapour than the level holds (these
four cases dry the lowest ~15 levels to 0 for hours, every 10-min step; a case-generation
problem); the model vapour goes into debt, the isotopes with it at δ ≈ 0; surface evaporation
(δD ≈ −49 ‰) repays most of it with lighter water; Thompson then creates water to lift the
model to 1e-10 and gives the isotopes the same amount at the column ratio, so each isotope
keeps the rest of its debt. Every step conserves mass; H2O is exact.
**Fix** (`scm/src/scm_water_tracers.F90`, `wtr_host_clip`): after the physics, negative
water of the isotope bulk sets (all phases) is set to 0, before the tags are clipped to
[0, bulk]: iCESM's rule, `qneg3` with qmin = 0 for every water tracer
(iCESM1.3 `physpkg.F90` l.1919–1926, after `wtrc_mass_fixer`; iCESM states that this
does not conserve mass). Not taken: iCESM's cap at 1.5 × the H2O tracer (never reached in our runs) and
`wtrc_mass_fixer` (our H2O set already equals the model). Host code only, `make` only.

Tests to run: flux_wars, flux_onta, flux_stat, flux_voor (expect no isotope < 0; model
fields identical), and gabls3_noahmp, twpice, flux_clar_2022081500 (expect identical to the
`f1217`/`f1216b` runs: the clip never acts there).

Results (`f1217c_*` logs, check against `pre1217_*`): all 7 status 0; model fields identical
in all; H2O bulk = model; tags < 0, tags > bulk, "isotope left": none in all. wars, onta, stat,
voor: no isotope value < 0 anywhere (was down to −4.8e-5). gabls3: identical. twpice and
clar: the clip acts only on round-off, negative isotope condensate of 1e-20 to 1e-26 → 0
(twpice's land-store fields differ only because its baseline is older than the land-store
fix: fill values then, 0 now). The executable has no diagnostic left.


---

## 8. Next steps

1. **Phase 2, next steps**: steps 12 (Noah-MP) and 13 (ocean Craig-Gordon with `wiso_kmol`, sea
   ice) are built, tested and merged with NCAR `main` (2026-12-10, §7); step 2b (kinetic effect
   for ice, convective liquid/ice split) and steps 2c and 2d (rain–vapour exchange, kinetic
   effect of rain evaporation) are built and tested.
   (The known limit of step 7b, tracer vapour fixed after the PBL borrowing instead of before,
   is closed by the fix of 2026-11-25.) Tests C and D pass at f = 0.3, 0.5, 0.7 and 0.9 on ocean,
   land, prescribed-flux land and sea ice (2026-12-10, §7). Next: the convective ratio limiter
   (§7, open points).
2. Then the other schemes, one at a time, one commit each. After each scheme, the bulk set must
   still equal the model water, and in test mode (test C) every tag must still equal the bulk set.
3. **Phase 4, isotopes**: the places below are correct for water and tags (α = 1) but need a
   change or a check before isotopes (α ≠ 1) are switched on.
4. **3D UFS, regional tags** (`COL` replaced by regions such as `ATL`, `AMZ`, `SIO`): rules
   decided 2026-12-04:
   - **Complete partition.** The host always adds one `REST` tag: all surface evaporation outside
     the user's regions (and outside every region over land and sea ice). Then at every point,
     level and phase, Σ regions + `REST` + the initial water = bulk set. With tags starting at
     zero (`wtr_init_tags = 'zero'`), the initial water is bulk − Σ tags and must only fall
     over time; with `'bulk'`, `REST` starts as the bulk set and Σ tags = bulk exactly. This
     is the test: it must hold to rounding for H2O and for each isotope species.
   - **Ocean and land tags from their own fluxes.** In iCESM (`atm_import_export.F90`, VR
     SourceMods) an ocean tag takes `(1 − landfrac) × evap` and a land tag `landfrac × evap`,
     where `evap` is the merged grid-box flux, so a coastal box is split by area, not by flux.
     In UFS the surface composites keep the land, open-water and sea-ice fluxes apart, so a
     land region takes `landfrac × evap_land` (Noah-MP, as `wtr_evap_lnd` now) and an ocean
     region `(fraction of open water) × evap_wat` (+ the sea-ice part, if the region counts it).
   - **Isotope tags per region.** Every region also gets isotope sets (`HDO_ATL`, `H218O_ATL`),
     at the isotope flux of the species' bulk set (land: Noah-MP stores; ocean: Craig-Gordon,
     still to add). In iCESM only the H2O tags have regions.
   - **Dew and frost** go into every tag at the tag's own vapour ratio (as now, and as iCESM).
   - **Restarts** must hold the tracer land stores (`wtr_lnd`) and `wtr_prcp_prv`.
   - **Regions from the namelist**, not hard-coded as in iCESM (where each tag is an `if` on its
     index `j` with fixed lat/lon numbers): per tag one or more lat/lon boxes (a tag is the union
     of its boxes; a box may cross 0° longitude) and a surface type (`ocean`, `land`, `all`).
     Planned form, to be fixed in the 3D step:
     `wtr_tag_names = 'ATL', 'AMZ'`, `wtr_tag_surface = 'ocean', 'land'`,
     `wtr_tag_box = 'ATL', -10., 10., 300., 340.,  'AMZ', -12., 12., 290., 330.`
     (tag, lat min, lat max, lon min, lon max). A gridded mask file is an option for coasts.

### Isotope hooks still to add (Phase 4)

Every true move of water between two stores is a helper call (`wtr_transfer`, `wtr_exchange`)
with an α hook, and `wtr_alpha` only has to be filled in. The places in this table are written
by hand, or follow a rule that is only right for α = 1:

| Where | Now | For isotopes |
|---|---|---|
| Deep and shallow convection: detrained cloud water split into ice and liquid with the model's fraction `tem1` | Same ratio for both phases (non-fractionating) | If freezing gets an α, make the split a `wtr_transfer` from liquid to ice with an α hook (`wtr_proc_freeze`, new) |
| Deep and shallow convection: updraft condensate `wrt` | One `wtr_transfer` per level with `wtr_alpha_mixed`: liquid and ice α (with the kinetic effect) weighted by the scheme's own ice fraction (step 2b) | Done. The downdraft condensation (`samfdeepcnv`, supersaturated downdraft) still uses the liquid α |
| Deep and shallow convection: rain `pwo × wrt` and detrained cloud water `dellal × wrt` | Both take the condensate ratio of the level | Unchanged, as long as there is no fractionation between rain and cloud water in the updraft |
| Convection interface values `ctro` and PBL parcel scaling `wqt × wqm1/wqm0` | Rebuild values from the model, not moves of water | Unchanged |
| Water the model creates (no ratio to follow): convection `ctro` where the model vapour is ≤ 1e-7 (fix of 2026-11-24), water taken from an updraft parcel that holds ≤ 0, Thompson floors (`wrv`), forcing overdraw | Column vapour ratio of the set over levels with vapour > 0 (`wtr_col_ratio`; fix after step 11); isotope bulk sets over levels with vapour > 1e-7 and reset with the model at Thompson's negative-vapour reset (fix of 2026-11-23) | Column ratio: for an isotope set that is its mean isotope ratio. Open: `wrv` inside the Thompson column routine still uses q > 0 for isotope bulk sets |
| Photochemistry: loss `tracer × f` | Same as `wtr_transfer` of `(1 − f) × q`, no α | Methane oxidation and the photolysis loss fractionate: give the source `S` of an isotope set its own isotope ratio, and the loss an α hook (`wtr_transfer` call) |
| `wtr_transfer` not capped (step 11) | Where the model drives a store negative, the tracer follows at the same ratio | Decided in step 2a: α is applied only when part of a store moves (f < 1); a store emptied or overdrawn moves at the source ratio without α |
| Thompson: all exchanges other than vapour–ice/snow/graupel (`wtr_net`) | One net, non-fractionating change per level | Rain evaporation has its own call with the kinetic effect (step 2d) and rain exchanges with the vapour after it (step 2c) |
| Surface evaporation and dew/frost (PBL) | α hook at dew/frost; land: from the Noah-MP tracer stores (step 12; soil evaporation in iCLM's flux form since 2026-12-15); ocean: iCESM's flux form, sea spray at the ocean ratio (assumption), sea ice: ocean ratio (step 13, 2026-12-15) | Prescribed-flux cases (`_ps` suite): still δ = 0 |
