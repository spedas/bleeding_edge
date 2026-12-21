;+
; Procedure:
;     spd_geopack_check_calendar
;
; Purpose:
;     Check supplied dates and times before updating the state in a batch.
;     A nonfinite supplied component raises an error.
;
; Calling Sequence:
;     spd_geopack_check_calendar, year, month, day, hour, minute, second, msec
;     spd_geopack_check_calendar, year, doy, hour, minute, second, msec, /doy
;
; Keywords:
;     doy: The second argument is the day of year; the remaining arguments
;         move one position forward.
;     count: Number of times (the largest element count of the components).
;     valid: Output byte mask for valid dates and times. Year, month, day
;         and day of year must be integer-valued. Clock components may be
;         fractional. Their sum must fall within the specified day.
;     clock_ms: Whole milliseconds since midnight for valid EPOCH rows.
;     calendar_only: Check only year, month, day and day of year; any finite
;         hour, minute, second and msec are accepted.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-18 10:26:57 -0800 (Fri, 18 Dec 2026) $
; $LastChangedRevision: 35096 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spd_geopack/geopack_files/helper_functions/spd_geopack_check_calendar.pro $
;-

; Map fractional dates and values outside the CDF year range to an invalid
; integer. Bound the conversion so even very large inputs cannot overflow.
function spd_geopack_calendar_integer, component, count
  compile_opt idl2
  value = spd_geopack_components(component, count)
  part = long((value > 0d0) < 9999d0)
  part[where(value ne part, /null)] = -1L
  return, part
end

pro spd_geopack_check_calendar, year, a, b, c, d, e, f, doy = doy, count = count, valid = valid, $
    calendar_only = calendar_only, clock_ms = clock_ms
  compile_opt idl2
  foreach component, list(year, a, b, c, d, e, f) do begin
    if n_elements(component) gt 0 && min(finite(double(component))) eq 0 then $
      message, 'Supplied calendar components must be finite.'
  endforeach
  if ~arg_present(valid) then return
  count = max([n_elements(year), n_elements(a), n_elements(b), n_elements(c), $
    n_elements(d), n_elements(e), n_elements(f)])
  if count eq 0 then begin
    valid = bytarr(0)
    return
  endif
  yy = spd_geopack_calendar_integer(year, count)
  if keyword_set(doy) then begin
    clock = list(b, c, d, e)
  endif else clock = list(c, d, e, f)
  leap = ((yy mod 4LL) eq 0LL) and (((yy mod 100LL) ne 0LL) or ((yy mod 400LL) eq 0LL))
  valid = (yy ge 0LL) and (yy le 9999LL)
  if keyword_set(doy) then begin
    if n_elements(a) gt 0 then begin
      dd = spd_geopack_calendar_integer(a, count)
      valid and= (dd ge 1LL) and (dd le 365LL + leap)
    endif
  endif else begin
    mm = replicate(1LL, count)
    if n_elements(a) gt 0 then mm = spd_geopack_calendar_integer(a, count)
    month_ok = (mm ge 1LL) and (mm le 12LL)
    valid and= month_ok
    if n_elements(b) gt 0 then begin
      lengths = [31LL, 28LL, 31LL, 30LL, 31LL, 30LL, 31LL, 31LL, 30LL, 31LL, 30LL, 31LL]
      dim = lengths[((mm-1LL) > 0LL) < 11LL] + (leap and (mm eq 2LL))
      dd = spd_geopack_calendar_integer(b, count)
      valid and= (dd ge 1LL) and (dd le dim)
    endif
  endelse
  if ~keyword_set(calendar_only) then begin
    limits = [24d0, 60d0, 60d0, 1000d0]
    scales = [3600000d0, 60000d0, 1000d0, 1d0]
    clock_ms = dblarr(count)
    for k = 0L, 3L do begin
      if n_elements(clock[k]) gt 0 then begin
        value = spd_geopack_components(clock[k], count)
        in_range = (value ge 0d0) and (value lt limits[k])
        valid and= in_range
        value[where(~in_range, /null)] = 0d0
        clock_ms += value * scales[k]
      endif
    endfor
    valid and= clock_ms lt 86400000d0
    ; Truncate once, allowing for roundoff such as 1.001 s just below
    ; 1001 ms. Keep the last millisecond inside the day.
    clock_ms = floor((clock_ms + clock_ms * (machar(/double)).eps) < 86399999d0)
  endif
  valid = byte(valid)
end
