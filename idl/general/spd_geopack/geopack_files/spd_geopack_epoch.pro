;+
; Procedure:
;     spd_geopack_epoch
;
; Purpose:
;     Convert between calendar time and CDF_EPOCH (milliseconds since
;     0000-01-01). Replacement for GEOPACK_EPOCH of the GEOPACK DLM.
;
; Calling Sequence:
;     spd_geopack_epoch, epoch, year, month, day, hour, minute, second, msec, /compute_epoch
;     spd_geopack_epoch, epoch, year, month, day, hour, minute, second, msec, /breakdown_epoch
;     spd_geopack_epoch, epoch, year, doy, hour, minute, second, msec, /compute_epoch, /doy
;
; Inputs/Outputs:
;     epoch: CDF_EPOCH value(s). Output with /COMPUTE_EPOCH, input with
;         /BREAKDOWN_EPOCH. Breakdown accepts the CDF_EPOCH range 0 to
;         315569519999998 ms (0000-01-01 00:00:00.000 to 9999-12-31
;         23:59:59.998, the range that the model routines accept) and the
;         CDF fill value -1d31, which breaks down to 9999-12-31 23:59:59.999
;         as in CDF_EPOCH. Any other element (nonfinite, negative including
;         -0.0, or larger than the range) raises an error before any calendar
;         outputs are assigned.
;     year, month, day, hour, minute, second, msec: Calendar components
;         (scalars or arrays). Inputs with /COMPUTE_EPOCH must be finite.
;         Omitted components default to month 1, day 1 and zero time.
;         These arguments are outputs with /BREAKDOWN_EPOCH.
;
; Notes:
;     /COMPUTE_EPOCH requires integer-valued dates. Year must be 0-9999
;     (year 0 is 1 BCE), month 1-12, day within the month and day of year
;     1-365 (1-366 in leap years). Clock components can be fractional.
;     Each must be nonnegative and below 24 hours, 60 minutes, 60 seconds
;     or 1000 milliseconds, respectively. Their sum must be less than a day.
;     Submillisecond fractions are truncated after addition. For example,
;     30.5 seconds gives the same time as 30 seconds and 500 milliseconds.
;     An invalid date or clock gives the CDF fill value -1d31 for that
;     element of EPOCH. Other elements are converted normally. (The
;     DLM returns -1.0 for most such times and normalizes month 0 and
;     29 February of a common year.) As in CDF_EPOCH, 9999-12-31
;     23:59:59.999 also gives -1d31.
;
; Keywords:
;     compute_epoch: Convert calendar components to EPOCH.
;     breakdown_epoch: Convert EPOCH to calendar components.
;     doy: Use Gregorian day of year in place of month and day. CDF_EPOCH
;         applies Gregorian leap years throughout its range, including year 0.
;     help: Print the calling sequence and return.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-18 10:26:57 -0800 (Fri, 18 Dec 2026) $
; $LastChangedRevision: 35096 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/spd_geopack_epoch.pro $
;-

; CDF_EPOCH broadcasts scalar components. Gather only valid rows before
; converting arrays, so an out-of-range value cannot overflow LONG.
function spd_geopack_epoch_part, component, rows, default_value
  compile_opt idl2
  if n_elements(component) eq 0 then return, default_value
  if n_elements(component) eq 1 then return, long(double(component[0]))
  return, long(double(component[rows]))
end

pro spd_geopack_epoch, epoch, year, a, b, c, d, e, f, breakdown_epoch = breakdown_epoch, compute_epoch = compute_epoch, doy = doy, help = help
  compile_opt idl2
  if keyword_set(help) then begin
    print,'SPD_GEOPACK_EPOCH,epoch,year,month,day,hour,minute,second,millisecond,/COMPUTE_EPOCH or /BREAKDOWN_EPOCH; /DOY replaces month,day by day of year.'
    return
  endif
  if keyword_set(breakdown_epoch) eq keyword_set(compute_epoch) then message,'Select exactly one EPOCH conversion direction.'
  if keyword_set(breakdown_epoch) then begin
    if n_elements(epoch) eq 0 then message,'EPOCH is required.'
    times = double(epoch)
    ; Test NaNs and infinities explicitly to avoid an IEEE invalid flag on array NaNs.
    if max(finite(times, /nan) or finite(times, /infinity)) then message,'EPOCH values must be finite.'
    ; The domain of the model routines (spd_geopack_epoch_invalid), plus the
    ; fill value. The sign bit also identifies -0.0.
    sign = long64(times, 0, n_elements(times)) lt 0LL
    if max((sign or (times gt 315569519999998d0)) and (times ne -1d31)) then $
      message,'EPOCH values must lie in 0-315569519999998 ms or equal the fill value -1d31.'
    cdf_epoch, times, year, mo, da, hh, mi, ss, ms, /breakdown_epoch
    if keyword_set(doy) then begin
      a = spd_geopack_day_of_year(year, mo, da)
      b = hh
      c = mi
      d = ss
      e = ms
    endif else begin
      a = mo
      b = da
      c = hh
      d = mi
      e = ss
      f = ms
    endelse
  endif else begin
    dims = spd_geopack_dims(year, a, b, c, d, e, f, count=nn)
    if keyword_set(doy) then spd_geopack_check_calendar, year, a, b, c, d, e, /doy, valid=valid, clock_ms=clock_ms $
      else spd_geopack_check_calendar, year, a, b, c, d, e, f, valid=valid, clock_ms=clock_ms
    ; Out-of-range components give the fill value instead of a rolled-over time.
    epoch = replicate(-1d31, nn)
    rows = where(valid, n_valid)
    if n_valid gt 0 then begin
      yy = spd_geopack_epoch_part(year, rows, 0L)
      first = spd_geopack_epoch_part(a, rows, 1L)
      ; Add only whole milliseconds to the CDF timestamp at midnight.
      if keyword_set(doy) then begin
        cdf_epoch, ep, yy, 1L, 1L, 0L, 0L, 0L, 0L, /compute_epoch
        ep = ep + double(first-1L)*86400000d0
      endif else begin
        cdf_epoch, ep, yy, first, spd_geopack_epoch_part(b, rows, 1L), 0L, 0L, 0L, 0L, /compute_epoch
      endelse
      ep = ep + clock_ms[rows]
      ; CDF reserves 9999-12-31 23:59:59.999 as its fill value.
      ep[where(ep eq 315569519999999d0, /null)] = -1d31
      epoch[rows] = ep
    endif
    epoch = spd_geopack_form(epoch, dims)
  endelse
end
