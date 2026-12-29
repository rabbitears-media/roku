' A server that answered a launch, sign-in or link with what this build
' can't use, named by the version its Health gives. reads names what the
' answer must hold: "me", a Me; "signIn", a SignInResult; "link", a
' DeviceLinkStatus, with a SignInResult once approved.

' Whether r, a reply to a call that reads, warrants asking Health: a success
' that lacks what the app reads, or, for a Me, the server's own refusal
' other than unauthorized below 500. A sign-in's or link's own refusals say
' why in their own words, but for client_too_old, a server whose floor for
' this client is above it. No answer, a 5xx, and an error page not in the
' server's own format, as a proxy's, are no mismatch.
function mismatchAsks(reads as string, r as object) as boolean
    if r.code = mismatchTooOld() then return true
    if r.status >= 200 and r.status < 300 then return not mismatchUsable(reads, r)
    if reads <> "me" or r.status <= 0 or r.status >= 500 then return false
    if Type(r.data) <> "roAssociativeArray" or r.data.code = invalid then return false
    return r.code <> enumErrors().unauthorized and r.code <> enumErrors().internal
end function

' The Error code of a server refusing this client below its floor, which
' the spec this build was made from predates.
function mismatchTooOld() as string
    return "client_too_old"
end function

function mismatchUsable(reads as string, r as object) as boolean
    if not r.ok or Type(r.data) <> "roAssociativeArray" then return false
    if reads = "me" then return mismatchMeUsable(r.data)
    if reads = "signIn" then return mismatchSignInUsable(r.data)
    if not mismatchText(r.data.status) then return false
    return r.data.signIn = invalid or mismatchSignInUsable(r.data.signIn)
end function

function mismatchSignInUsable(data as dynamic) as boolean
    return Type(data) = "roAssociativeArray" and mismatchText(data.token) and mismatchMeUsable(data.me)
end function

' What the launch reads of a Me without a check of its own. Every other
' field defaults when absent, and values a newer server adds are passed by.
function mismatchMeUsable(me as dynamic) as boolean
    if Type(me) <> "roAssociativeArray" or not mismatchText(me.activeProfileId) then return false
    if Type(me.device) <> "roAssociativeArray" or not mismatchText(me.device.id) then return false
    if Type(me.account) <> "roAssociativeArray" or not mismatchText(me.account.id) or not mismatchText(me.account.name) then return false
    if Type(me.profiles) <> "roArray" then return false
    for each p in me.profiles
        if Type(p) <> "roAssociativeArray" or not mismatchText(p.id) then return false
        if GetInterface(p.pending, "ifBoolean") = invalid or GetInterface(p.hasPin, "ifBoolean") = invalid then return false
    end for
    return true
end function

function mismatchText(value as dynamic) as boolean
    return GetInterface(value, "ifString") <> invalid
end function

' What a reply r that mismatchAsks about becomes, given h, the server's
' Health: a mismatch reply { ok, status, code, message, title, detail } when
' Health answered; else r, a success that can't be used as unreadable.
' The server is too old below queueReplayVersion(), the oldest release whose
' requests this build relies on; this app is, whatever Health says, when the
' server refused it as client_too_old. host is the server as shown.
function mismatchFrom(r as object, h as object, host as string) as object
    if r.code = mismatchTooOld()
        title = "This app needs an update"
        detail = host + " no longer supports this version. Update Rabbit Ears to continue."
        return { ok: false, status: r.status, data: invalid, code: enumAppErrors().mismatch, message: title + ". " + detail, title: title, detail: detail }
    end if
    if h.status < 200 or h.status >= 300
        if r.ok then return apiUnreadable(r.status)
        return r
    end if
    tail = "; this app was built for " + queueApiVersion() + ". Update whichever is older."
    title = "This app and the server don't match"
    if h.ok and Type(h.data) = "roAssociativeArray" and mismatchText(h.data.version)
        version = h.data.version
        detail = host + " runs Rabbit Ears " + version + tail
        if queueNewer(queueReplayVersion(), version)
            title = "This server needs an update"
            detail = host + " runs Rabbit Ears " + version + ". This app needs " + queueReplayVersion() + " or later."
        end if
    else
        detail = host + " runs a Rabbit Ears this app can't read" + tail
    end if
    return { ok: false, status: r.status, data: invalid, code: enumAppErrors().mismatch, message: title + ". " + detail, title: title, detail: detail }
end function
