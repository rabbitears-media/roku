' The artwork loader's bookkeeping, for a server trusted by its pin, whose
' artwork the scene's HTTP agent cannot fetch. files holds the downloaded
' images by the name cacheName gives their url, the least recently used
' deleted first once their bytes pass budget (cachefs: is RAM); a url's
' bytes never change, so files kept by an earlier launch are adopted by
' name, and a url whose name collides shows the wrong image, at about one
' in 10^14 per pair; waiting the urls asked for and not yet begun,
' the newest last and begun first; posters the posters waiting on each url
' queued or in flight, one download per url.

function artNew(budget as integer) as object
    return { budget: budget, bytes: 0, tick: 0, files: {}, waiting: [], posters: {} }
end function

' The file kept for url, or "" after poster joins the wait for it.
function artWant(s as object, url as string, poster as object) as string
    s.tick = s.tick + 1
    kept = s.files[cacheName(url)]
    if kept <> invalid
        kept.used = s.tick
        return kept.file
    end if
    if s.posters[url] = invalid
        s.posters[url] = []
        s.waiting.Push(url)
    end if
    s.posters[url].Push(poster)
    return ""
end function

' The next url to download, newest first, past those whose every poster
' alive(poster) says is gone; "" when none waits.
function artNext(s as object, alive as function) as string
    while s.waiting.Count() > 0
        url = s.waiting.Pop()
        live = []
        for each p in s.posters[url]
            if alive(p) then live.Push(p)
        end for
        if live.Count() > 0
            s.posters[url] = live
            return url
        end if
        s.posters.Delete(url)
    end while
    return ""
end function

' A download of url ended as file of bytes, "" when it failed: { posters,
' to show file, none on failure so they stay clear; evict, files to
' delete }.
function artDone(s as object, url as string, file as string, bytes as integer) as object
    posters = s.posters[url]
    s.posters.Delete(url)
    if posters = invalid then posters = []
    if file = "" then return { posters: [], evict: [] }
    s.tick = s.tick + 1
    s.files[cacheName(url)] = { file: file, bytes: bytes, used: s.tick }
    s.bytes = s.bytes + bytes
    return { posters: posters, evict: artTrim(s, cacheName(url)) }
end function

' Keeps a file left by an earlier launch, named by cacheName(url) and an
' extension.
sub artAdopt(s as object, file as string, bytes as integer)
    name = file.Split("/").Peek()
    name = Left(name, Instr(1, name, ".") - 1)
    if s.files[name] <> invalid then s.bytes = s.bytes - s.files[name].bytes
    s.files[name] = { file: file, bytes: bytes, used: 0 }
    s.bytes = s.bytes + bytes
end sub

' Forgets the file kept for url, which the system took away.
sub artLost(s as object, url as string)
    name = cacheName(url)
    if s.files[name] = invalid then return
    s.bytes = s.bytes - s.files[name].bytes
    s.files.Delete(name)
end sub

' Forgets every file kept that exists(file) says is gone, as after a clear.
sub artForget(s as object, exists as function)
    for each name in s.files.Keys()
        if not exists(s.files[name].file)
            s.bytes = s.bytes - s.files[name].bytes
            s.files.Delete(name)
        end if
    end for
end sub

' The files to delete, least recently used first, to bring the kept bytes
' within budget; the one named keep stays.
function artTrim(s as object, keep as string) as object
    evict = []
    while s.bytes > s.budget
        oldest = ""
        for each u in s.files
            if u <> keep and (oldest = "" or s.files[u].used < s.files[oldest].used) then oldest = u
        end for
        if oldest = "" then exit while
        evict.Push(s.files[oldest].file)
        s.bytes = s.bytes - s.files[oldest].bytes
        s.files.Delete(oldest)
    end while
    return evict
end function

' The extension a Poster reads a downloaded image by, from its type.
function artExtension(contentType as string) as string
    t = LCase(contentType)
    if Instr(1, t, "png") > 0 then return ".png"
    if Instr(1, t, "webp") > 0 then return ".webp"
    return ".jpg"
end function
