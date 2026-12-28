;+
;Function:
;  spd_download
;
;
;Purpose:
;  Download one or more remote files and return their local paths.
;  This function can be used in place of file_retrieve.
;
;
;Calling Sequence:
;
;    paths = spd_download( [remote_file=remote_file] | [,remote_path=remote_path]
;                          [,local_file=local_file]  [,local_path=local_path] ... )
;
;
;Example Usage:
;
;  Download file to current directory
;  ------------------------------------
;    ;"file.dat" will be placed in current directory
;    paths = spd_download( remote_file='http://www.example.com/file.dat' )
;
;  Download file to specific location
;  ------------------------------------
;    ;remote file downloaded to "c:\data\file.dat"
;    paths = spd_download( remote_file='http://www.example.com/file.dat', $
;                          local_path='c:\data\')
;
;  Download multiple files to specified location and preserve remote file structure
;  -------------------------------------
;    ;remote files downloaded to "c:\data\folder1\file1.dat"
;    ;                           "c"\data\folder2\file2.dat"
;    paths = spd_download( remote_file = ['folder1/file1.dat','folder2/folder2.dat'], $
;                          remote_path = 'http://www.example.com/', $
;                          local_path = 'c:\data\')
;
;
;Input:
;
;  Specifying File names
;  ---------------------
;    remote_file:  String or string array of URLs to remote files
;    remote_path:  String consisting of a common URL base for all remote files
;
;      -The full remote URL(s) will be:  remote_path + remote_file
;      -If no url scheme is recognized (e.g. 'http') then it is
;       assumed that the url is a path to a local resource (e.g. /mount/data/)
;
;    local_file:  String or string array of local destination file names
;    local_path:  String consisting of a common local path for all local files
;
;      -The final local path(s) will be:  local_path + local_file
;      -The final path(s) can be full or relative
;      -If local_file is not set then remote_file is used
;      -If remote_file is a full URL then only the file name is used
;
;      -Remote file names may contain wildcards:  *  ?  [  ]
;
;  Download Options
;  ---------------------
;    cloud_download:  0 (default) uses the original source, 1 tries the cloud
;      for each missing request, 2 uses only the cloud. /no_download and
;      /no_server still select local files. /force_download controls refresh.
;    cloud_source:  Public bucket and product prefix, for example
;      {type:'aws', url:'https://archive.data.noaa.gov/satellite-spaceweather/', $
;       dir:'GOES-R/GOES-19/MAG/magn-l2-avg1m/'}
;      Use relative remote_file names such as '2026/12/dn_*_g19_d20261218_v*.nc'.
;      Both sources share this relative path under local_path. Credentials
;      and custom headers for the original server are not sent to the cloud.
;
;    last_version:  Flag to only download the last in file in a lexically sorted
;                   list when multiple matches are found using wildcards
;    no_update:  Flag to not overwrite existing file
;    force_download:  Flag to always overwrite existing file
;    no_download:  Flag to not download remote files
;
;    user_agent:  Specifies user agent reported to remote server. (string)
;
;    file_mode:  Bit mask specifying permissions for new files (see file_chmod)
;    dir_mode:  Bit mask specifying permissions for new directories (see file_chmod)
;
;    no_wildcards: assume no wild cards in the requested url/filename
;
;    ssl_verify_peer: set this to verify the authenticity of the peer's SSL certificate (HTTPS)
;    ssl_verify_host: set this to verify the authenticity of the server certificate (HTTPS)
;
;    disable_cdfcheck: Useful for large files
;
;  IDLnetURL Properties
;  ---------------------
;    All IDLnetURL properties may be specified as keywords to this routine.
;    See "IDLnetURL Properties" in the IDL documentation for more information.
;    Some examples are:
;    ------------------
;      url_query
;      url_username
;      url_password
;      url_port
;      proxy_hostname
;      proxy_username
;      proxy_password
;
;  Other
;  ---------------------
;    progress_object:  Object reference for status updates
;
;  Backward Support
;  ---------------------
;    local_data_dir:  mapped to local_path
;    remote_data_dir:  mapped to remote_path
;    no_server:  mapped to no_download
;    no_clobber:  mapped to no_update
;    valid_only:  only return paths to files that exist (ideally this would be default)
;
;
;Output:
;  return value:  String array specifying the full local path to all requested files
;
;
;Notes:
;  -unsupported file_retrieve keywords:
;     progress, preserve_mtime, progobj, ignore_filesize,
;     ignore_filedate, archive_ext, archive_dir, min_age_limit
;  -new (2026-12-22): Now supports AWS downloads as a secondary cloud source (GOES-R).
;
;$LastChangedBy: nikos $
;$LastChangedDate: 2026-12-22 12:43:03 -0800 (Tue, 22 Dec 2026) $
;$LastChangedRevision: 35100 $
;$URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spedas_tools/spd_download/spd_download.pro $
;
;-

function spd_download, $

  remote_path = remote_path, $
  remote_file = remote_file, $
  cloud_download = cloud_download, $
  cloud_source = cloud_source, $

  local_path = local_path, $
  local_file = local_file, $

  progress_object = progress_object, $

  no_download = no_download, $
  no_update = no_update, $
  force_download = force_download, $
  user_agent = user_agent, $
  min_age_limit = min_age_limit, $
  last_version = last_version, $

  file_mode = file_mode, $
  dir_mode = dir_mode, $

  ; backward support
  local_data_dir = local_data_dir, $
  remote_data_dir = remote_data_dir, $
  no_server = no_server, $
  no_clobber = no_clobber, $
  valid_only = valid_only, $

  ; for avoiding verifying SSL certs
  ssl_verify_peer = ssl_verify_peer, $
  ssl_verify_host = ssl_verify_host, $

  no_wildcards = no_wildcards, $

  disable_cdfcheck = disable_cdfcheck, $
  _extra = _extra
  compile_opt idl2, hidden

  ; Defaults and backward compatibility
  ; ---------------------------------------------

  output = ''

  if undefined(ssl_verify_peer) then ssl_verify_peer = 0
  if undefined(ssl_verify_host) then ssl_verify_host = 0

  if undefined(no_download) && ~undefined(no_server) then begin
    no_download = no_server
  endif

  if undefined(remote_path) && ~undefined(remote_data_dir) then begin
    remote_path = remote_data_dir
  endif

  if undefined(local_path) && ~undefined(local_data_dir) then begin
    local_path = local_data_dir
  endif

  if undefined(no_update) && ~undefined(no_clobber) then begin
    no_update = no_clobber
  endif

  if undefined(min_age_limit) then begin
    min_age_limit = 0
  endif

  mode = 0
  if n_elements(cloud_download) gt 0 then begin
    if n_elements(cloud_download) ne 1 || ~isa(cloud_download, /integer) || $
      cloud_download[0] lt 0 || cloud_download[0] gt 2 then begin
      DPRINT, dlevel = 1, 'cloud_download must be 0, 1 or 2'
      return, output
    endif
    mode = cloud_download[0]
  endif

  ; Existence checks and logic for combining remote and local file names
  ; ---------------------------------------------------------------------

  if undefined(remote_path) and undefined(remote_file) then begin
    return, output
  endif

  ; ensure all necessary paths are defined
  ; local_file is checked later
  if undefined(remote_path) then remote_path = ''
  if undefined(remote_file) then remote_file = ''
  if undefined(local_path) then local_path = ''

  ; The primary server is unused in cloud-only mode.
  if mode ne 2 && n_elements(remote_path) ne 1 then begin
    DPRINT, dlevel = 1, 'Remote path must be singular'
    return, output
  endif

  ; local path must be singular
  if n_elements(local_path) ne 1 then begin
    DPRINT, dlevel = 1, 'Local path must be singular'
    return, output
  endif

  ; warn when wildcard characters appear before the final remote path component
  ; because the remote path is also used to derive local_file below
  if mode ne 2 && (strpos(remote_path, '*') ne -1 || strpos(remote_path, '?') ne -1 || strpos(remote_path, '[') ne -1) then begin
    DPRINT, dlevel = 1, 'Warning: wildcard characters in remote directory components may produce unexpected local paths: ' + $
      remote_path
  endif

  for i = 0, n_elements(remote_file) - 1 do begin
    remote_dir = file_dirname(remote_file[i])
    if remote_dir ne '.' && remote_dir ne '' then begin
      if strpos(remote_dir, '*') ne -1 || strpos(remote_dir, '?') ne -1 || strpos(remote_dir, '[') ne -1 then begin
        DPRINT, dlevel = 1, 'Warning: wildcard characters in remote directory components may produce unexpected local paths: ' + $
          remote_file[i]
      endif
    endif
  endfor

  ; Cloud-only requests need no legacy server, even for offline cache lookup.
  if mode eq 2 then url = remote_file else url = remote_path + remote_file

  if array_equal(url, '') then begin
    DPRINT, dlevel = 1, 'No remote file specified'
    return, output
  endif

  local_no_download = keyword_set(no_download) || (mode ne 0 && keyword_set(no_server))
  use_cloud = mode ne 0 && ~local_no_download
  if use_cloud then begin
    plan = spd_download_cloud(mode, cloud_source, remote_path, remote_file, $
      last_version = last_version, no_wildcards = no_wildcards, $
      ssl_verify_peer = ssl_verify_peer, ssl_verify_host = ssl_verify_host, _extra = _extra)
    if n_elements(plan) eq 0 then return, output
    url = plan.url
  endif else if ~local_no_download && ~keyword_set(no_wildcards) then begin
    url_original = url
    spd_download_expand, url, last_version = last_version, ssl_verify_peer = ssl_verify_peer, ssl_verify_host = ssl_verify_host, _extra = _extra

    if array_equal(url, '') then begin
      ; we did not find remote files but we could still have local files
      ; for example, when the internet is disconnected and we are using wildcards
      url = url_original
      local_no_download = 1
      DPRINT, dlevel = 1, 'No matching remote files found. Searching for local files.'
    endif
  endif

  ; automatically use remote_file locally if local_file is not specified
  default_filename = undefined(local_file)
  if default_filename then begin
    if mode ne 0 then begin
      if use_cloud then local_file = plan.file else local_file = remote_file
      ; if remote_file is the entire url then only use the filename
    endif else if array_equal(remote_path, '') then begin
      ; this should catch the end of urls and windows file paths
      local_file = (stregex(url, '[/\]([^/\]+$)', /subexpr, /extract))[1, *]
    endif else begin
      local_file = (stregex(url, escape_string(remote_path) + '(.+$)', /fold_case, /subexp, /extract))[1, *]
    endelse
  endif

  ; complete local file path(s)
  filename = local_path + local_file

  ; there's no good way to continue if # of elements do not match
  if n_elements(url) ne n_elements(filename) then begin
    DPRINT, dlevel = 1, 'URL dimensions do not match local filename dimensions'
    return, output
  endif

  ; initialize complete list of files for output (downloaded and/or found locally)
  file_list = strarr(n_elements(filename))

  ; Loop over URLs to download
  ; --------------------------------------------
  if ~local_no_download then begin
    for i = 0, n_elements(url) - 1 do begin
      http_status = 0l
      file_tmp = ''

      ; if a url scheme is not recognized then assume the
      ; reference is to a local resource and copy
      if stregex(url[i], '^(http|ftp)s?://', /bool) then begin
        file_tmp = spd_download_file( $
          url = url[i], $
          filename = filename[i], $
          http_status = http_status, $

          user_agent = user_agent, $

          no_update = no_update, $
          force_download = force_download, $
          min_age_limit = min_age_limit, $

          file_mode = file_mode, $
          dir_mode = dir_mode, $

          progress_object = progress_object, $
          ssl_verify_peer = ssl_verify_peer, $
          ssl_verify_host = ssl_verify_host, $
          disable_cdfcheck = disable_cdfcheck, $
          _extra = _extra)
      endif else if url[i] ne '' then begin
        file_tmp = spd_copy_file( $
          source = url[i], $
          destination = filename[i], $

          file_mode = file_mode, $
          dir_mode = dir_mode, $

          force_copy = force_download, $
          no_update = no_update)
        if use_cloud && ~file_test(url[i]) then http_status = 404
      endif

      ; A missing exact name (or a stale legacy listing) can return 404/410.
      ; A 304, permission error or timeout is not evidence of a missing file.
      ; Never forward credentials or other server-specific properties to S3.
      if use_cloud && (url[i] eq '' || http_status eq 404 || http_status eq 410) then begin
        ; A stale index can point to a different version from the cloud.
        ; Repeat /last_version selection with the original pattern in that case.
        pattern = remote_file[plan[i].request]
        if url[i] ne '' && keyword_set(last_version) && ~keyword_set(no_wildcards) && $
          stregex(pattern, '[]*?[]', /bool) then begin
          retry = spd_download_cloud(2, cloud_source, remote_path, pattern, /last_version, $
            ssl_verify_peer = ssl_verify_peer, ssl_verify_host = ssl_verify_host)
          plan[i].cloud_url = retry[0].cloud_url
          if default_filename then filename[i] = local_path + retry[0].file
        endif
        if plan[i].cloud_url ne '' then begin
          file_tmp = spd_download_file(url = plan[i].cloud_url, filename = filename[i], $
            user_agent = user_agent, no_update = no_update, force_download = force_download, $
            min_age_limit = min_age_limit, file_mode = file_mode, dir_mode = dir_mode, $
            progress_object = progress_object, ssl_verify_peer = ssl_verify_peer, $
            ssl_verify_host = ssl_verify_host, disable_cdfcheck = disable_cdfcheck)
        endif
      endif

      if ~undefined(file_tmp) then begin
        file_list[i] = file_tmp
      endif
    endfor
  endif

  ; Aggregate filenames
  ; --------------------------------------------

  ; if a file was successfully downloaded then add it to the output list
  ; otherwise search locally and add existing local files
  ; the final output list should preserve the order of the input
  for i = 0, n_elements(file_list) - 1 do begin
    ; successful download
    if file_list[i] ne '' then begin
      output_list = array_concat(file_list[i], output_list)
      continue
    endif

    ; this will catch any wild cards left behind if /no_download was set
    local_matches = file_search(filename[i], count = n_local)

    ; local file found
    if n_local gt 0 then begin
      ; use last in (lexically sorted) list if requested
      if keyword_set(last_version) then begin
        local_matches = local_matches[n_local - 1 > 0]
      endif

      output_list = array_concat(local_matches, output_list)
    endif else begin
      ; this is support for an imprudent feature of file_retrieve that
      ; returns imaginary paths to files that were not downloaded and
      ; do not exist on the file system
      if ~keyword_set(valid_only) then begin
        output_list = array_concat(filename[i], output_list)
      endif
    endelse
  endfor

  if ~undefined(output_list) then output = output_list

  return, output
end
