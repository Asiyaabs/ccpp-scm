# Water tracers: user guide

This guide explains the namelist options of the water tracers: what each one means, what it
does, and what to set for common runs and for the tests.

- What the tracers are, output fields and developer notes: [`README_water_tracers.md`](README_water_tracers.md)
- Changes and test results: [`README_water_tracers_changes.md`](README_water_tracers_changes.md)

## Contents

1. [Where to set the options](#1-where-to-set-the-options)
2. [All options at a glance](#2-all-options-at-a-glance)
3. [What each option does](#3-what-each-option-does)
4. [Settings for common runs](#4-settings-for-common-runs)
5. [Settings for the tests](#5-settings-for-the-tests)
6. [Model settings the tracers need](#6-model-settings-the-tracers-need)
7. [How to run and check that it worked](#7-how-to-run-and-check-that-it-worked)
8. [Error messages](#8-error-messages)
9. [Limits to know about](#9-limits-to-know-about)

## 1. Where to set the options

All options are in one group, `&water_tracer_nml`, in the **physics namelist**:

| Case | File in `ccpp/physics_namelists/` |
|---|---|
| Most cases | `input_GFS_v17_p8_ugwpv1.nml` |
| Cases with prescribed surface fluxes (e.g. `arm_sgp_summer_1997_A`, LASSO) | `input_GFS_v17_p8_ugwpv1_ps.nml`, used automatically |

- Changing an option needs **no rebuild**. Edit the file and run again.
- If the group is missing, tracers are off.
- The two files above already contain the group, with **tracers on** (H2O, HDO and H218O, one
  tag). Set `tagging = .false.` to turn them off. The "default" values below are what you get
  when an option is left out of the group.
- To keep several setups, copy the file, change the copy, and choose it with `-n`:
  `python run_scm.py -c twpice -s SCM_GFS_v17_p8_ugwpv1 -n my_setup.nml`.
  For prescribed-flux cases, also make `my_setup_ps.nml`.

## 2. All options at a glance

| Option | Default | Allowed values | In short |
|---|---|---|---|
| `tagging` | `.false.` | `.true.`, `.false.` | Turns all water tracers on or off |
| `wtr_species` | `'H2O'` | `'H2O'`, `'HDO'`, `'H218O'` | Which kinds of water to follow |
| `wtr_tag_names` | `'COL'` | up to 10 names, 16 characters each | Name of each tag |
| `wtr_tag_source` | `'surface'` | `'surface'` only | Where tagged water comes from |
| `wtr_tag_isotopes` | `.true.` | `.true.`, `.false.` | Also tag the isotopes, or only H2O |
| `wtr_bulk_check` | `.true.` | `.true.`, `.false.` | Carry a full copy of the model water as a check |
| `wtr_init_tags` | `'zero'` | `'zero'`, `'bulk'`, `'fraction'` | How much of the starting water is tagged |
| `wtr_init_frac` | `0.5` | 0 to 1 | The share, for `'fraction'` only |
| `wtr_tag_moisten` | `.false.` | `.true.`, `.false.` | **Tests only.** Tags also get water from the forcing |
| `wtr_lnd_init_dD` | `0.` | above −1000 (‰) | Starting δD of soil water, snow and groundwater |
| `wtr_lnd_init_d18O` | `0.` | above −1000 (‰) | Starting δ¹⁸O of soil water, snow and groundwater |
| `wtr_ocn_dD` | `0.` | above −1000 (‰) | δD of the ocean and sea ice |
| `wtr_ocn_d18O` | `0.` | above −1000 (‰) | δ¹⁸O of the ocean and sea ice |

Text values must be written exactly as shown, including upper and lower case.

## 3. What each option does

### `tagging`
The main switch. With `.false.`, no tracers are added and all other options are ignored. With
`.true.`, the tracers are added to the run and to `output.nc`. The model's own results do not
change either way.

### `wtr_species`
The kinds of water to follow:

| Value | Water | Use it for |
|---|---|---|
| `'H2O'` | ordinary water | where water comes from (tagging) |
| `'HDO'` | water with one deuterium atom | δD |
| `'H218O'` | water with oxygen-18 | δ¹⁸O; together with HDO, d-excess |

List `'H2O'` whenever you use isotopes: δ is the isotope compared with H2O.
Isotopes are stored relative to the VSMOW standard, so
δD = 1000 × (`qv_HDO` / `qv_H2O` − 1), in ‰.

### `wtr_tag_names`
One name per tag. The name appears in the output: tag `COL` gives `qv_H2O_COL`,
`QFLX_H2O_COL` and so on. Use letters, numbers and underscores.
In a single column all tags have the same source, so several tags give the same answer.
One tag is enough for the SCM.

### `wtr_tag_source`
Where the tagged water enters. Only `'surface'` exists now: water that evaporates from the surface
under the column during the run is tagged. The tag then follows that water through vapour, cloud,
rain and snow, and back into the land if the case uses Noah-MP.

### `wtr_tag_isotopes`
- `.true.`: each tag is also followed for each isotope (`HDO_COL`, `H218O_COL`), so you get the
  isotope signal of the tagged water.
- `.false.`: only H2O is tagged. Isotopes are still followed for the total water. Fewer tracers.

It has no effect if `wtr_species` is only `'H2O'`.

### `wtr_bulk_check`
Carries `H2O`, a full copy of the model water moved by the tracer code. It must stay equal to
the model water; a difference means a process is missing or wrong. **Keep it `.true.`**, also
because the δ formula uses `qv_H2O`. With `.false.` the H2O tags are limited by the model
water instead. Isotopes always carry their own full set.

### `wtr_init_tags` and `wtr_init_frac`
How much of the water already present at the start (air, and Noah-MP land) counts as tagged:

| Value | Start of the run | What the tag then means |
|---|---|---|
| `'zero'` | no water is tagged | water that evaporated here since the start (**normal choice**) |
| `'bulk'` | all water is tagged | starting water + water evaporated here |
| `'fraction'` | the share `wtr_init_frac` is tagged | that share of the starting water + water evaporated here |

`wtr_init_frac` is ignored unless `wtr_init_tags = 'fraction'`.

### `wtr_tag_moisten` (tests only)
A case's large-scale forcing can add vapour from outside the column. That water did not evaporate
here, so tags normally do not get it.
With `.true.`, tags do get it, like the full water. The tag then no longer means "evaporated
here", but its correct value is known in advance, which makes it a test
([section 5](#5-settings-for-the-tests)). With `'fraction'`, the forcing **and** the surface
evaporation given to the tags are multiplied by `wtr_init_frac`.
**Keep it `.false.` for science runs.**

### `wtr_lnd_init_dD` and `wtr_lnd_init_d18O`
The isotope values, in ‰, of the water in the land at the start: canopy, snow, soil and
groundwater all get the same value. Rain and evaporation change them during the run. Use values
observed near your site if you have them. The namelist file comes with −50 and −7, which are
example values.
Used only by cases that run Noah-MP over land (`gabls3_noahmp`, `flux_*`), and only for the
isotopes in `wtr_species`.

### `wtr_ocn_dD` and `wtr_ocn_d18O`
The isotope values, in ‰, of the ocean surface. They stay fixed during the run and are also used
for sea ice. 0 means standard ocean water (VSMOW).
They have no effect over land, or in cases with prescribed surface fluxes, where isotopes
evaporate at δ = 0.

## 4. Settings for common runs

**Tracers off**
```fortran
&water_tracer_nml
  tagging = .false.
/
```

**How much of the rain evaporated here?** (12 tracers)
```fortran
&water_tracer_nml
  tagging       = .true.
  wtr_species   = 'H2O'
  wtr_tag_names = 'COL'
  wtr_init_tags = 'zero'
/
```
Tagged share of the vapour = `qv_H2O_COL` / `qv_H2O`.

**Isotopes over land, with tags** (36 tracers)
```fortran
&water_tracer_nml
  tagging           = .true.
  wtr_species       = 'H2O', 'HDO', 'H218O'
  wtr_tag_names     = 'COL'
  wtr_init_tags     = 'zero'
  wtr_lnd_init_dD   = -50.
  wtr_lnd_init_d18O = -7.
/
```

**Isotopes over the ocean, tagging H2O only** (24 tracers)
```fortran
&water_tracer_nml
  tagging          = .true.
  wtr_species      = 'H2O', 'HDO', 'H218O'
  wtr_tag_names    = 'COL'
  wtr_tag_isotopes = .false.
  wtr_init_tags    = 'zero'
  wtr_ocn_dD       = 0.
  wtr_ocn_d18O     = 0.
/
```

Number of tracers = 6 × number of sets. Each species has one full set, plus one set per tag. The
six are vapour, cloud water, cloud ice, rain, snow and graupel.

## 5. Settings for the tests

Run these after changing the code or updating from NCAR. They check the code; do not use their tag
values for science.

| Test | Namelist file | `tagging` | `wtr_init_tags` | `wtr_init_frac` | `wtr_tag_moisten` |
|---|---|---|---|---|---|
| A: tracers off | `input_wtrOFF.nml` | `.false.` | – | – | – |
| B: normal run | `input_GFS_v17_p8_ugwpv1.nml` | `.true.` | `'zero'` | – | `.false.` |
| C: tag everything | `input_wtrC.nml` | `.true.` | `'bulk'` | – | `.true.` |
| D: tag 30 % | `input_wtrD03.nml` | `.true.` | `'fraction'` | `0.3` | `.true.` |
| D: tag 70 % | `input_wtrD07.nml` | `.true.` | `'fraction'` | `0.7` | `.true.` |

`input_wtrD07_ps.nml` is the 70 % test for prescribed-flux cases. It is used automatically when
you choose `input_wtrD07.nml`. The other test files have no `_ps` version yet.

What each test shows, and when it passes:

| Test | Question | Passes if |
|---|---|---|
| A | Do the tracers leave the model alone? | the model fields are identical in runs A and B. After a code change that should not affect the model, A is also identical to A before the change |
| B | Do the tracers follow every process? | `qv_H2O`, `ql_H2O`, `qi_H2O` equal `qv`, `ql`, `qi`, and precipitation agrees, within output rounding; tags stay between 0 and the full water |
| C | Do tags follow the same path as the full water? | every tag equals its full set, e.g. `qv_H2O_COL` = `qv_H2O` and `qv_HDO_COL` = `qv_HDO` |
| D | Is a tag's share kept by every process? | every tag is 0.3 (or 0.7) × its full set |

C and D allow very small rounding differences (about 1e-6 of the largest value).

Good cases to use: `twpice` (ocean, deep convection), `flux_clar_2022081500` (land, Noah-MP),
`MOSAiC-AMPS` (sea ice, cold clouds) and `arm_sgp_summer_1997_A` (prescribed fluxes).

**Ocean value test.** Run `MOSAiC-AMPS` with `wtr_ocn_dD = -10.` and `wtr_ocn_d18O = -1.`. Where
sea ice sublimates, the surface flux must have exactly these values, and the H2O fields must not
change.

## 6. Model settings the tracers need

The tracers are coded only for the schemes of the suites `SCM_GFS_v17_p8_ugwpv1` and
`SCM_GFS_v17_p8_ugwpv1_ps`. Their namelists already have these settings, so **leave them as they
are**. The code does not stop if you change them, but the tracers will then be wrong.

| Setting | Meaning |
|---|---|
| `imp_physics = 8` | Thompson microphysics |
| `satmedmf = .true.`, `isatmedmf = 1` | TKE-EDMF boundary-layer scheme (`satmedmfvdifq`) |
| `imfdeepcnv = 2`, `imfshalcnv = 2` | SAMF deep and shallow convection |
| `lsm = 2` | Noah-MP land (needed for the land tracers) |
| `mlm = .false.` (default; not in the file) | **Do not turn on.** See below |

**`mlm` is not supported.** `mlm = .true.` selects NCAR's Mixed-Layer Model (`mfscuq_mlm`,
added to NCAR `main` in December 2026), another way to mix the air under low cloud decks that cool
at their top. It moves vapour, cloud water, ice and snow, but has no tracer code. The tracers
would miss that mixing and no longer match the model water. With `mlm = .false.` the original
scheme (`mfscuq`) does this mixing, and the tracers follow it.

## 7. How to run and check that it worked

Load the environment from the top of the repository, then run from `scm/bin`. On a shared
computer, run the model in a batch job, not on the login node.

```bash
source setup_scm.sh          # Derecho; elsewhere load your own SCM modules
cd scm/bin
python run_scm.py -c twpice -s SCM_GFS_v17_p8_ugwpv1 -v
```

With `-v` the log lists the tracers:
```
water tracers: tagging on, 36 tracers added:
```

Then check that:
- `output.nc` has fields such as `qv_H2O` and `qv_H2O_COL`
- `qv_H2O` equals `qv`

**Runs at the same time** need their own run folder (`--run_dir`) **and** must be started from
different folders. `run_scm.py` writes a scratch file, `temp.nml`, where it is started; runs started
together from `scm/bin` overwrite each other's settings. For example, from `scm`:
```bash
mkdir run_A
cd run_A
python ../bin/run_scm.py -c twpice -s SCM_GFS_v17_p8_ugwpv1 -n input_wtrOFF.nml --run_dir $PWD
```

Running a case again in the same folder with the same namelist name replaces its old output.

## 8. Error messages

A wrong option stops the run with a message that starts with `water_tracers_config:`.

| Message contains | What to do |
|---|---|
| `error reading &water_tracer_nml` | Look for a misspelled option, a missing quote, or more than 3 species or 10 tags |
| `unknown species in wtr_species` | Use `'H2O'`, `'HDO'` or `'H218O'`, in capitals |
| `species listed twice`, `tag listed twice` | Remove the repeated name |
| `wtr_species is empty` | List at least one species |
| `wtr_tag_source ... not implemented yet` | Use `'surface'` |
| `wtr_init_tags must be zero, bulk or fraction` | Use one of these three, in lower case |
| `wtr_init_frac must be between 0 and 1` | Correct the value |
| `must be > -1000 permil` | Give δ in ‰, e.g. `-50.` |
| `no tracer set` | Add a tag, or set `wtr_bulk_check = .true.` |

## 9. Limits to know about

- **Absolute δ values are not realistic yet.** The starting vapour and the vapour added by the
  forcing have δ = 0, while real vapour is usually well below 0. Compare runs or processes rather
  than matching δ to observations.
- **Tagged shares depend on run length.** With `'zero'`, tags start empty and need time to build up.
- **Tags mean this column only.** Vapour brought in by the forcing is never tagged in a normal run.
- **Prescribed-flux cases** have no isotope values for surface evaporation (δ = 0).
- **`mlm = .true.`** and other physics suites are not supported ([section 6](#6-model-settings-the-tracers-need)).
