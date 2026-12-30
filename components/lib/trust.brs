' A server is its id and its certificate; its address is a hint. A base is
' reached in one of three modes: "" with the stock CA bundle, as a public
' https server or a plain HTTP one; "pin", trusting only the server's own
' certificate, held in trustFile, as a server on this network; "first",
' verifying nothing, only for the sign-in that returns the certificate.

' Rewritten from the registry at every launch before any request: a
' missing file fails a request only when it is made, as code -77.
function trustFile() as string
    return "tmp:/server.pem"
end function

' The certificate names no host, so the host is never checked against it.
sub trustSetup(xfer as object, mode as string)
    if mode = enumTrustModes().pin
        xfer.SetCertificatesFile(trustFile())
        xfer.EnablePeerVerification(true)
        xfer.EnableHostVerification(false)
    else if mode = enumTrustModes().first
        xfer.EnablePeerVerification(false)
        xfer.EnableHostVerification(false)
    else
        xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    end if
end sub

' What sign-in says when the server sent no key to check it by.
function trustRefusedNotice() as string
    return "This server didn't confirm its identity, so nothing was kept. Update the server, then try again."
end function

' The failure of a check whose key the server at status did not prove.
function trustUnconfirmed(status as integer) as object
    return { ok: false, status: status, data: invalid, code: enumAppErrors().trust, message: "This server's identity couldn't be confirmed, so nothing was kept. Try again." }
end function

' Whether base is a Rabbit Ears server: its health, asked in mode with no
' token, as an apiResult; no answer within waitMs is a timeout, -28.
function trustHealth(base as string, mode as string, waitMs as integer) as object
    xfer = CreateObject("roUrlTransfer")
    port = CreateObject("roMessagePort")
    xfer.SetMessagePort(port)
    xfer.SetUrl(base + apiRequest("getHealth").path)
    trustSetup(xfer, mode)
    xfer.AddHeader("Accept", "application/json")
    msg = invalid
    if xfer.AsyncGetToString() then msg = Wait(waitMs, port)
    if Type(msg) <> "roUrlEvent"
        xfer.AsyncCancel()
        return apiResult(limitCode("timeout"), "")
    end if
    return apiResult(msg.GetResponseCode(), msg.GetString())
end function

' The headers of a request to the server reached in mode: the client's,
' and the token, which nothing reached on first use, before the
' certificate is known, gets.
function trustHeaders(app as object, device as object, token as string, mode as string) as object
    headers = apiClientHeaders(app, device)
    if token <> "" and mode <> enumTrustModes().first then headers["Authorization"] = "Bearer " + token
    return headers
end function

' { serverId, certificate } from a Me's serverKey; invalid when it has none.
function trustKey(me as dynamic) as dynamic
    if Type(me) <> "roAssociativeArray" or Type(me.serverKey) <> "roAssociativeArray" then return invalid
    id = serverString(me.serverKey.serverId)
    pem = serverString(me.serverKey.certificate)
    if not apiId(id) or Instr(1, pem, "-----BEGIN CERTIFICATE-----") = 0 then return invalid
    return { serverId: id, certificate: pem }
end function

' Whether a reply with code and Content-Type kind is one the app can use,
' every request asking for JSON: a 2xx whose type, when it names one, is
' JSON. A proxy's or captive portal's page is not.
function trustUsable(code as integer, kind as string) as boolean
    if code < 200 or code > 299 then return false
    return kind = "" or trustJson(kind)
end function

' Whether a reply the app cannot use is still plainly the server's: a 4xx
' in JSON, as it refuses a request with. Not a 401, which signs the device
' out and which a proxy in front of the server may send too.
function trustRefusal(code as integer, kind as string) as boolean
    return code >= 400 and code <= 499 and code <> 401 and trustJson(kind)
end function

function trustJson(kind as string) as boolean
    media = kind
    semi = Instr(1, kind, ";")
    if semi > 0 then media = Left(kind, semi - 1)
    return LCase(media.Trim()) = "application/json"
end function

' Whether a reply the app cannot use is checked against the server's
' Health: only for one signed in to a server whose certificate is kept,
' which names it. Before then every reply stands as it came.
function trustRediscovers(cert as string, token as string) as boolean
    return cert <> "" and token <> ""
end function

' The reply to req, which is the server's: one the app can use, its
' refusal, or one at an address whose Health answers the server's id. Any
' other reply means the server is lost there; a search that finds it sends
' req again where it was found, and one that finds nothing fails req as
' unanswered. A write that got any answer is never sent again, as whatever
' answered may have passed it on to the server. ctx: base, the address
' asked; since, the searches run when req began; now, in seconds; token;
' kept(), read only for a reply neither usable nor a refusal, as { cert,
' proofs }: the certificate kept and the verdicts trustProved keeps; asked,
' set once it changes them; attempt(req), the reply at the address in use;
' health(base), whether Health there answers the server's id;
' rediscover(since), whether a search found the server.
function trustDeliver(req as object, ctx as object) as object
    sendTo = ctx.attempt
    reply = sendTo(req)
    if trustUsable(reply.code, reply.type) or trustRefusal(reply.code, reply.type) then return reply
    readKept = ctx.kept
    ctx.Append(readKept())
    if not trustRediscovers(ctx.cert, ctx.token) then return reply
    replied = reply.code > 0
    if trustProved(ctx, replied) then return reply
    lookFor = ctx.rediscover
    if not lookFor(ctx.since) then return trustUnanswered(reply)
    if replied and req.method <> "GET" then return trustUnanswered(reply)
    return sendTo(req)
end function

' Whether Health at ctx.base answers the server's id. A verdict stands
' limitSeconds("proof"), except that a call that got no answer at all asks
' again after a proof, as the server may have left since.
function trustProved(ctx as object, replied as boolean) as boolean
    kept = ctx.proofs[ctx.base]
    if kept <> invalid and ctx.now - kept.at < limitSeconds("proof") and (replied or not kept.proved) then return kept.proved
    proveAt = ctx.health
    proved = proveAt(ctx.base)
    ctx.proofs[ctx.base] = { proved: proved, at: ctx.now }
    ctx.asked = true
    return proved
end function

' A reply that is not the server's, as no answer: a connection refused.
function trustUnanswered(reply as object) as object
    if reply.code <= 0 then return reply
    return { code: limitCode("refused"), text: "", type: "", retryAfter: "" }
end function

' Whether a sign-in at base in mode checks the server's key before
' keeping anything: on first use, or at a plain HTTP base it then moves
' to https, when the server gave a key.
function trustChecks(key as dynamic, mode as string, base as string) as boolean
    return key <> invalid and (mode = enumTrustModes().first or serverPlain(base))
end function

' Whether a sign-in in mode whose key was not checked, or failed its check,
' is kept: never on first use, which verified nothing.
function trustKeepsUnchecked(mode as string) as boolean
    return mode <> enumTrustModes().first
end function

' Whether a health reply names the server id.
function trustSame(r as object, id as string) as boolean
    return id <> "" and r.ok and Type(r.data) = "roAssociativeArray" and serverString(r.data.serverId) = id
end function

' The https base a plain HTTP session moves to once its Me carries the
' server's key, at the same host and port; "" to stay.
function trustUpgrade(base as string, key as dynamic) as string
    if key = invalid or not serverPlain(base) then return ""
    return "https://" + base.Mid(7)
end function

' Whether a stored hint is a public https address, reached with the stock
' bundle: one that rediscovery leaves stored, using what it found for now.
function trustPublic(hint as string, pinned as boolean) as boolean
    return LCase(Left(hint, 8)) = "https://" and not pinned
end function

' Whether a request that found the server lost, begun when rediscovery
' had run gen times, starts a run now: none is running, and none ran since
' it began, so a run that failed is not repeated by the requests it failed.
function trustRuns(since as integer, gen as integer, running as boolean) as boolean
    return not running and since = gen
end function

' Whether a request that found the server lost, begun when rediscovery had
' run since times, asks the scene for a run, given the last, { gen, found,
' at }, at second now: none ran since it began, and the last did not find
' nothing within limitSeconds("search"), as a server gone stays gone a while
' and every run holds the requests waiting on it.
function trustAsks(since as integer, last as object, now as integer) as boolean
    if last.gen <> since then return false
    return last.found or last.at = invalid or now - last.at >= limitSeconds("search")
end function

' What queued writes, kept answers and known sections are filed under: the
' server's id once known, so a new address keeps them; else its base.
function trustIdentity(server as string, serverId as string) as string
    if serverId <> "" then return serverId
    return server
end function
