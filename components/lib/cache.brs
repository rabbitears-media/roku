' The server's answers to this device's reads, kept as files by active
' profile, server and request. A read is answered at once from what is
' kept, of any age, while the server is asked behind it; a changed or
' refused answer is taken, and a read a view draws answers again. After a write the server
' answered, the next read of each kept answer waits on the server. Kept
' answers stand in while the server is unreachable or failing.

' One ApiTask run's context. dir: the folder answers are kept in. slot: a
' function naming the active profile and server, or "" for none (as while
' locked), when nothing is kept or answered; at is its answer, asked only
' once a read may be kept. fetch: a function asking the server for
' { method, path } and answering { code, text, type, retryAfter }.
' expired: the second at or before which a kept answer is asked for first.
' replies: invalid, or what cacheAsk holds for a drawn read's two answers.
function cacheContext(dir as string, slot as function, fetch as function, expired as integer, replies = invalid as dynamic) as object
    return { dir: dir, slot: slot, at: invalid, fetch: fetch, expired: expired, behind: [], files: invalid, replies: replies }
end function

' Reads never kept: what something waits on to change or what changes with
' the time (Home's On now), Me, which names the active profile, a link's
' token, whether the server is up, the profile's watch states, which its own
' playback moves with no event, and Requests' titles and requests, which
' nothing keeps.
function cacheAsked() as object
    return { getme: true, listevents: true, getwatchstate: true, listwatchstates: true, getupnext: true, listplaybacksessions: true, getplaybacksession: true, listwatchtogethers: true, getwatchtogether: true, liststations: true, getstation: true, gethome: true, polldevicelink: true, gethealth: true, getdiscover: true, searchdiscover: true, getdiscovermovie: true, getdiscovershow: true, listrequests: true, getrequest: true }
end function

' Whether a write's answer of code has the next read of everything kept ask
' first: any the server sent, except to the player's periodic reports,
' whose effect on watch state comes as a live event, to the questions
' asked by POST, to the app's error reports, to a Watch together's, which
' nothing kept holds, and to a request's, which changes nothing kept.
function cacheMarks(op as string, code as integer) as boolean
    if code <= 0 then return false
    return not { reportplaybackposition: true, reportplaybackevent: true, reportplaybackthroughput: true, updateplaybacknetwork: true, updateplaybackdisplay: true, updateplaybackaudioroute: true, checkplayability: true, startlocalcheck: true, reportclienterrors: true, openwatchtogether: true, joinwatchtogether: true, leavewatchtogether: true, setwatchtogetherstate: true, reportwatchtogetherreadiness: true, createrequest: true, deleterequest: true }.DoesExist(LCase(op))
end function

' The reply to the GET req of op: the kept answer when there is one the
' last write did not expire, with the server asked by cacheRefresh;
' otherwise the server's, kept when it is a successful read, or the kept
' one when the server is down.
function cacheGet(ctx as object, op as string, req as object) as object
    fetch = ctx.fetch
    if cacheAsked().DoesExist(LCase(op)) then return cacheAsk(ctx, req)
    if ctx.at = invalid
        slot = ctx.slot
        ctx.at = slot()
    end if
    if ctx.at = "" then return fetch(req)
    key = ctx.at + req.path
    kept = cacheRead(ctx, key)
    if kept <> invalid and kept.at > ctx.expired
        if kept.fresh then cacheWrite(ctx, key, kept.at, false, kept.text) else ctx.behind.Push({ req: req, key: key, kept: kept })
        return cacheReply(kept)
    end if
    at = CreateObject("roDateTime").AsSeconds()
    reply = fetch(req)
    if cacheKeeps(reply)
        cacheWrite(ctx, key, at, false, reply.text)
    else if kept <> invalid and cacheDown(reply.code)
        return cacheReply(kept)
    end if
    return reply
end function

' The server's reply to req, which nothing kept answers. With replies, a
' request asked once more, as a drawn read's second answer asks it, takes
' the reply held rather than ask again; only kept answers changed.
function cacheAsk(ctx as object, req as object) as object
    fetch = ctx.fetch
    if ctx.replies = invalid then return fetch(req)
    key = req.method + " " + req.path + " " + req.body
    if not ctx.replies.DoesExist(key) then ctx.replies[key] = fetch(req)
    return ctx.replies[key]
end function

' Asks the server for each answer read from what is kept, taking a changed
' one and dropping one it refused; true when any of either happened, for
' the read to answer again. A changed answer is read once more without
' asking. Once the server answers down, the rest wait for a later read.
function cacheRefresh(ctx as object) as boolean
    fetch = ctx.fetch
    changed = false
    behind = ctx.behind
    ctx.behind = []
    for each b in behind
        at = CreateObject("roDateTime").AsSeconds()
        reply = fetch(b.req)
        if cacheDown(reply.code) then exit for
        if cacheKeeps(reply)
            if reply.text <> b.kept.text and cacheWrite(ctx, b.key, at, true, reply.text) then changed = true
        else if cacheDrop(ctx, b.key)
            changed = true
        end if
    end for
    return changed
end function

' Signed out: nothing kept stays.
sub cacheClear(dir as string)
    for each f in ListDir(dir)
        if Left(f, 2) = "r-" then DeleteFile(dir + f)
    end for
end sub

' The bytes of the kept files, r- by name, in dir.
function cacheSize(dir as string) as integer
    fs = CreateObject("roFileSystem")
    total = 0
    for each f in ListDir(dir)
        if Left(f, 2) = "r-"
            stat = fs.Stat(dir + f)
            if stat <> invalid and stat.size <> invalid then total = total + stat.size
        end if
    end for
    return total
end function

' The folder artwork is kept in, a subfolder of the server's answers' cachefs:.
function artDir() as string
    return "cachefs:/art/"
end function

' A key's file name, two hashes of it; a file says which key it holds, so
' keys that share a name only miss each other. Each hash stays below 2^24,
' which a float holds exactly, as the test interpreter's Int() takes one.
function cacheName(key as string) as string
    a = 0#
    b = 0#
    for i = 1 to Len(key)
        c = Asc(Mid(key, i, 1))
        a = a * 31 + c
        a = a - Int(a / 16777213#) * 16777213#
        b = b * 131 + c
        b = b - Int(b / 16777213#) * 16777213#
    end for
    return "r-" + Int(a).ToStr() + "-" + Int(b).ToStr()
end function

' A kept answer as { at, fresh, text }, or invalid.
function cacheRead(ctx as object, key as string) as dynamic
    s = cacheText(ctx, cacheName(key))
    nl = Instr(1, s, Chr(10))
    if nl = 0 then return invalid
    head = Left(s, nl - 1).Split(" ")
    if head.Count() < 3 or Mid(s, Len(head[0]) + Len(head[1]) + 3, nl - Len(head[0]) - Len(head[1]) - 3) <> key then return invalid
    return { at: head[0].ToInt(), fresh: head[1] = "1", text: Mid(s, nl + 1) }
end function

' The folder's file name, "" for none. A Roku reads a missing file, as one
' the system evicted, as empty; the test interpreter stops at one, so a
' context it lists files for reads only those.
function cacheText(ctx as object, name as string) as string
    if ctx.files <> invalid and not ctx.files.DoesExist(name) then return ""
    return ReadAsciiFile(ctx.dir + name)
end function

' Keeps text for key while the profile asking is still active, so an
' answer arriving after a switch or a sign-out is dropped; true when kept.
' The bytes written since everything kept was last dropped are counted in
' r-written; one that takes them past cacheBudget() drops everything kept
' first. Runs that write at once may miss each other's count.
function cacheWrite(ctx as object, key as string, at as integer, fresh as boolean, text as string) as boolean
    slot = ctx.slot
    if slot() <> ctx.at then return false
    name = cacheName(key)
    flag = "0"
    if fresh then flag = "1"
    entry = at.ToStr() + " " + flag + " " + key + Chr(10) + text
    tally = "r-written"
    written = cacheText(ctx, tally).ToInt() + Len(entry)
    if written > cacheBudget()
        cacheClear(ctx.dir)
        if ctx.files <> invalid then ctx.files.Clear()
        written = Len(entry)
    end if
    if not WriteAsciiFile(ctx.dir + name, entry) then return false
    WriteAsciiFile(ctx.dir + tally, written.ToStr())
    if ctx.files <> invalid
        ctx.files[name] = true
        ctx.files[tally] = true
    end if
    return true
end function

' shortcut: a fixed 8 MB of cachefs:, which is RAM; measure on the smallest
' Roku before raising it.
function cacheBudget() as integer
    return 8 * 1024 * 1024
end function

' True when the profile asking is still active, so its views read again.
function cacheDrop(ctx as object, key as string) as boolean
    slot = ctx.slot
    if slot() <> ctx.at then return false
    name = cacheName(key)
    DeleteFile(ctx.dir + name)
    if ctx.files <> invalid then ctx.files.Delete(name)
    return true
end function

function cacheReply(kept as object) as object
    return { code: 200, text: kept.text, type: "application/json", retryAfter: "" }
end function

function cacheKeeps(reply as object) as boolean
    return reply.code = 200 and Left(reply.type, 16) = "application/json"
end function

' Unreachable, or answering only that it is failing, as behind a proxy.
function cacheDown(code as integer) as boolean
    return code <= 0 or code >= 500
end function
