;+
;Procedure:
;  spd_download_expand
;
;Purpose:
;  Check remote host for requested files and apply wildcards
;  by downloading and parsing remote index file.
;
;Calling Sequence:
;  spd_download_expand, url, last_version=last_version
;
;Input:
;  url:  String array of URLs to remote files.
;  last_version:  Flag to only use the last file in a lexically sorted list 
;                 when wildcards result in multiple matches. 
;  cloud_root:  Bucket URL for S3 listings, supplied by spd_download_cloud.
;
;Output:
;  url:  String array of matching remote files or empty string if no matches are found.
;  request_index:  Original input index for each match, including exact names.
;  list_failed:  Flags requests whose primary index could not be checked.
;
;Notes:
;
;
;$LastChangedBy: nikos $
;$LastChangedDate: 2026-12-22 12:43:03 -0800 (Tue, 22 Dec 2026) $
;$LastChangedRevision: 35100 $
;$URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spedas_tools/spd_download/spd_download_expand.pro $
;
;-

pro spd_download_expand, url, last_version=last_version, ssl_verify_peer=ssl_verify_peer, $
    ssl_verify_host=ssl_verify_host, request_index=request_index, list_failed=list_failed, $
    cloud_root=cloud_root, _extra=_extra

    compile_opt idl2, hidden


;find instances of wildcards
track = arg_present(request_index)
if track then request_index = lindgen(n_elements(url))
if arg_present(list_failed) then list_failed = bytarr(n_elements(url))
wild = stregex(url, '[]*?[]',/bool)

;no need to query if there are no wildcards
if total(wild) eq 0 then return

;find remote urls vs. local paths
remote = stregex(url, '^(http|ftp)s?://', /bool) 

;differentiate the two different search types
remote_idx = where(wild and remote, n_remote)
local_idx = where(wild and ~remote, n_local)


;Search remote files
;------------------------------------
if n_remote gt 0 then begin

  ;split URLs into base and filename
  url_base = (stregex(url[remote_idx], '(^.*/)[^/]*$',/subexpr,/extract))[1,*]
  filenames = (stregex(url[remote_idx], '/([^/]*$)',/subexpr,/extract))[1,*]
  
  ;get and loop over unique bases
  ;  -minimizes number of times the server is contacted
  unique_bases = url_base[uniq(url_base, sort(url_base))]
  
  for i=0, n_elements(unique_bases)-1 do begin
    base_idx = where(url_base eq unique_bases[i], n_bases)
    
    if keyword_set(cloud_root) then begin
      prefix = strmid(unique_bases[i], strlen(cloud_root))
      links = spd_download_s3_list(cloud_root, prefix, ssl_verify_peer=ssl_verify_peer, ssl_verify_host=ssl_verify_host)
      if array_equal(links, '') then continue
    endif else begin
      current = spd_download_file(url=unique_bases[i], /string_array, http_status=status, $
        ssl_verify_peer=ssl_verify_peer, ssl_verify_host=ssl_verify_host, /disable_cdfcheck, _extra=_extra)
      ; An unavailable server or access error does not establish a missing file.
      if arg_present(list_failed) && (status lt 200 || status ge 300) && status ne 404 && status ne 410 then begin
        list_failed[remote_idx[base_idx]] = 1
        continue
      endif
      links = spd_download_extract(current,/relative,/normal,no_parent=unique_bases[i])
    endelse
  
    ;perform searches for this base by looping over its instances
    for k=0, n_bases-1 do begin
  
      ;compare retrieved list with requested file pattern
      matches = where(strmatch(links, filenames[base_idx[k]], fold_case=~keyword_set(cloud_root)), n_matches)
  
      if n_matches eq 0 then continue
  
      ;use last in lexically sorted list if requested
      if keyword_set(last_version) then begin
        matches = matches[ (sort(links[matches]))[n_matches-1] ]
      endif
  
      ;aggregate matches
      all_matches = array_concat( unique_bases[i] + links[matches], all_matches)
      if track then indices = array_concat(replicate(remote_idx[base_idx[k]], n_elements(matches)), indices)
  
    endfor
  
  endfor

endif


;Search local files
;------------------------------------
for i=0, n_local-1 do begin

  ;search for this file pattern
  matches = file_search(url[local_idx[i]], count=n_matches)

  if n_matches eq 0 then continue

  ;use last in lexically sorted list if requested
  if keyword_set(last_version) then begin
    matches = matches[n_matches-1 > 0]
  endif

  ;aggregate matches
  all_matches = array_concat(matches, all_matches)
  if track then indices = array_concat(replicate(local_idx[i], n_elements(matches)), indices)

endfor


;Recombine with non-wildcard requests and return
;------------------------------------
regular_idx = where(~wild, n_regular)

if n_regular gt 0 then begin
  all_matches = array_concat(url[regular_idx], all_matches)
  if track then indices = array_concat(regular_idx, indices)
endif

;replace input with aggregated results
if undefined(all_matches) then begin
  url = ''
  if track then request_index = !null
endif else begin
  url = all_matches
  if track then request_index = indices
endelse


end
