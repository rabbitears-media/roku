' The one owner of the queue, so its writes keep their order. An ApiTask
' hands it a write as submit, { id, op, params, query, body, acting }, and
' waits for ack, { id, result }, which comes once the write is kept in the
' registry. What is kept goes to the server a second after the last write,
' at launch, once a token is back or the server is found again, and every
' 30 seconds while the server is out of reach. command { op: "settle", id } sends what waits and then
' acks, before a sign-out or a lock; { op: "drop" } forgets it; { op: "keep",
' writes } writes each [key, value] to the registry, "" deleting its key,
' and flushes, off the render thread. pending is the
' entries, which reads show over the server's answers; notice is what the
' screen says of a write the server rejected, or of every write once the
' server replays nothing from this build.
sub init()
    m.top.functionName = "work"
end sub

sub work()
    m.port = CreateObject("roMessagePort")
    m.top.observeField("submit", m.port)
    m.top.observeField("command", m.port)
    m.global.observeField("token", m.port)
    m.global.observeField("rediscovered", m.port)
    m.clock = CreateObject("roTimespan")
    m.registry = registryOpen()
    ' What the screen says once the server replays nothing from this build,
    ' which stops sending until the app starts again; "" until then.
    m.unsupported = ""
    m.settles = []
    m.due = -1
    m.state = queueLoad(m.registry.Read("queue"))
    if m.state.lost
        save()
        m.top.notice = "Some changes made offline were lost."
    end if
    m.top.pending = m.state.entries
    schedule(0)
    while true
        waitMs = 0
        if m.due >= 0 then waitMs = m.due - m.clock.TotalMilliseconds()
        if m.due >= 0 and waitMs < 1 then waitMs = 1
        msg = Wait(waitMs, m.port)
        ' An error is reported and the loop goes on, or every later write would wait in vain.
        try
            if msg <> invalid then handle(msg)
            if m.settles.Count() > 0 or (m.due >= 0 and m.clock.TotalMilliseconds() >= m.due) then flush()
        catch e
            m.global.clientError = { context: "sync.queue", message: e.message, detail: "" }
        end try
        for each id in m.settles
            m.top.ack = { id: id, result: {} }
        end for
        m.settles = []
    end while
end sub

' Never sends, so it may run while a batch is out.
sub handle(msg as object)
    if Type(msg) <> "roSGNodeEvent" then return
    data = msg.getData()
    field = msg.getField()
    if field = "submit"
        m.top.ack = { id: data.id, result: keep(data) }
    else if field = "command" and data.op = "settle"
        m.settles.Push(data.id)
    else if field = "command" and data.op = "drop"
        m.state.entries = []
        save()
    else if field = "command" and data.op = "keep"
        for each w in data.writes
            if w[1] = "" then m.registry.Delete(w[0]) else m.registry.Write(w[0], w[1])
        end for
        m.registry.Flush()
    else if field = "token" and data <> ""
        schedule(0)
    else if field = "rediscovered" and data.found = true
        schedule(0)
    end if
end sub

function keep(submit as object) as object
    ' What waits for another server is not this one's to send.
    if not ours() then m.state = { server: "", seq: 0, entries: [] }
    m.state.server = trustIdentity(m.global.server, m.global.serverId)
    m.state.seq = m.state.seq + 1
    m.state.entries.Push(queueEntry(submit, LCase(CreateObject("roDeviceInfo").GetRandomUUID()), m.state.seq, CreateObject("roDateTime").ToISOString()))
    if not queueFits(m.state)
        m.state.entries.Pop()
        message = "Too many changes are waiting for the server. Try again once it's back."
        m.top.notice = message
        return { ok: false, status: 0, data: invalid, code: "queue_full", message: message }
    end if
    save()
    schedule(1000)
    ' Kept, and shown over reads, but not sent: the screen says why.
    if m.unsupported <> "" then m.top.notice = m.unsupported
    return { ok: true, status: 202, data: invalid, code: "", message: "" }
end function

sub schedule(ms as integer)
    if m.state.entries.Count() = 0 then return
    at = m.clock.TotalMilliseconds() + ms
    if m.due < 0 or at < m.due then m.due = at
end sub

sub save()
    if m.state.entries.Count() = 0 then m.registry.Delete("queue") else m.registry.Write("queue", queueSaved(m.state))
    m.registry.Flush()
    m.top.pending = m.state.entries
end sub

' Whether what is kept waits for this server: filed under its base, or
' under its id once known, so a new address of the same server keeps it,
' as does the https base a plain HTTP one moves to.
function ours() as boolean
    if m.state.server = m.global.server or trustUpgrade(m.state.server, {}) = m.global.server then return true
    return m.global.serverId <> "" and m.state.server = m.global.serverId
end function

' Sends batches in order until the queue is empty or one goes unanswered.
' Once any write left it, views read again what the server now holds.
sub flush()
    m.due = -1
    if m.state.entries.Count() = 0 or m.unsupported <> "" or m.global.token = "" then return
    if not ours()
        m.state.entries = []
        save()
        return
    end if
    limit = queueBatchLimit()
    removed = false
    rejected = false
    while m.state.entries.Count() > 0
        batch = queueBatch(m.state.entries, limit)
        out = queueAnswer(batch.actions, replay(batch))
        if out.remove.Count() > 0
            forget(out.remove)
            removed = true
        end if
        for each t in out.tell
            tell(t)
            rejected = true
        end for
        if out.stop = enumQueueStops().single then limit = 1
        if out.stop = enumQueueStops().unsupported
            m.unsupported = queueUnsupportedNotice(queueReplayVersion(), serverVersion())
            m.top.notice = m.unsupported
        end if
        if out.stop = enumQueueStops().offline then schedule(30000)
        if out.stop <> enumQueueStops().done and out.stop <> enumQueueStops().single then exit while
    end while
    ' Reads now ask the server, as the overlay no longer stands in; the
    ' views already show what it took, and hear what the server derived
    ' from it as its event, so only one it refused has them read again.
    if removed then m.global.cacheExpired = CreateObject("roDateTime").AsSeconds()
    if rejected then m.global.stateVersion = m.global.stateVersion + 1
end sub

' The server's answer to one batch.
function replay(batch as object) as object
    return ask({ op: "replaySyncActions", params: {}, query: {}, body: batch })
end function

' The server's own version, the newest it replays, or "" when it does not say.
function serverVersion() as string
    r = ask({ op: "getHealth", params: {}, query: {}, body: invalid })
    if r.ok and Type(r.data) = "roAssociativeArray" and GetInterface(r.data.version, "ifString") <> invalid then return r.data.version
    return ""
end function

' The server's answer to request, through an ApiTask; writes kept while it
' is out join the queue behind it.
function ask(request as object) as object
    t = CreateObject("roSGNode", "ApiTask")
    t.observeField("response", m.port)
    t.request = request
    t.control = "run"
    r = { ok: false, status: 0, data: invalid, code: enumAppErrors().network, message: "" }
    msg = Wait(limitWaitMs("replay"), m.port)
    while msg <> invalid
        if Type(msg) = "roSGNodeEvent" and msg.getField() = "response"
            r = msg.getData()
            exit while
        end if
        handle(msg)
        msg = Wait(limitWaitMs("replay"), m.port)
    end while
    t.unobserveField("response")
    return r
end function

sub forget(ids as object)
    gone = {}
    for each id in ids
        gone[id] = true
    end for
    kept = []
    for each e in m.state.entries
        if not gone.DoesExist(e.id) then kept.Push(e)
    end for
    m.state.entries = kept
    save()
end sub

sub tell(t as object)
    if queueClientBug(t.code) then m.global.clientError = { context: "sync.replay", message: t.op + " was rejected as " + t.code, detail: "" }
    m.top.notice = queueNotice(t.op)
end sub
