;+
; Procedure:
;       goesr_init
;
; Purpose:
;       Initializes system variables for GOES-R data.  Can be called from idl_startup to set
;             custom locations.
;
; Keywords:
;       reset: resets configuration data already in place on the machine
;       local_data_dir: location to save data files on the local machine
;       remote_data_dir: location of the data on the remote machine
;       no_color_setup: skip setting up the graphics configuration
;
;       For GOES-R MAG and SEISS, !goesr.cloud_download selects the legacy
;       server (0), cloud fallback (1), or cloud only (2, default).
;       cloud_url is the bucket endpoint and cloud_dir is its GOES-R prefix.
;
; $LastChangedBy: nikos $
; $LastChangedDate: 2026-12-22 12:43:03 -0800 (Tue, 22 Dec 2026) $
; $LastChangedRevision: 35100 $
; $URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/projects/goesr/goesr_init.pro $
;-

pro goesr_init, reset=reset, local_data_dir=local_data_dir, remote_data_dir=remote_data_dir, no_color_setup = no_color_setup

  compile_opt idl2

  defsysv,'!goesr',exists=exists
  if exists && ~keyword_set(reset) then begin
    if !goesr.init ne 0 then return
  endif

  ; Extend only !goesr. Other missions share file_retrieve's structure.
  settings = create_struct(file_retrieve(/structure_format), $
    'cloud_download', 2, 'cloud_type', 'aws', $
    'cloud_url', 'https://archive.data.noaa.gov/satellite-spaceweather/', 'cloud_dir', 'GOES-R/')
  default_remote = 'https://data.ngdc.noaa.gov/platforms/solar-space-observing-satellites/goes/'
  settings.local_data_dir = spd_default_local_data_dir() + 'goesr' + path_sep()
  settings.remote_data_dir = default_remote

  if keyword_set(reset) then begin
    print,'Resetting GOES-R to default configuration'
  endif else begin
    saved = goesr_read_config()
    if is_struct(saved) then begin
      ; Keep the new defaults for older NOAA configurations, but respect mirrors.
      struct_assign, saved, settings, /nozero
      if ~tag_exist(saved, 'cloud_download') && settings.remote_data_dir ne default_remote then settings.cloud_download = 0
    endif else print,'No GOES-R config found...creating default configuration'
  endelse
  if exists then begin
    ; A running IDL session may still have the previous system variable layout.
    current = !goesr
    struct_assign, settings, current
    !goesr = current
  endif else defsysv, '!goesr', settings
  !goesr.min_age_limit = 900    ; Don't check for new files if local file is less than 900 seconds old.

  if file_test(!goesr.local_data_dir+'.master') then begin ; Local directory IS the master directory
    !goesr.no_server = 1
  endif

  ; Do not do color setup if taken care for already
  if not keyword_set(no_color_setup) then begin

    spd_graphics_config,colortable=colortable

  endif ; no_color_setup

  !goesr.init = 1

  printdat,/values,!goesr,varname='!goesr'

end
