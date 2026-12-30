' Errors worth an admin's attention, reported to the server's Logs by
' reportClientErrors, each sent once as it happens. Nothing is kept past
' the app's run.

' Whether the failed reply r of op is one to report: an answer the app
' could not read, or a 4xx it did not expect. Out of reach, a timeout and a
' 5xx, which the server logs itself, are not; nor are signing in, a token
' the server forgot, a locked device, a rate limit, and the answers the app
' expects and shows as intended.
function reportWorth(op as string, r as object) as boolean
    if r.ok or r.status <= 0 or r.status >= 500 then return false
    if r.status < 300 then return true
    if r.status < 400 or r.status = 401 or r.status = 429 or apiLocked(r) then return false
    name = LCase(op)
    if { signin: true, createdevicelink: true, polldevicelink: true, reportclienterrors: true }.DoesExist(name) then return false
    ' No watch state yet, not a favorite, Watch together ended, a server older
    ' than 0.59.0 that lacks show progress, and a PIN missing, wrong or locked.
    if { getwatchstate: 404, getfavorite: 404, getwatchtogether: 404, getshowprogress: 404, unlockprofile: 403 }[name] = r.status then return false
    ' A session the server reaped after a long pause.
    if { reportplaybackposition: true, reportplaybackthroughput: true, reportplaybackevent: true, getplaybacksession: true, endplayback: true }.DoesExist(name) and r.status = 404 then return false
    return not (name = "startstationplayback" and r.code = enumErrors().offAir)
end function

' Whether e, { context, message, detail }, is new to sent, the errors this
' run has reported, which it joins; one that recurs, as a field that can't be
' read on every load, is reported once.
function reportFresh(sent as object, e as object) as boolean
    key = FormatJson([e.context, e.message, e.detail])
    if sent.DoesExist(key) then return false
    sent[key] = true
    return true
end function

' reportClientErrors' body for e, { context, message, detail }, at the RFC
' 3339 time at. app is roAppInfo's major.minor.build and os is
' roDeviceInfo's GetOSVersion(). The server cleans, bounds and dedupes the
' text, so it goes as written. An e with a level, troubleshooting, sends it;
' an error sends none, which the server reads as error.
function reportBody(app as string, os as object, e as object, at as string) as object
    entry = { at: at, message: e.message, context: e.context, detail: e.detail }
    if e.level <> invalid then entry.level = e.level
    return { appVersion: app, osVersion: "Roku OS " + os.major + "." + os.minor + "." + os.revision, entries: [entry] }
end function

' A caught runtime error's number and where it was raised, innermost first.
function reportTrace(e as object) as string
    text = "error " + e.number.ToStr()
    if e.backtrace = invalid then return text
    frames = []
    for i = e.backtrace.Count() - 1 to 0 step -1
        f = e.backtrace[i]
        frames.Push(f.function + " (" + f.filename + ":" + f.line_number.ToStr() + ")")
    end for
    return text + " at " + frames.Join(" < ")
end function
