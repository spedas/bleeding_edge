;+
; Function:
;       spd_download_cloud
;
; Purpose:
;   Resolve relative spd_download requests against a primary source
;   and a public cloud archive. Keep the local path independent of the source.
;
; Input:
;   mode: 1 for primary with cloud fallback, 2 for cloud only.
;   source: {type:'aws', url:'https://host/bucket/', dir:'product/'}
;   remote_path, remote_file, last_version, no_wildcards: see spd_download.
;
; Output:
;   One record per match in request order. A blank primary URL requests
;   cloud only. Two blank URLs leave the original pattern for local search.
;   Exact primary files have a cloud URL for a possible HTTP 404/410.
;
;
; Notes:
;   This is needed for cloud downloads.
;   Currently (2026-12-22) it supports only Amazon AWS and has been tested for GOES-R files.
;   In the future it could support other cloud services.
;
;
;$LastChangedBy: nikos $
;$LastChangedDate: 2026-12-22 12:43:03 -0800 (Tue, 22 Dec 2026) $
;$LastChangedRevision: 35100 $
;$URL: svn+ssh://thmsvn@ambrosia.ssl.berkeley.edu/repos/spdsoft/trunk/general/spedas_tools/spd_download/spd_download_cloud.pro $
;
;-



; Percent-encode an S3 query parameter or object key. Keep path separators
; only for an object URL. Continuation tokens are opaque, including + and /.
function spd_download_s3_encode, value, path=path
  compile_opt idl2, hidden

  encoded = value
  if value eq '' then return, encoded
  chars = byte(value)
  for i = n_elements(chars)-1L, 0L, -1 do begin
    c = chars[i]
    if (c ge 65 && c le 90) || (c ge 97 && c le 122) || (c ge 48 && c le 57) then continue
    if strpos('-._~', string(c)) ge 0 || (keyword_set(path) && c eq 47) then continue
    encoded = strmid(encoded, 0, i) + '%' + string(c, format='(Z2.2)') + strmid(encoded, i+1)
  endfor
  return, encoded
end


; Return text from matching XML elements in a ListObjectsV2 response.
function spd_download_s3_values, doc, tag
  compile_opt idl2, hidden

  nodes = doc.GetElementsByTagName(tag)
  n = nodes.GetLength()
  if n eq 0 then return, !null
  values = strarr(n)
  for i = 0L, n-1 do begin
    item = nodes.Item(i)
    child = item.GetFirstChild()
    if obj_valid(child) then values[i] = child.GetNodeValue()
  endfor
  return, values
end


; Called once per distinct directory by spd_download_expand. Return only
; immediate file names, so the same matcher can handle HTML and S3 listings.
function spd_download_s3_list, root, prefix, ssl_verify_peer=ssl_verify_peer, ssl_verify_host=ssl_verify_host
  compile_opt idl2, hidden

  catch, error
  if error ne 0 then begin
    catch, /cancel
    dprint, dlevel=1, 'Could not list ' + root + prefix + ': ' + !error_state.msg
    if obj_valid(doc) then obj_destroy, doc
    return, ''
  endif

  query = 'list-type=2&delimiter=%2F&prefix=' + spd_download_s3_encode(prefix)
  token = ''
  repeat begin
    params = query
    if token ne '' then params += '&continuation-token=' + spd_download_s3_encode(token)
    lines = spd_download_file(url=root, url_query=params, /string_array, /disable_cdfcheck, $
      ssl_verify_peer=ssl_verify_peer, ssl_verify_host=ssl_verify_host)
    xml = strjoin(lines)
    if xml eq '' then return, ''
    if strpos(xml, '<!DOCTYPE') ge 0 then message, 'Unexpected XML document type'
    doc = obj_new('IDLffXMLDOMDocument', string=xml, /quiet, schema_checking=0, validation_mode=0)
    element = doc.GetDocumentElement()
    if element.GetNodeName() ne 'ListBucketResult' then message, 'Expected an S3 bucket listing'
    keys = spd_download_s3_values(doc, 'Key')
    if n_elements(keys) gt 0 then begin
      names = strmid(keys, strlen(prefix))
      keep = where((strmid(keys, 0, strlen(prefix)) eq prefix) and (names ne '') and $
        (names ne '.') and (names ne '..') and (strpos(names, '/') lt 0) and (strpos(names, '\') lt 0), count)
      if count gt 0 then links = array_concat(names[keep], links)
    endif
    more = spd_download_s3_values(doc, 'IsTruncated')
    if n_elements(more) ne 1 || (more[0] ne 'true' && more[0] ne 'false') then message, 'Invalid S3 pagination flag'
    if more[0] eq 'true' then begin
      next = spd_download_s3_values(doc, 'NextContinuationToken')
      if n_elements(next) ne 1 || next[0] eq '' || next[0] eq token then message, 'Invalid S3 continuation token'
      token = next[0]
    endif
    obj_destroy, doc
  endrep until more[0] ne 'true'
  if n_elements(links) eq 0 then return, ''
  return, links
end

function spd_download_cloud, mode, source, remote_path, remote_file, $
  last_version=last_version, no_wildcards=no_wildcards, ssl_verify_peer=ssl_verify_peer, $
  ssl_verify_host=ssl_verify_host, _extra=extra
  compile_opt idl2

  if ~is_struct(source) || n_elements(source) ne 1 || ~tag_exist(source, 'type') || $
    ~tag_exist(source, 'url') || ~tag_exist(source, 'dir') || $
    ~isa(source.type, /string, /scalar) || ~isa(source.url, /string, /scalar) || $
    ~isa(source.dir, /string, /scalar) then begin
    dprint, dlevel=1, 'cloud_source requires string fields type, url and dir'
    return, !null
  endif
  case strlowcase(source.type) of
    'aws': begin
      root = source.url
      if ~stregex(root, '^https?://[^/?#]+[^?#]*$', /boolean) then begin
        dprint, dlevel=1, 'cloud_source.url must be an HTTP(S) bucket URL'
        return, !null
      endif
      if strmid(root, strlen(root)-1) ne '/' then root += '/'
      base = root + strmid(source.dir, strpos(source.dir, '/') eq 0)
      if strmid(base, strlen(base)-1) ne '/' then base += '/'
    end
    else: begin
      dprint, dlevel=1, 'Unsupported cloud source: ' + source.type
      return, !null
    end
  endcase
  if total(stregex(remote_file, '(^$|^/|://|(^|/)\.\.(/|$)|\\)', /boolean)) gt 0 then begin
    dprint, dlevel=1, 'Cloud downloads require relative remote_file paths'
    return, !null
  endif

  ; Resolve all patterns for a directory together, retaining the input index.
  ; A legacy match takes precedence even if a newer version exists in S3.
  n = n_elements(remote_file)
  pending = bytarr(n) + 1B
  list_failed = bytarr(n)
  entry = {request:0L, file:'', url:'', cloud_url:''}
  for pass = mode, 2 do begin
    wanted = where(pending and ~list_failed, count)
    if count eq 0 then break
    path = pass eq 1 ? remote_path : base
    urls = path + remote_file[wanted]
    idx = lindgen(count)
    if ~keyword_set(no_wildcards) then begin
      if pass eq 1 then begin
        spd_download_expand, urls, request_index=idx, last_version=last_version, list_failed=list_failed, $
          ssl_verify_peer=ssl_verify_peer, ssl_verify_host=ssl_verify_host, _extra=extra
      endif else begin
        spd_download_expand, urls, request_index=idx, last_version=last_version, cloud_root=root, $
          ssl_verify_peer=ssl_verify_peer, ssl_verify_host=ssl_verify_host
      endelse
    endif
    if array_equal(urls, '') then continue
    rows = replicate(entry, n_elements(urls))
    rows.request = wanted[idx]
    rows.file = strmid(urls, strlen(path))
    pending[rows.request] = 0
    if pass eq 1 then rows.url = urls
    for i = 0L, n_elements(rows)-1 do begin
      key = strmid(base, strlen(root)) + rows[i].file
      rows[i].cloud_url = root + spd_download_s3_encode(key, /path)
    endfor
    result = array_concat(rows, result)
  endfor

  ; A day absent from both archives can still be present in the cache.
  missing = where(pending, count)
  if count gt 0 then begin
    rows = replicate(entry, count)
    rows.request = missing
    rows.file = remote_file[missing]
    result = array_concat(rows, result)
  endif
  ; SORT has /STABLE only from IDL 9.2. Adding each row's position makes every
  ; key unique, so the rows of one request keep their order.
  n_rows = n_elements(result)
  return, result[sort(long64(result.request) * n_rows + l64indgen(n_rows))]
end
