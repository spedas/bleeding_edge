;+
; NAME:
;       tracers_load_data_crib.pro
; DESCRIPTION:
;       Demonstrates loading of TRACERS data from various sources.
; 
;-

; load ACE, ACI data for 2025-09-26 and '2025-09-28':
timespan, '2025-09-26', 3 ; one day of data
tracers_load_data, instruments=['ace','aci'], levels=2, cdf_filenames=cdf_filenames, /download_only
dprint,dlevel=1,"The following files were retrieved:"
dprint,dlevel=1,cdf_filenames
tracers_load_data, instruments=['ace','aci'], levels=2, /no_download
get_data, 'ts2_ace_en_eflux', data = dat, limit = lim
store_data, 'ts2_ace_en_eflux', data = dat, limit = {ylog: 1, zlog: 1, ytitle: 'Energy [eV]', ztitle: 'Diff. En. Flux', spec: 1, ystyle: 1, no_interp: 1}
;dprint,  'Hit Enter to Continue:'
;xxx = strarr(1)
;read, xxx

; Load EFI data for same dates:
del_data,'*'
timespan, '2025-09-26', 1 ; one day of data
undefine, cdf_filenames
tracers_load_data, probes=2, instruments='efi', levels=2, cdf_filenames=cdf_filenames_ts2, /download_only
tracers_load_data, probes=1, instruments='efi', levels=2, cdf_filenames=cdf_filenames_ts1, /download_only
cdf_filenames = [cdf_filenames_ts2,cdf_filenames_ts1]
dprint,dlevel=1,"The following files were retrieved:"
dprint,dlevel=1,cdf_filenames
tracers_load_data, probes=['all'], instruments='efi', levels=2, /get_support_data, /no_download
tplot, ['ts2_l2_edc_gei', 'ts2_l2_hf','ts2_l2_eac']
tplot, ['ts2_l2_hf_spec', 'ts2_efi_hf_spec_filt_kHz']
; TODO: add demonstration of getting solar wind data here:
;dprint,  'Hit Enter to Continue:'
;xxx = strarr(1)
;read, xxx

del_data,'*'
undefine, cdf_filenames
timespan, '2026-03-06', 1 ; one day of data
tracers_load_data, instruments='msc', cdf_filenames=cdf_filenames, /download_only ; returns the full path and filenames of the downloaded
; data files for the given time span, doesn't create tplot variables
tracers_load_data, instruments='msc', /no_download
tplot, tnames('ts2_l2_msc_*')
;dprint,  'Hit Enter to Continue:'
;xxx = strarr(1)
;read, xxx

;tracers_init, url_username = 'myusername', url_password = 'mypassword' ; set your TRACERS portal username and password
;
;timespan, '2025-09-27', 1 ; one day of data
;
;; Ephemeris/Orbit Data Load
;; -----------------------------------
;tracers_eph_load, datatype = ['pred', 'def'] ; loads predictive and defnitive data
;
;; Load the ROI time periods for TS1, TS2, and tandem for the same time period (default: spacecraft='all')
;; -----------------------------------
;rois = tracers_roi_load(spacecraft = 'all')
;ts1_roi_start_times = rois.ts1.tstart
;ts1_roi_end_times = rois.ts1.tend
;
;; Tplot some stuff
;; ----------------------------------
;options, 'ts2_ead_mlt_eph_def', ytitle = 'MLT (def)'
;options, 'ts2_ead_mlat_eph_def', ytitle = 'MLAT (def)'
;options, 'ts2_ead_altitude_geod_eph_def', ytitle = 'Alt (def)'
;tplot_options, 'xmargin', [20, 15]
;tplot_options, var_label = ['ts2_ead_mlt_eph_def', 'ts2_ead_mlat_eph_def', 'ts2_ead_altitude_geod_eph_def']
;
;; you may need to go back into Jasper's code and redo his limits structure
;
;get_data, 'ts2_ace_en_eflux', data = dat, limit = lim
;store_data, 'ts2_ace_en_eflux', data = dat, limit = {ylog: 1, zlog: 1, ytitle: 'Energy [eV]', ztitle: 'Diff. En. Flux', spec: 1, ystyle: 1, no_interp: 1}
;
;tplot, ['ts2_ace_en_eflux', 'ts2_l2_edc_gei', 'bdc_sw']



; things to demonstrate:
; * remote server: public*, spdf, team
; * mission_levels = ['l1a','l1b','l2','l3']
; * mission_instrs = ['ace','aci','efi','mag','magic','msc']
; * specify datatype:
; mission_opts['l1a','ace']=['epd_x2a3','epd_x2b2','epd_x2b3']
;mission_opts['l1b','ace']=[mission_opts['l1a','ace'],'hsk-analog_x2a1','hsk-digital_x2a1']
;mission_opts['l2','ace']=['def']
;mission_opts['l3','ace']=['pitch-angle-dist']
;; aci:
;mission_opts['l1a','aci']=['hsk-anode_x281','hsk-fast_x28c','hsk-fast_x281','hsk_x281','ipd_x292']
;mission_opts['l1b','aci']=mission_opts['l1a','aci']
;mission_opts['l2','aci']=['ipd']
;; efi:
;mission_opts['l1a','efi']=['eac_x276','edc-bor_x273','edc-roi_x272','ehf_x277','vdc-bor_x275','vdc-roi_x274']
;mission_opts['l1b','efi']=[mission_opts['l1a','efi'],'hsk_x261']
;mission_opts['l2','efi']=['eac','ehf','hsk','vdc','edc','edc-roi']
;; mag:
;mission_opts['l1a','mag']=['bdc-bor_x213','bdc-roi_x212']
;mission_opts['l1b','mag']=mission_opts['l1a','mag']
;mission_opts['l2','mag']=['bdc-16sps']
;; magic:
;mission_opts['l1a','magic']=['bdc-bor_x213','bdc-roi_x212']
;mission_opts['l1b','magic']=[mission_opts['l1a','magic'],'hsk-fast_x201']
;mission_opts['l2','magic']=['bdc-16sps']
;; msc:
;mission_opts['l1a','msc']=['bac_x252']
;mission_opts['l1b','msc']=mission_opts['l1a','msc']
;mission_opts['l2','msc']=['bac']
; 

;;
;tracers_load_data, trange=trange, probes=probes, levels=levels, instruments=instruments, datatypes = datatypes, $
;data_rates=data_dates, cdf_version=cdf_version, remote_source=remote_source, login_info=login_info, $
;    source=source, local_data_dir=local_data_dir, varformat=varformat, suffix=suffix, $
;    versions=versions, tplotnames=tplotnames, cdf_filenames=cdf_filenames, $
;    pred=pred, no_download=no_download, get_support_data=get_support_data, cdf_records=cdf_records, tt2000=tt2000, $
;    no_time_sort=no_time_sort, no_color_setup=no_color_setup, no_time_clip=no_time_clip, no_update=no_update
;;

end