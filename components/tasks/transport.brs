' The ApiTask's requests: through what is kept and the write queue, to the
' server with its trust and headers, finding it again when it is lost, and
' the local check a playback start runs first.

' The snapshot a playback start or verdict sends, after the local check
' its network group reports.
function checkedSnapshot(quality as object) as object
    now = CreateObject("roDateTime").AsSeconds()
    if homeDue(m.global.server, m.global.home, now) then m.global.home = { url: homeFound(), at: now }
    return deviceSnapshot(quality)
end function

' The server's address on its own network once its reply there proves the
' check's key, as anything may answer at a private address; "" when none
' does within 2 seconds, as an unreachable one never does. No token is sent.
function homeFound() as string
    check = homeCheckOf(send("startLocalCheck"))
    if check = invalid then return ""
    key = CreateObject("roByteArray")
    key.FromBase64String(check.key)
    port = CreateObject("roMessagePort")
    tries = {}
    for each base in check.addresses
        nonce = CreateObject("roDeviceInfo").GetRandomUUID().Replace("-", "")
        xfer = CreateObject("roUrlTransfer")
        xfer.SetMessagePort(port)
        xfer.SetUrl(base + apiRequest("confirmLocalCheck", { checkId: check.id }).path)
        xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
        xfer.AddHeader("Content-Type", "application/json")
        xfer.SetRequest("POST")
        if xfer.AsyncPostFromString(FormatJson({ nonce: nonce, proof: homeProof(key, "client:" + nonce) })) then tries[xfer.GetIdentity().ToStr()] = { xfer: xfer, base: base, nonce: nonce }
    end for
    found = ""
    clock = CreateObject("roTimespan")
    while found = "" and tries.Count() > 0
        left = limitWaitMs("localCheck") - clock.TotalMilliseconds()
        if left <= 0 then exit while
        msg = Wait(left, port)
        if Type(msg) <> "roUrlEvent" then exit while
        id = msg.GetSourceIdentity().ToStr()
        t = tries[id]
        tries.Delete(id)
        reply = apiResult(msg.GetResponseCode(), msg.GetString())
        if t <> invalid and homeProves(reply, homeProof(key, "server:" + t.nonce)) then found = apiServerBase(t.base)
    end while
    for each id in tries
        tries[id].xfer.AsyncCancel()
    end for
    return found
end function

function homeProof(key as object, text as string) as string
    hmac = CreateObject("roHMAC")
    if hmac.Setup("sha256", key) <> 0 then return ""
    message = CreateObject("roByteArray")
    message.FromAsciiString(text)
    return LCase(hmac.Process(message).ToHexString())
end function

' The scene's globals this task's requests read, read once a run, as each
' read from a task waits on the render thread; since is the searches run
' as the run began. A search that finds the server has them read anew, as
' it may move the server's address and mode.
function taskGlobals() as object
    if m.globals = invalid
        g = m.global
        m.globals = { server: g.server, trust: g.trust, token: g.token, serverId: g.serverId, profileId: g.profileId, queue: g.queue, since: g.rediscovered.gen }
    end if
    return m.globals
end function

' The profile and server reads are kept under, "" while none is active.
' Asked again before each answer is kept, so its profile is read live:
' read again only once the run's port has heard locked, token or
' profileId change.
function cacheSlot() as string
    if m.slotPort = invalid
        m.slotPort = CreateObject("roMessagePort")
        for each field in ["locked", "token", "profileId"]
            m.global.observeFieldScoped(field, m.slotPort)
        end for
        m.slotProfile = invalid
    end if
    if m.slotProfile = invalid or m.slotPort.PeekMessage() <> invalid
        while m.slotPort.GetMessage() <> invalid
        end while
        m.slotProfile = ""
        if not m.global.locked and m.global.token <> "" then m.slotProfile = m.global.profileId
    end if
    if m.slotProfile = "" then return ""
    g = taskGlobals()
    return m.slotProfile + " " + trustIdentity(g.server, g.serverId)
end function

' Lets go of what cacheSlot watched, as the run ends.
sub cacheSlotEnd()
    if m.slotPort = invalid then return
    for each field in ["locked", "token", "profileId"]
        m.global.unobserveFieldScoped(field)
    end for
    m.slotPort = invalid
end sub

' The transfer to path, one a task run's requests share, set up once for
' the server's mode with the client's headers and the token, as each new
' one may cost a TLS handshake.
function transfer(path as string) as object
    g = taskGlobals()
    xfer = g.xfer
    if xfer = invalid
        xfer = CreateObject("roUrlTransfer")
        xfer.SetMessagePort(CreateObject("roMessagePort"))
        trustSetup(xfer, g.trust)
        xfer.RetainBodyOnError(true)
        ' Asks for gzip, which the server sends for JSON, and inflates it.
        xfer.EnableEncodings(true)
        g.xfer = xfer
        g.headers = trustHeaders(CreateObject("roAppInfo"), CreateObject("roDeviceInfo"), g.token, g.trust)
    end if
    xfer.SetUrl(apiJoin(g.server, path))
    ' Neither the method nor a header the last request set carries over.
    xfer.SetRequest("GET")
    xfer.SetHeaders(g.headers)
    return xfer
end function

' The reply of a started transfer, or a timeout as roUrlTransfer's own
' code for one.
function finish(xfer as object, started as boolean, waitMs as integer) as object
    msg = invalid
    if started then msg = Wait(waitMs, xfer.GetMessagePort())
    if Type(msg) <> "roUrlEvent"
        xfer.AsyncCancel()
        ' Its late reply would answer the next request.
        taskGlobals().xfer = invalid
        return { code: limitCode("timeout"), text: "", type: "", retryAfter: "" }
    end if
    headers = msg.GetResponseHeaders()
    retry = ""
    kind = ""
    if headers <> invalid and headers["retry-after"] <> invalid then retry = headers["retry-after"]
    if headers <> invalid and headers["content-type"] <> invalid then kind = headers["content-type"]
    return { code: msg.GetResponseCode(), text: msg.GetString(), type: kind, retryAfter: retry }
end function

' Reads go through what is kept, with the writes still queued shown over
' them; a write the server answered has the next read of everything kept
' ask first. A queued write answers once the queue keeps it, and a
' sign-out or a lock waits for the queue to be sent.
function send(op as string, params = {} as object, query = {} as object, body = invalid as dynamic) as object
    g = taskGlobals()
    if g.queue <> invalid and queueOps().DoesExist(op) then return queueSubmit({ op: op, params: params, query: query, body: body }, limitWaitMs("queueWrite"))
    if g.queue <> invalid and queueSettles(op) then queueSubmit({ op: "settle" }, limitWaitMs("queueSettle"))
    req = apiRequest(op, params, query, body)
    req.waitMs = apiWaitMs(op, query)
    if req.method = "GET"
        reply = cacheGet(m.cache, op, req)
    else
        reply = cacheAsk(m.cache, req)
        if cacheMarks(op, reply.code)
            m.cache.expired = CreateObject("roDateTime").AsSeconds()
            m.global.cacheExpired = m.cache.expired
        end if
    end if
    r = apiResult(reply.code, reply.text, reply.retryAfter)
    if req.method = "GET" and g.queue <> invalid
        ' Read once until this task queues a write; a write another task
        ' queues meanwhile shows in the reload that write starts.
        if g.pending = invalid then g.pending = g.queue.pending
        r = queueOverlay(op, params, query, r, g.pending, g.profileId)
    end if
    if reportWorth(op, r) then reportError(r.message, op + " " + r.status.ToStr() + " " + r.code)
    return r
end function

' Hands the QueueTask a write, or a settle command, and waits up to waitMs
' for its answer.
function queueSubmit(submit as object, waitMs as integer) as object
    g = taskGlobals()
    g.pending = invalid
    q = g.queue
    port = CreateObject("roMessagePort")
    q.observeFieldScoped("ack", port)
    submit.id = CreateObject("roDeviceInfo").GetRandomUUID()
    result = { ok: false, status: 0, data: invalid, code: enumAppErrors().network, message: "The change could not be kept." }
    if submit.op = "settle"
        q.command = submit
    else
        submit.acting = g.profileId
        if submit.acting = "" and m.global.me.account <> invalid then submit.acting = m.global.me.account.id
        q.submit = submit
    end if
    msg = Wait(waitMs, port)
    while msg <> invalid
        if msg.getData().id = submit.id
            result = msg.getData().result
            exit while
        end if
        msg = Wait(waitMs, port)
    end while
    q.unobserveFieldScoped("ack")
    return result
end function

' The server's reply to a request, as trustDeliver judges it, finding the
' server again when what answered is not the server. Only the server's
' replies lock or sign out.
function deliver(req as object) as object
    g = taskGlobals()
    ctx = { base: g.server, since: g.since, now: CreateObject("roDateTime").AsSeconds(), token: g.token, kept: keptTrust, asked: false, attempt: attempt, health: healthProves, rediscover: rediscover }
    reply = trustDeliver(req, ctx)
    if ctx.asked then m.global.proofs = ctx.proofs
    if reply.code = limitCode("noCertFile") then reportError("The server's certificate file is missing.", trustFile())
    ' The scene answers by showing Who's watching, from whichever view asked.
    if reply.code = 403 and apiLocked(apiResult(reply.code, reply.text)) then m.global.locked = true
    ' And by signing in again once the server forgets a device that had a token.
    if reply.code = 401 and g.token <> "" and apiSignedOut(apiResult(reply.code, reply.text)) then m.global.signedOut = true
    return reply
end function

' The certificate kept, a whole PEM, and each address's last Health
' verdict, which only a reply the app cannot use reads.
function keptTrust() as object
    return { cert: m.global.serverCert, proofs: m.global.proofs }
end function

' Asks the scene to find the server by its id when trustAsks says so, and
' waits for the one running or just run: whether it found the server.
function rediscover(since as integer) as boolean
    port = CreateObject("roMessagePort")
    m.global.observeFieldScoped("rediscovered", port)
    found = m.global.rediscovered
    if trustAsks(since, found, CreateObject("roDateTime").AsSeconds())
        m.global.rediscover = { since: since }
        msg = Wait(limitWaitMs("rediscover"), port)
        while msg <> invalid and msg.getData().gen = since
            msg = Wait(limitWaitMs("rediscover"), port)
        end while
        found = { found: false }
        if msg <> invalid then found = msg.getData()
    end if
    m.global.unobserveFieldScoped("rediscovered")
    if found.found then m.globals = invalid
    return found.found
end function

' Whether Health at base answers the server's id, asked without the token.
function healthProves(base as string) as boolean
    g = taskGlobals()
    return trustSame(trustHealth(base, g.trust, limitWaitMs("discovered")), g.serverId)
end function

function attempt(req as object) as object
    xfer = transfer(req.path)
    xfer.AddHeader("Accept", "application/json")
    xfer.SetRequest(req.method)
    if req.method = "POST" or req.method = "PUT"
        xfer.AddHeader("Content-Type", "application/json")
        reply = finish(xfer, xfer.AsyncPostFromString(req.body), limitWaitMs("request"))
    else
        reply = finish(xfer, xfer.AsyncGetToString(), req.waitMs)
    end if
    return reply
end function

' Every page of a listing from offset, as one result whose data is the
' items; a max above zero stops after the page that reaches it, with
' nextOffset that of the rows that remain, else invalid; total is the page's
' own, for the lists that carry one.
function sendAll(op as string, params as object, query as object, max = 0 as integer, offset = 0 as dynamic) as object
    items = []
    total = invalid
    while offset <> invalid and (max = 0 or items.Count() < max)
        q = { limit: 200, offset: offset }
        q.Append(query)
        r = send(op, params, q)
        if not r.ok then return r
        items.Append(r.data.items)
        total = r.data.total
        offset = r.data.nextOffset
    end while
    return { ok: true, status: 200, data: items, nextOffset: offset, total: total, code: "", message: "" }
end function
