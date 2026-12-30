!> \file scm_water_tracers.F90
!! Water tracers (tagging, later isotopes): the host side of the SCM.
!!
!! Everything here is called only when tagging is on (physics%Model%tagging):
!!  - wtr_host_init:     initial values, once after ccpp_physics_init
!!  - wtr_host_forcing:  large-scale forcing of the vapour tracers, after apply_forcing_DEPHY
!!  - wtr_host_clip:     0 <= tag <= bulk, after the physics of each time step
!!  - wtr_host_land_init: initial tracer water in the Noah-MP land stores, after wtr_host_init
!!  - wtr_host_land_save: tracer precipitation of the step, for Noah-MP in the next step
!!  - wtr_output_init / wtr_output_append: water tracer fields in output.nc
!! The namelist choices are kept in wtr_host_cfg (read in scm_input, add_water_tracers).
module scm_water_tracers

  use scm_kinds,            only: dp
  use water_tracers_config, only: wtr_config_type, wtr_kind_bulk, wtr_kind_tag, wtr_species_h2o
  use water_tracers_land,   only: wtr_lflx_can, wtr_lflx_tran, wtr_lflx_soil, wtr_lflx_snow, wtr_lflx_dew, &
                                  wtr_lflx_runoff, wtr_lflx_prcp
  use water_tracers_utils,  only: wtr_transfer, wtr_col_ratio, wtr_qmin_ratio

  implicit none
  private

  public :: wtr_host_cfg, wtr_host_init, wtr_host_forcing, wtr_host_clip
  public :: wtr_host_land_init, wtr_host_land_save
  public :: wtr_output_init, wtr_output_append

  type(wtr_config_type), save :: wtr_host_cfg  !< namelist choices, set in scm_input

  real(dp), parameter :: tfreeze = 273.15_dp   !< convective rain/snow split, as in GFS_MP_generic_post

contains

  !> Initial values: bulk sets = model water; tags = 0, model water, or a fraction of it
  !! (wtr_init_tags). Called after ccpp_physics_init, so that the model water is the one
  !! the physics starts from.
  subroutine wtr_host_init(scm_state, Model)
    use scm_type_defs, only: scm_state_type
    use GFS_typedefs,  only: GFS_control_type

    type(scm_state_type),   intent(inout) :: scm_state
    type(GFS_control_type), intent(in)    :: Model

    integer  :: s, p, itrc, imod
    real(dp) :: frac

    do s = 1, Model%wtr_nset
      if (Model%wtr_kind(s) == wtr_kind_bulk) then
        frac = 1.0_dp
      else
        select case (trim(wtr_host_cfg%init_tags))
        case ('bulk')
          frac = 1.0_dp
        case ('fraction')
          frac = wtr_host_cfg%init_frac
        case default
          frac = 0.0_dp
        end select
      end if
      do p = 1, Model%wtr_nphase
        itrc = Model%wtr_idx(s,p)
        imod = Model%wtr_model_idx(p)
        if (imod > 0) then
          scm_state%state_tracer(:,:,itrc,:) = frac*scm_state%state_tracer(:,:,imod,:)
        else
          scm_state%state_tracer(:,:,itrc,:) = 0.0_dp
        end if
      end do
    end do
  end subroutine wtr_host_init

  !> Large-scale forcing of the vapour tracers, with the same increment dqv = dt*qv_force_tend
  !! that apply_forcing_DEPHY gave the model vapour:
  !!  - H2O bulk set: + dqv (stays equal to the model vapour)
  !!  - isotope bulk sets: moistening + dqv (advected vapour at delta = 0 for now), drying
  !!    removes vapour at the set's own ratio (no fractionation); where the
  !!    forcing takes more than a level holds, the extra goes at the column ratio (rdef), so a
  !!    level with model vapour near 0 cannot amplify the isotope's own ratio there
  !!  - tags: drying (dqv < 0) removes vapour at the tag ratio; moistening adds nothing,
  !!    because advected vapour did not evaporate in the column.
  !!    Test mode wtr_tag_moisten = .true.: tags get the forcing of their bulk set: + dqv
  !!    (x wtr_init_frac in the fraction test), and isotope tags lose vapour at their own ratio
  !!    when dqv < 0, as the isotope bulk set does.
  subroutine wtr_host_forcing(scm_state, Model)
    use scm_type_defs, only: scm_state_type
    use GFS_typedefs,  only: GFS_control_type

    type(scm_state_type),   intent(inout) :: scm_state
    type(GFS_control_type), intent(in)    :: Model

    integer  :: s, i, k, iv, iwv
    real(dp) :: dqv, qv_old
    real(dp) :: wrc(scm_state%n_cols)
    logical  :: iso_bulk, h2o, tag_test

    iwv = scm_state%water_vapor_index
    do s = 1, Model%wtr_nset
      iv = Model%wtr_idx(s,1)
      h2o      = Model%wtr_species(s) == wtr_species_h2o
      tag_test = Model%wtr_kind(s) == wtr_kind_tag .and. wtr_host_cfg%tag_moisten
      ! isotope bulk sets, and isotope tags in test mode: drying at the own ratio, column ratio beyond
      iso_bulk = .not. h2o .and. (Model%wtr_kind(s) == wtr_kind_bulk .or. tag_test)
      if (iso_bulk) then
        do i = 1, scm_state%n_cols
          wrc(i) = wtr_col_ratio(scm_state%state_tracer(i,:,iwv,1) - scm_state%dt*scm_state%qv_force_tend(i,:), &
                                 scm_state%state_tracer(i,:,iv,1), 1.0_dp, wtr_qmin_ratio)
        end do
      end if
      do k = 1, scm_state%n_levels
        do i = 1, scm_state%n_cols
          dqv = scm_state%dt*scm_state%qv_force_tend(i,k)
          if (Model%wtr_kind(s) == wtr_kind_bulk .and. (h2o .or. dqv >= 0.0_dp)) then
            scm_state%state_tracer(i,k,iv,1) = scm_state%state_tracer(i,k,iv,1) + dqv
          else if (tag_test .and. (h2o .or. dqv >= 0.0_dp)) then
            scm_state%state_tracer(i,k,iv,1) = scm_state%state_tracer(i,k,iv,1) + dqv*Model%wtr_tag_frac
          else if (dqv < 0.0_dp) then
            qv_old = scm_state%state_tracer(i,k,iwv,1) - dqv
            if (iso_bulk) then
              call wtr_transfer(qv_old, scm_state%state_tracer(i,k,iv,1), -dqv, rdef=wrc(i))
            else
              call wtr_transfer(qv_old, scm_state%state_tracer(i,k,iv,1), -dqv)
            end if
          end if
        end do
      end do
    end do
  end subroutine wtr_host_forcing

  !> After the physics, phase by phase:
  !!  - isotope bulk sets: negative water is set to 0, as iCESM's qneg3 with qmin = 0 for
  !!    every water tracer (iCESM1.3 physpkg.F90, tphysbc, after wtrc_mass_fixer; this
  !!    does not conserve the isotope's mass, as the model's own floors do not conserve
  !!    water). Only where the model water itself went negative, e.g. a forcing that takes
  !!    more vapour than a level holds: the debt the isotope keeps after the model's floor
  !!    refills it (2026-12-17)
  !!  - tags: 0 <= tag <= its bulk (the bulk set, or the model water if there is no bulk set)
  !! The H2O bulk set is not clipped: it is the check.
  subroutine wtr_host_clip(scm_state, Model)
    use scm_type_defs, only: scm_state_type
    use GFS_typedefs,  only: GFS_control_type

    type(scm_state_type),   intent(inout) :: scm_state
    type(GFS_control_type), intent(in)    :: Model

    integer :: s, p, itrc, iref

    do s = 1, Model%wtr_nset
      if (Model%wtr_kind(s) /= wtr_kind_bulk .or. Model%wtr_species(s) == wtr_species_h2o) cycle
      do p = 1, Model%wtr_nphase
        itrc = Model%wtr_idx(s,p)
        scm_state%state_tracer(:,:,itrc,1) = max(0.0_dp, scm_state%state_tracer(:,:,itrc,1))
      end do
    end do

    do s = 1, Model%wtr_nset
      if (Model%wtr_kind(s) /= wtr_kind_tag) cycle
      do p = 1, Model%wtr_nphase
        itrc = Model%wtr_idx(s,p)
        if (Model%wtr_bulk(s) > 0) then
          iref = Model%wtr_idx(Model%wtr_bulk(s),p)
        else
          iref = Model%wtr_model_idx(p)
        end if
        if (iref > 0) then
          scm_state%state_tracer(:,:,itrc,1) = max(0.0_dp, min(scm_state%state_tracer(:,:,itrc,1), &
                                                               max(scm_state%state_tracer(:,:,iref,1), 0.0_dp)))
        else
          scm_state%state_tracer(:,:,itrc,1) = 0.0_dp
        end if
      end do
    end do
  end subroutine wtr_host_clip

  !> Model water of the Noah-MP land stores of column i (mm): canopy, snow, soil layers, aquifer
  !! (the stores of water_tracers_land, as in Noah-MP's water balance check). 0 where the column
  !! has no land, by the rule of GFS_surface_composites_pre for dry(i) (landfrac > 0 with
  !! frac_grid, else slmsk = 1): Noah-MP does not run there, and weasd is the snow on sea ice
  !! (2026-12-16)
  subroutine lnd_stores(physics, i, wl)
    use scm_type_defs, only: physics_type
    type(physics_type), intent(in)  :: physics
    integer,            intent(in)  :: i
    real(dp),           intent(out) :: wl(:)
    integer  :: k, km
    real(dp) :: dz
    logical  :: land

    associate (Model => physics%Model, Sfcprop => physics%Sfcprop)
      if (Model%frac_grid) then
        land = Sfcprop%landfrac(i) > 0.0_dp
      else
        land = nint(Sfcprop%slmsk(i)) == 1
      end if
      if (.not. land) then
        wl = 0.0_dp
        return
      end if
      km = Model%lsoil_lsm
      wl(1) = Sfcprop%canliqxy(i) + Sfcprop%canicexy(i)
      wl(2) = Sfcprop%weasd(i)
      do k = 1, km
        if (k == 1) then
          dz = -Model%zs(1)
        else
          dz = Model%zs(k-1) - Model%zs(k)
        end if
        wl(2+k) = Sfcprop%smc(i,k)*dz*1000.0_dp
      end do
      wl(km+3) = Sfcprop%waxy(i)
    end associate
  end subroutine lnd_stores

  !> Initial tracer water in the Noah-MP land stores (Noah-MP only): bulk sets = model land
  !! water x (1 + delta/1000), with delta = wtr_lnd_init_dD / wtr_lnd_init_d18O for isotopes and
  !! 0 for H2O; tags as their atmosphere (wtr_init_tags: 0, the bulk set, or a fraction of it).
  !! Called after wtr_host_init.
  subroutine wtr_host_land_init(physics)
    use scm_type_defs, only: physics_type
    type(physics_type), intent(inout) :: physics

    integer  :: s, i
    real(dp) :: r
    real(dp) :: wl(physics%Model%wtr_nlnd)

    associate (Model => physics%Model, Sfcprop => physics%Sfcprop)
      Sfcprop%wtr_lnd = 0.0_dp
      if (Model%lsm /= Model%lsm_noahmp) return
      do s = 1, Model%wtr_nset
        r = 1.0_dp + wtr_host_cfg%lnd_init_delta(Model%wtr_species(s))/1000.0_dp
        if (Model%wtr_kind(s) /= wtr_kind_bulk) then
          select case (trim(wtr_host_cfg%init_tags))
          case ('bulk')
          case ('fraction')
            r = r*wtr_host_cfg%init_frac
          case default
            r = 0.0_dp
          end select
        end if
        do i = 1, size(Sfcprop%wtr_lnd, 1)
          call lnd_stores(physics, i, wl)
          Sfcprop%wtr_lnd(i,:,s) = r*wl
        end do
      end do
    end associate
  end subroutine wtr_host_land_init

  !> After the physics: tracer precipitation of this step (m), which Noah-MP gets in the next
  !! step (as the model's draincprv, drainncprv)
  subroutine wtr_host_land_save(physics)
    use scm_type_defs, only: physics_type
    type(physics_type), intent(inout) :: physics
    integer :: s

    associate (Model => physics%Model, Sfcprop => physics%Sfcprop, Int => physics%Interstitial(1))
      do s = 1, Model%wtr_nset
        Sfcprop%wtr_prcp_prv(:,s) = Int%wtr_raincd(:,s) + Int%wtr_raincs(:,s) + Int%wtr_rainmp(:,s) + Int%wtr_snowmp(:,s)
      end do
    end associate
  end subroutine wtr_host_land_save

  !> Set name of set s (e.g. H2O, H2O_COL): its vapour tracer name without 'qv_'
  function set_name(Model, s)
    use GFS_typedefs, only: GFS_control_type
    type(GFS_control_type), intent(in) :: Model
    integer,                intent(in) :: s
    character(len=32) :: set_name
    set_name = Model%tracer_names(Model%wtr_idx(s,1))(4:)
  end function set_name

  !> Define the water tracer fields in output.nc:
  !! model precipitation and surface water flux (CAM names), and per water tracer set its
  !! 6 phases and its precipitation and surface flux (iCESM names: r/s convective rain/snow,
  !! R/S large-scale rain/snow). With Noah-MP also the land stores and land fluxes, of the model
  !! and of each set (water_tracers_land).
  subroutine wtr_output_init(ncid, time_inst_id, hor_dim_id, vert_dim_id, vert_dim_soil_id, Model)
    use netcdf,       only: NF90_FLOAT
    use NetCDF_def,   only: NetCDF_def_var
    use GFS_typedefs, only: GFS_control_type

    integer,                intent(in) :: ncid, time_inst_id, hor_dim_id, vert_dim_id, vert_dim_soil_id
    type(GFS_control_type), intent(in) :: Model

    integer           :: dummy_id, s, p
    character(len=32) :: sn

    call NetCDF_def_var(ncid, 'PRECC',  NF90_FLOAT, "convective precipitation rate (deep + shallow)",                  "m s-1",      dummy_id, (/ hor_dim_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'PRECSC', NF90_FLOAT, "convective snow rate (PRECC where tsfc < 273.15 K)",            "m s-1",      dummy_id, (/ hor_dim_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'PRECL',  NF90_FLOAT, "large-scale (microphysics) precipitation rate",                  "m s-1",      dummy_id, (/ hor_dim_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'PRECSL', NF90_FLOAT, "large-scale snow + ice + graupel rate",                          "m s-1",      dummy_id, (/ hor_dim_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'PRECT',  NF90_FLOAT, "total precipitation rate",                                       "m s-1",      dummy_id, (/ hor_dim_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'QFLX',   NF90_FLOAT, "surface upward water flux",                                      "kg m-2 s-1", dummy_id, (/ hor_dim_id, time_inst_id /))

    do s = 1, Model%wtr_nset
      sn = set_name(Model, s)
      do p = 1, Model%wtr_nphase
        call NetCDF_def_var(ncid, trim(Model%tracer_names(Model%wtr_idx(s,p))), NF90_FLOAT, &
                            "water tracer "//trim(Model%tracer_names(Model%wtr_idx(s,p))), "kg kg-1", dummy_id, &
                            (/ hor_dim_id, vert_dim_id, time_inst_id /))
      end do
      call NetCDF_def_var(ncid, 'PRECRC_'//trim(sn)//'r', NF90_FLOAT, "convective rain rate of water tracer set "//trim(sn),            "m s-1",      dummy_id, (/ hor_dim_id, time_inst_id /))
      call NetCDF_def_var(ncid, 'PRECSC_'//trim(sn)//'s', NF90_FLOAT, "convective snow rate of water tracer set "//trim(sn),            "m s-1",      dummy_id, (/ hor_dim_id, time_inst_id /))
      call NetCDF_def_var(ncid, 'PRECRL_'//trim(sn)//'R', NF90_FLOAT, "large-scale rain rate of water tracer set "//trim(sn),           "m s-1",      dummy_id, (/ hor_dim_id, time_inst_id /))
      call NetCDF_def_var(ncid, 'PRECSL_'//trim(sn)//'S', NF90_FLOAT, "large-scale snow + ice + graupel rate of water tracer set "//trim(sn), "m s-1", dummy_id, (/ hor_dim_id, time_inst_id /))
      call NetCDF_def_var(ncid, 'QFLX_'//trim(sn),        NF90_FLOAT, "surface upward water flux of water tracer set "//trim(sn),      "kg m-2 s-1", dummy_id, (/ hor_dim_id, time_inst_id /))
    end do

    if (Model%lsm == Model%lsm_noahmp) then
      call lnd_def(ncid, '', 'the model', .true., time_inst_id, hor_dim_id, vert_dim_soil_id)
      do s = 1, Model%wtr_nset
        sn = set_name(Model, s)
        call lnd_def(ncid, '_'//trim(sn), 'water tracer set '//trim(sn), .false., time_inst_id, hor_dim_id, vert_dim_soil_id)
      end do
    end if
  end subroutine wtr_output_init

  !> Land store and land flux fields of the model (sfx = '') or of one set (sfx = '_<set>').
  !! The model has Noah-MP's own fluxes (ground evaporation LEDIR not split, no dew field, runoff);
  !! a set has the fluxes of water_tracers_land (ground evaporation split into soil and snow, dew
  !! and frost, runoff, and the precipitation reaching the land in this step, i.e. the
  !! precipitation of the previous step). For the model's split use the H2O bulk set.
  subroutine lnd_def(ncid, sfx, who, model, time_inst_id, hor_dim_id, vert_dim_soil_id)
    use netcdf,     only: NF90_FLOAT
    use NetCDF_def, only: NetCDF_def_var
    integer,          intent(in) :: ncid, time_inst_id, hor_dim_id, vert_dim_soil_id
    character(len=*), intent(in) :: sfx, who
    logical,          intent(in) :: model
    integer :: dummy_id

    call NetCDF_def_var(ncid, 'LWCAN'//sfx,   NF90_FLOAT, "canopy water (liquid + ice) of "//who,           "mm",         dummy_id, (/ hor_dim_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'LWSNOW'//sfx,  NF90_FLOAT, "snow pack water of "//who,                       "mm",         dummy_id, (/ hor_dim_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'LWSOIL'//sfx,  NF90_FLOAT, "soil layer water (liquid + ice) of "//who,       "mm",         dummy_id, (/ hor_dim_id, vert_dim_soil_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'LWAQ'//sfx,    NF90_FLOAT, "aquifer water of "//who,                         "mm",         dummy_id, (/ hor_dim_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'LECAN'//sfx,   NF90_FLOAT, "canopy evaporation (< 0: dew) of "//who,         "kg m-2 s-1", dummy_id, (/ hor_dim_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'LETRAN'//sfx,  NF90_FLOAT, "transpiration of "//who,                         "kg m-2 s-1", dummy_id, (/ hor_dim_id, time_inst_id /))
    call NetCDF_def_var(ncid, 'LRUNOFF'//sfx, NF90_FLOAT, "runoff (surface + baseflow) of "//who,           "kg m-2 s-1", dummy_id, (/ hor_dim_id, time_inst_id /))
    if (model) then
      call NetCDF_def_var(ncid, 'LEDIR'//sfx, NF90_FLOAT, "ground evaporation (soil + snow, < 0: dew/frost) of "//who, "kg m-2 s-1", dummy_id, (/ hor_dim_id, time_inst_id /))
    else
      call NetCDF_def_var(ncid, 'LESOIL'//sfx, NF90_FLOAT, "bare-soil evaporation of "//who,                "kg m-2 s-1", dummy_id, (/ hor_dim_id, time_inst_id /))
      call NetCDF_def_var(ncid, 'LESNOW'//sfx, NF90_FLOAT, "snow sublimation of "//who,                     "kg m-2 s-1", dummy_id, (/ hor_dim_id, time_inst_id /))
      call NetCDF_def_var(ncid, 'LDEW'//sfx,   NF90_FLOAT, "dew and frost onto the land of "//who,          "kg m-2 s-1", dummy_id, (/ hor_dim_id, time_inst_id /))
      call NetCDF_def_var(ncid, 'LPRCP'//sfx,  NF90_FLOAT, "precipitation reaching the land in this step of "//who, "kg m-2 s-1", dummy_id, (/ hor_dim_id, time_inst_id /))
    end if
  end subroutine lnd_def

  !> Write the water tracer fields (instantaneous: precipitation of the last time step / dt)
  subroutine wtr_output_append(ncid, scm_state, physics)
    use NetCDF_put,             only: NetCDF_put_var
    use scm_type_defs,          only: scm_state_type, physics_type
    use scm_physical_constants, only: con_rd, con_fvirt

    integer,              intent(in) :: ncid
    type(scm_state_type), intent(in) :: scm_state
    type(physics_type),   intent(in) :: physics

    integer           :: s, p, itrc, i, km
    real(dp)          :: inv_dt
    real(dp), dimension(scm_state%n_cols) :: rho, cnv, frozen_mp
    logical,  dimension(scm_state%n_cols) :: cold
    character(len=32) :: sn
    real(dp), dimension(scm_state%n_cols, physics%Model%wtr_nlnd) :: wl

    associate (Model => physics%Model, Sfcprop => physics%Sfcprop, Diag => physics%Diag, &
               Statein => physics%Statein, Int => physics%Interstitial(1))

      inv_dt = 1.0_dp/scm_state%dt
      cold   = Sfcprop%tsfc(:) < tfreeze
      rho    = Statein%pgr(:)/(con_rd*Statein%tgrs(:,1)*(1.0_dp + con_fvirt*Statein%qgrs(:,1,Model%ntqv)))
      if (associated(Int%snowmp)) then
        frozen_mp = Int%snowmp(:) + Int%icemp(:) + Int%graupelmp(:)
      else
        frozen_mp = 0.0_dp
      end if

      call NetCDF_put_var(ncid, 'PRECC',  Diag%rainc(:)*inv_dt,                        scm_state%itt_out)
      call NetCDF_put_var(ncid, 'PRECSC', merge(Diag%rainc(:), 0.0_dp, cold)*inv_dt,  scm_state%itt_out)
      call NetCDF_put_var(ncid, 'PRECL',  Int%prcpmp(:)*inv_dt,                        scm_state%itt_out)
      call NetCDF_put_var(ncid, 'PRECSL', frozen_mp*inv_dt,                            scm_state%itt_out)
      call NetCDF_put_var(ncid, 'PRECT',  Sfcprop%tprcp(:)*inv_dt,                     scm_state%itt_out)
      call NetCDF_put_var(ncid, 'QFLX',   rho*Sfcprop%evap(:),                         scm_state%itt_out)

      do s = 1, Model%wtr_nset
        sn = set_name(Model, s)
        do p = 1, Model%wtr_nphase
          itrc = Model%wtr_idx(s,p)
          call NetCDF_put_var(ncid, trim(Model%tracer_names(itrc)), scm_state%state_tracer(:,:,itrc,1), scm_state%itt_out)
        end do
        cnv = Int%wtr_raincd(:,s) + Int%wtr_raincs(:,s)
        call NetCDF_put_var(ncid, 'PRECRC_'//trim(sn)//'r', merge(0.0_dp, cnv, cold)*inv_dt, scm_state%itt_out)
        call NetCDF_put_var(ncid, 'PRECSC_'//trim(sn)//'s', merge(cnv, 0.0_dp, cold)*inv_dt, scm_state%itt_out)
        call NetCDF_put_var(ncid, 'PRECRL_'//trim(sn)//'R', Int%wtr_rainmp(:,s)*inv_dt,      scm_state%itt_out)
        call NetCDF_put_var(ncid, 'PRECSL_'//trim(sn)//'S', Int%wtr_snowmp(:,s)*inv_dt,      scm_state%itt_out)
        call NetCDF_put_var(ncid, 'QFLX_'//trim(sn),        Int%wtr_qflx(:,s),               scm_state%itt_out)
      end do

      if (Model%lsm == Model%lsm_noahmp) then
        ! the model: stores and Noah-MP's fluxes
        km = Model%lsoil_lsm
        do i = 1, scm_state%n_cols
          call lnd_stores(physics, i, wl(i,:))
        end do
        call NetCDF_put_var(ncid, 'LWCAN',   wl(:,1),                       scm_state%itt_out)
        call NetCDF_put_var(ncid, 'LWSNOW',  wl(:,2),                       scm_state%itt_out)
        call NetCDF_put_var(ncid, 'LWSOIL',  wl(:,3:km+2),                  scm_state%itt_out)
        call NetCDF_put_var(ncid, 'LWAQ',    wl(:,km+3),                    scm_state%itt_out)
        call NetCDF_put_var(ncid, 'LECAN',   Int%ecan(:),                   scm_state%itt_out)
        call NetCDF_put_var(ncid, 'LETRAN',  Int%etran(:),                  scm_state%itt_out)
        call NetCDF_put_var(ncid, 'LEDIR',   Int%edir(:),                   scm_state%itt_out)
        call NetCDF_put_var(ncid, 'LRUNOFF', Int%runoff(:) + Int%drain(:),  scm_state%itt_out)
        do s = 1, Model%wtr_nset
          sn = set_name(Model, s)
          call NetCDF_put_var(ncid, 'LWCAN_'//trim(sn),   Sfcprop%wtr_lnd(:,1,s),                 scm_state%itt_out)
          call NetCDF_put_var(ncid, 'LWSNOW_'//trim(sn),  Sfcprop%wtr_lnd(:,2,s),                 scm_state%itt_out)
          call NetCDF_put_var(ncid, 'LWSOIL_'//trim(sn),  Sfcprop%wtr_lnd(:,3:km+2,s),            scm_state%itt_out)
          call NetCDF_put_var(ncid, 'LWAQ_'//trim(sn),    Sfcprop%wtr_lnd(:,km+3,s),              scm_state%itt_out)
          call NetCDF_put_var(ncid, 'LECAN_'//trim(sn),   Int%wtr_lnd_flx(:,wtr_lflx_can,s),      scm_state%itt_out)
          call NetCDF_put_var(ncid, 'LETRAN_'//trim(sn),  Int%wtr_lnd_flx(:,wtr_lflx_tran,s),     scm_state%itt_out)
          call NetCDF_put_var(ncid, 'LESOIL_'//trim(sn),  Int%wtr_lnd_flx(:,wtr_lflx_soil,s),     scm_state%itt_out)
          call NetCDF_put_var(ncid, 'LESNOW_'//trim(sn),  Int%wtr_lnd_flx(:,wtr_lflx_snow,s),     scm_state%itt_out)
          call NetCDF_put_var(ncid, 'LDEW_'//trim(sn),    Int%wtr_lnd_flx(:,wtr_lflx_dew,s),      scm_state%itt_out)
          call NetCDF_put_var(ncid, 'LRUNOFF_'//trim(sn), Int%wtr_lnd_flx(:,wtr_lflx_runoff,s),   scm_state%itt_out)
          call NetCDF_put_var(ncid, 'LPRCP_'//trim(sn),   Int%wtr_lnd_flx(:,wtr_lflx_prcp,s),     scm_state%itt_out)
        end do
      end if

    end associate
  end subroutine wtr_output_append

end module scm_water_tracers
