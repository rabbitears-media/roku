' Writes that wait for the server, each kept as an entry, { id, seq, op,
' params, query, body, acting, at }, sent in seq order through
' replaySyncActions, and shown at once over what the server answers until
' it is answered. acting is the active profile; params keeps the call's
' own, and kind for a favorite.

' Every op the app queues: atIn, where it takes the instant the change was
' made, which the server orders writes by ("query", "body" or ""); notice,
' what the screen names when the server rejects it; overlay, the change it
' shows over reads until it is answered. Queued ops are told apart only
' through this table.
function queueOps() as object
    return {
        putFavorite: { atIn: "query", notice: "a favorite", overlay: "star" }
        deleteFavorite: { atIn: "query", notice: "a favorite", overlay: "unstar" }
        putWatchState: { atIn: "body", notice: "watch progress", overlay: "mark" }
        putWatchStates: { atIn: "body", notice: "watch progress", overlay: "marks" }
        dismissWatchState: { atIn: "query", notice: "watch progress", overlay: "dismiss" }
        putYouTubeChannelWatchState: { atIn: "body", notice: "watch progress", overlay: "channel" }
        setProfilePreferences: { atIn: "", notice: "profile settings", overlay: "preferences" }
    }
end function

' op's entry in ops, queueOps(), or one for an op this build does not queue.
function queueOp(op as string, ops as object) as object
    o = ops[op]
    if o = invalid then return { atIn: "", notice: "a change", overlay: "" }
    return o
end function

' Whether op waits for what is queued to be sent first: a sign-out, and
' the lock at Who's watching, after which the server refuses the writes of
' a profile with a PIN.
function queueSettles(op as string) as boolean
    return op = "signOut" or op = "lockDevice"
end function

' The apiVersion a batch carries, which a server replays only from its
' syncAPIMin to its own version: the oldest server release whose queued
' requests have the shapes, and the behavior, this build relies on.
' tests/replay.test.mjs holds queueReplayFingerprint() to those shapes in
' openapi.yaml; a change to one raises this to the spec's info.version.
function queueReplayVersion() as string
    return "0.60.0"
end function

' The hash tests/replay.test.mjs computes over the queued requests' shapes
' in openapi.yaml.
function queueReplayFingerprint() as string
    return "733ecdccceed4fe7c0213bc12de2dbd21714023c86b234f08042f518fbd4ab93"
end function

' The most the registry keeps of the queue, in bytes of its JSON: a
' quarter of the 32 KB a channel has.
function queueBytes() as integer
    return 8192
end function

' SyncActionBatch's maxItems.
function queueBatchLimit() as integer
    return 100
end function

function queueEntry(submit as object, id as string, seq as integer, at as string) as object
    e = { id: id, seq: seq, op: submit.op, params: submit.params, query: submit.query, acting: submit.acting, at: at }
    if submit.body <> invalid then e.body = submit.body
    return e
end function

' The SyncAction that replays an entry, its at in the call too.
function queueSyncAction(e as object) as object
    query = {}
    query.Append(e.query)
    body = e.body
    where = queueOp(e.op, queueOps()).atIn
    if where = "query" then query.AddReplace("at", e.at)
    if where = "body"
        body = {}
        body.Append(e.body)
        body.AddReplace("at", e.at)
    end if
    req = apiRequest(e.op, e.params, query)
    a = { id: e.id, seq: e.seq, operationId: e.op, method: req.method, path: Mid(req.path, Len("/api/v2") + 1), actingProfileId: e.acting, at: e.at, touched: [] }
    if body <> invalid then a.body = body
    return a
end function

' The oldest entries, at most limit, as a SyncActionBatch.
function queueBatch(entries as object, limit as integer) as object
    actions = []
    for each e in entries
        if actions.Count() < limit then actions.Push(queueSyncAction(e))
    end for
    return { apiVersion: queueReplayVersion(), actions: actions }
end function

' What a replaySyncActions reply r to the actions sent settles: { remove,
' the ids answered, tell, [{ op, code }] for those rejected, stop }. stop is
' "" when every action was answered; "offline" when the server answered
' none or stopped short, or answered one with a result other than accepted
' or rejected, the rest going again later in order; "single" when
' it refused the batch whole, to send again one at a time, an action
' refused alone being dropped; "unsupported" when it replays nothing from
' this build; "refused" when it refused the device.
function queueAnswer(actions as object, r as object) as object
    out = { remove: [], tell: [], stop: enumQueueStops().done }
    if r.status = 400 or r.status = 413
        if actions.Count() > 1
            out.stop = enumQueueStops().single
        else
            out.remove.Push(actions[0].id)
            out.tell.Push({ op: actions[0].operationId, code: r.code })
        end if
        return out
    end if
    if not r.ok or Type(r.data) <> "roAssociativeArray" or Type(r.data.results) <> "roArray"
        out.stop = enumQueueStops().offline
        if r.status = 401 then out.stop = enumQueueStops().refused
        return out
    end if
    answered = {}
    for each x in r.data.results
        if x.code <> invalid and x.code = "unsupported_version"
            out.stop = enumQueueStops().unsupported
            return out
        end if
        answered[LCase(x.id)] = x
    end for
    for each a in actions
        x = answered[LCase(a.id)]
        ' A result this build does not know waits, as unanswered, in order.
        if x = invalid or (x.result <> "accepted" and x.result <> "rejected")
            out.stop = enumQueueStops().offline
            return out
        end if
        out.remove.Push(a.id)
        if x.result = "rejected" then out.tell.Push({ op: a.operationId, code: x.code })
    end for
    return out
end function

' What the screen says when the server rejected op.
function queueNotice(op as string) as string
    return "Couldn't save " + queueOp(op, queueOps()).notice + "."
end function

' What the screen says when the server replays nothing from this build, by
' which side is older, naming both versions when the server said its own:
' mine is the apiVersion its batches carry, server the server's own, the
' newest it replays, or "" when it did not say.
function queueUnsupportedNotice(mine as string, server as string) as string
    if server = "" then return "Update this app to keep this device in sync."
    if queueNewer(mine, server) then return "Update the Rabbit Ears server to keep this device in sync. The server runs Rabbit Ears " + server + "; this app needs " + mine + " or later."
    return "Update this app to keep this device in sync. The server runs Rabbit Ears " + server + "; this app was built for " + queueApiVersion() + "."
end function

' Whether version a is above b, by major, minor and patch as numbers.
function queueNewer(a as string, b as string) as boolean
    x = a.Split(".")
    y = b.Split(".")
    for i = 0 to 2
        p = 0
        q = 0
        if i < x.Count() then p = x[i].ToInt()
        if i < y.Count() then q = y[i].ToInt()
        if p <> q then return p > q
    end for
    return false
end function

' Whether a rejection's code means this app sent what it should not, which
' is reported as its own error.
function queueClientBug(code as dynamic) as boolean
    if code = invalid then return false
    return code = "not_replayable" or code = "bad_request"
end function

function queueSaved(state as object) as string
    return FormatJson({ server: state.server, seq: state.seq, entries: state.entries })
end function

' The state kept, lost when it could not be read.
function queueLoad(text as string) as object
    none = { server: "", seq: 0, entries: [], lost: false }
    if text = "" then return none
    p = ParseJson(text)
    if Type(p) <> "roAssociativeArray" or Type(p.entries) <> "roArray"
        none.lost = true
        return none
    end if
    return { server: p.server, seq: p.seq, entries: p.entries, lost: false }
end function

function queueFits(state as object) as boolean
    return Len(queueSaved(state)) <= queueBytes()
end function

' r, a read's apiResult, with the entries waiting shown over it: the
' favorites, watch states, videos' marks and profile preferences they
' change. A watch state the server has yet to make answers as made. Marks
' a show or season stands for reach only its own state; active is the
' profile the videos' marks are of.
' shortcut: Home's rows and show progress, which the server derives, show a
' write only once it is sent; showing them sooner takes a local replica.
function queueOverlay(op as string, params as object, query as object, r as object, entries as object, active as string) as object
    if entries.Count() = 0 then return r
    name = LCase(op)
    if name = "getwatchstate" and r.status = 404
        s = { itemId: params.itemId, watched: false, positionMs: 0, playCount: 0 }
        if queueMark(s, params.itemId, invalid, params.profileId, entries) then return { ok: true, status: 200, data: s, code: "", message: "" }
        return r
    end if
    if name = "getfavorite" then return queueFavorite(r, params.profileId, params.itemId, entries)
    if not r.ok or r.data = invalid then return r
    last = name.Left(4) = "list" and r.data.nextOffset = invalid
    if name = "listfavorites"
        queueFavorites(r.data.items, params.profileId, query.kind, entries, last)
    else if name = "listwatchstates"
        queueStates(r.data.items, params.profileId, entries, last)
    else if name = "getwatchstate"
        queueMark(r.data, params.itemId, invalid, params.profileId, entries)
    else if name = "listyoutubevideos"
        for each v in r.data.items
            queueMark(v, v.id, v.channelId, active, entries)
        end for
    else if name = "getyoutubevideo"
        queueMark(r.data, r.data.id, r.data.channelId, active, entries)
    else if name = "getme"
        queuePreferences(r.data.profiles, entries)
    end if
    return r
end function

' Applies to state, the watch state of itemId, a video's of channelId, the
' marks profileId's entries make; whether any did. The server stamps every
' mark as the latest play, which libraryNextEpisode reads. A marked state
' drops the server's watchStep, which predates the mark, so its step is
' read from the state as from a server that sends none.
function queueMark(state as object, itemId as string, channelId as dynamic, profileId as string, entries as object) as boolean
    applied = false
    ops = queueOps()
    for each e in entries
        change = queueOp(e.op, ops).overlay
        mine = e.params.profileId = profileId
        if mine and change = "mark" and e.params.itemId = itemId
            state.watched = e.body.watched
            state.positionMs = 0
            if e.body.positionMs <> invalid then state.positionMs = e.body.positionMs
            state.lastPlayedAt = e.at
            applied = true
        else if mine and change = "marks" and queueHas(e.body.itemIds, itemId)
            state.watched = e.body.watched
            state.positionMs = 0
            state.lastPlayedAt = e.at
            applied = true
        else if mine and change = "dismiss" and e.params.itemId = itemId
            state.positionMs = 0
            applied = true
        else if mine and change = "channel" and channelId <> invalid and e.params.channelId = channelId
            state.watched = e.body.watched
            state.positionMs = 0
            applied = true
        end if
    end for
    if applied then state.Delete("watchStep")
    return applied
end function

function queueHas(ids as object, id as string) as boolean
    for each x in ids
        if x = id then return true
    end for
    return false
end function

' A listWatchStates page's states marked, and on the last page those the
' server has yet to make.
sub queueStates(items as object, profileId as string, entries as object, last as boolean)
    listed = {}
    for each s in items
        queueMark(s, s.itemId, invalid, profileId, entries)
        listed[s.itemId] = true
    end for
    if not last then return
    ops = queueOps()
    for each e in entries
        change = queueOp(e.op, ops).overlay
        ids = []
        if change = "mark" then ids = [e.params.itemId]
        if change = "marks" then ids = e.body.itemIds
        for each id in ids
            if e.params.profileId = profileId and not listed.DoesExist(id)
                s = { itemId: id, watched: false, positionMs: 0, playCount: 0 }
                queueMark(s, id, invalid, profileId, entries)
                items.Push(s)
                listed[id] = true
            end if
        end for
    end for
end sub

' A listFavorites page of kind, any when invalid: one unstarred leaves any
' page, and one starred joins the last.
sub queueFavorites(items as object, profileId as string, kind as dynamic, entries as object, last as boolean)
    ops = queueOps()
    for each e in entries
        change = queueOp(e.op, ops).overlay
        starred = change = "star"
        if (starred or change = "unstar") and e.params.profileId = profileId and (kind = invalid or e.params.kind = kind)
            at = -1
            for i = 0 to items.Count() - 1
                if items[i].itemId = e.params.itemId then at = i
            end for
            if not starred and at >= 0 then items.Delete(at)
            if starred and at < 0 and last then items.Push({ itemId: e.params.itemId, kind: e.params.kind, createdAt: e.at })
        end if
    end for
end sub

' A getFavorite answer r for itemId, as the last star or unstar of it
' waiting leaves it: found, or not found.
function queueFavorite(r as object, profileId as string, itemId as string, entries as object) as object
    last = invalid
    ops = queueOps()
    for each e in entries
        change = queueOp(e.op, ops).overlay
        if (change = "star" or change = "unstar") and e.params.profileId = profileId and e.params.itemId = itemId then last = e
    end for
    if last = invalid then return r
    if queueOp(last.op, ops).overlay = "unstar" then return apiResult(404, "")
    return { ok: true, status: 200, data: { itemId: itemId, kind: last.params.kind, createdAt: last.at }, code: "", message: "" }
end function

sub queuePreferences(profiles as object, entries as object)
    ops = queueOps()
    for each e in entries
        if queueOp(e.op, ops).overlay = "preferences"
            for each p in profiles
                if p.id = e.params.profileId then p.Append(e.body)
            end for
        end if
    end for
end sub
