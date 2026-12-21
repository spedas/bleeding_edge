;+
; Procedure:
;     spd_geopack_recalc
;
; Purpose:
;     Set the date and time for the GEOPACK (2005) family: IGRF-14
;     coefficients, dipole tilt and the GEO, MAG, GEI, SM, GSM and GSE
;     frames. Replacement for GEOPACK_RECALC of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_recalc, year, doy, hour, minute, second, tilt=tilt
;     spd_geopack_recalc, year, month, day, hour, minute, second, /date, tilt=tilt
;
; Inputs:
;     year, doy (or month, day with /DATE), hour, minute, second: UTC time.
;         Omitted components default to day 1 and zero time. All supplied
;         calendar components must be finite. Arrays are accepted.
;
; Keywords:
;     date: The second and third arguments are Gregorian month and day.
;     tilt: Output dipole tilt (degrees), one value per input time.
;     quiet: Suppress messages about date limits.
;     help: Print the calling sequence and return.
;
; Notes:
;     Year, month, day and day of year must be integer-valued. Year must
;     be 0-9999 (year 0 is 1 BCE, as in CDF_EPOCH), month 1-12, day within
;     that Gregorian month and day of year 1-365 (1-366 in leap years).
;     RECALC and RECALC_08 retain fractional hours, minutes and seconds.
;     For example, hour 12.5 means 12:30 UTC. Times outside the day are
;     carried into the date, so the IGRF coefficients and the Sun position
;     both use the resulting day.
;     (The DLM accepts month 13, day 30 of February and DOY 366 of a common
;     year, and at hour 24 it uses the next day for the Sun but the given day
;     for IGRF.)
;     An invalid date, a nonfinite clock component or a VGSE array of the
;     wrong shape, raises an error before any row updates the state. An
;     error raised by a row restores the state saved before the call. For
;     arrays the state of the last row with a finite tilt is kept.
;     IGRF-14 uses the nearest endpoint coefficients for dates outside
;     1900.0-2030.0 (1 January 1900 through 1 January 2030) and reports
;     the endpoint used, at most once per call. The Sun position and sidereal
;     time use the actual Gregorian date. Outside the SUN routine's 1901-2099
;     validity interval, its equations are extrapolated and a notice is
;     printed once per session.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-18 10:26:57 -0800 (Fri, 18 Dec 2026) $
; $LastChangedRevision: 35096 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_recalc.pro $
;-

pro spd_geopack_recalc, year, a, b, c, d, e, date = date, tilt = tilt, quiet = quiet, help = help, v08 = v08, vgse = vgse
  compile_opt idl2
  if keyword_set(help) then begin
    print,'SPD_GEOPACK_RECALC, year, doy, hour, min, sec, TILT=tilt'
    print,'SPD_GEOPACK_RECALC, year, month, day, hour, min, sec, /DATE'
    return
  endif
  if n_elements(year) eq 0 then message,'YEAR is required.'
  dims = spd_geopack_dims(year, a, b, c, d, e, count=nn)
  if keyword_set(date) then spd_geopack_check_calendar, year, a, b, c, d, e, valid=valid, /calendar_only $
    else spd_geopack_check_calendar, year, a, b, c, d, /doy, valid=valid, /calendar_only
  bad = where(valid eq 0b, nbad)
  if nbad gt 0 then message, 'Expected integer calendar values in range at element ' + strtrim(bad[0], 2) + $
    (keyword_set(date) ? ': year 0-9999, month 1-12, day within the month.' : ': year 0-9999, day of year within the year.')
  ; Check the shape of VGSE before any row updates the state.
  if n_elements(vgse) gt 1 && n_elements(vgse) ne 3 then begin
    vd = size(vgse, /dimensions)
    if (n_elements(vd) ne 2) || (vd[1] ne 3) || (vd[0] ne nn) then message,'VGSE array must have dimensions [N,3].'
  endif
  tilt_values = dblarr(nn)
  saved = spd_geopack_state(/backup)
  catch, failure
  if failure ne 0 then begin
    catch, /cancel
    ; Leave the state as it was before the call.
    void = spd_geopack_state(restore = saved)
    message, /reissue_last
  endif
  for k = 0L, nn-1 do begin
    ; Keep clock components in double precision. B is the hour unless
    ; /DATE is set, in which case it is the day of the month.
    yy = long((spd_geopack_value(year, k) > (-1d9)) < 1d9)
    aa = 1L
    bb = 0L
    cc = 0L
    dd = 0L
    ee = 0L
    if n_elements(a) ne 0 then aa = long((spd_geopack_value(a, k) > (-1d9)) < 1d9)
    if n_elements(b) ne 0 then bb = (spd_geopack_value(b, k) > (-1d9)) < 1d9
    if n_elements(c) ne 0 then cc = (spd_geopack_value(c, k) > (-1d9)) < 1d9
    if n_elements(d) ne 0 then dd = (spd_geopack_value(d, k) > (-1d9)) < 1d9
    doy = aa
    hh = bb
    mm = cc
    ss = dd
    if keyword_set(date) then begin
      if n_elements(b) eq 0 then bb = 1L
      if n_elements(e) ne 0 then ee = (spd_geopack_value(e, k) > (-1d9)) < 1d9
      doy = spd_geopack_day_of_year(yy, aa, long(bb))
      hh = cc
      mm = dd
      ss = ee
    endif
    vel = [-400d0, 0d0, 0d0]
    if n_elements(vgse) ne 0 then begin
      ; Scalar VGSE is VGSEX; VGSEY = +29.78 km/s (Earth orbital motion), as the DLM states.
      if n_elements(vgse) eq 1 then vel = [double(vgse[0]), 29.78d0, 0d0] else begin
        if n_elements(vgse) eq 3 then vel = double(vgse) else vel = reform(double(vgse[k, *]))
      endelse
    endif
    spd_geopack_recalc_core, yy, doy, hh, mm, ss, vgse = vel, v08 = v08, tilt = ps, $
        skip_missing_wind = (nn gt 1L), quiet = quiet, reported = reported
    tilt_values[k] = ps
  endfor
  catch, /cancel
  tilt = tilt_values
  tilt = spd_geopack_form(tilt, dims)
end
