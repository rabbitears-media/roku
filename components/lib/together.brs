'' Watch together: a lobby of any number of members until one plays, then
' one shared state they all follow. sinceMs, throughout, is the time since
' the server's answer arrived.

' The one a details screen shows: the one this TV is in, else one open to
' join; invalid for none.
function togetherPick(items as object, me as string) as dynamic
    open = invalid
    for each w in items
        if w.status <> enumTogether().ended
            if togetherMember(w, me) <> invalid then return w
            if open = invalid then open = w
        end if
    end for
    return open
end function

' The one the Join banner offers: the newest, as the list comes, that this
' TV is not in and has not dismissed, keyed by id; invalid for none.
function togetherOffer(items as object, me as string, dismissed as object) as dynamic
    for each w in items
        if w.status <> enumTogether().ended and togetherMember(w, me) = invalid and not dismissed.DoesExist(w.id) then return w
    end for
    return invalid
end function

' The one the banner offers over view, the top view's subtype, "" for none;
' none over the player.
function togetherBannerFor(view as string, items as object, me as string, dismissed as object) as dynamic
    if view = "" or view = "PlayerView" then return invalid
    return togetherOffer(items, me, dismissed)
end function

' What key does to the Join banner: focus "join", "dismiss" or the "view"
' under it, act with "joinOffer" or "dismissOffer", "none" for a key it
' keeps, or "" for one it leaves to the view. From a view only Up reaches
' it, so it never takes focus by itself.
function togetherBannerKey(key as string, focused as boolean, onJoin as boolean, onDismiss as boolean) as string
    if not focused
        if key = "up" then return "join"
        return ""
    end if
    if key = "left" then return "join"
    if key = "right" then return "dismiss"
    if key = "down" or key = "back" then return "view"
    if key = "OK" and onJoin then return "joinOffer"
    if key = "OK" and onDismiss then return "dismissOffer"
    return "none"
end function

' Helga and Jason are in a Watch Together for Dune: each person in it once,
' whatever devices they are on.
function togetherBanner(w as object) as string
    names = []
    for each x in togetherPeople(w)
        names.Push(x.name)
    end for
    verb = " are"
    if names.Count() = 1 then verb = " is"
    return togetherList(names) + verb + " in a Watch Together for " + w.title + "."
end function

' Each person in it once, as the member they first joined as.
function togetherPeople(w as object) as object
    out = []
    seen = {}
    for each x in w.members
        if not seen.DoesExist(x.accountId)
            seen.AddReplace(x.accountId, true)
            out.Push(x)
        end if
    end for
    return out
end function

' Where Join goes: the title's details.
function togetherDetails(w as object) as object
    if w.kind = enumKinds().video then return { to: "details", view: "VideoView", video: { id: w.itemId } }
    return { to: "details", item: { id: w.itemId, kind: w.kind } }
end function

' Helga, Jason and Wren.
function togetherList(names as object) as string
    if names.Count() < 2 then return names.Join("")
    first = []
    for i = 0 to names.Count() - 2
        first.Push(names[i])
    end for
    return first.Join(", ") + " and " + names.Peek()
end function

' The member this TV is: one profile may watch with itself on two devices,
' and this TV is then only the member the server marks as this device.
function togetherMember(w as object, accountId as string) as dynamic
    for each x in w.members
        if x.accountId = accountId and not togetherElsewhere(x) then return x
    end for
    return invalid
end function

function togetherElsewhere(x as object) as boolean
    return x.thisDevice <> invalid and x.thisDevice = false
end function

' A member as the chip and the lines name them: someone else by name, the
' profile's other device by that device's name.
function togetherName(x as object, me as string) as string
    if x.accountId = me then return x.deviceName
    return x.name
end function

' The members other than this TV, by name, earliest first.
function togetherOthers(w as object, me as string) as object
    names = []
    for each x in w.members
        if x.accountId <> me or togetherElsewhere(x) then names.Push(togetherName(x, me))
    end for
    return names
end function

' The player's chip: In sync with Helga and Jason, or alone in it Watch
' Together.
function togetherSync(w as object, me as string) as string
    others = togetherOthers(w, me)
    if others.Count() = 0 then return "Watch Together"
    return "In sync with " + togetherList(others)
end function

' The lobby's heading: Watch Together · 3 here.
function togetherHere(w as object) as string
    return "Watch Together · " + w.members.Count().ToStr() + " here"
end function

' The lobby's chips: each member's name, this TV's as You.
function togetherChips(w as object, me as string) as object
    names = []
    for each x in w.members
        if x.accountId = me and not togetherElsewhere(x) then names.Push("You") else names.Push(togetherName(x, me))
    end for
    return names
end function

' A member's picture as uiAvatar takes it: the member itself, with the
' color and Gravatar the server states for it; from a server that states
' none, the profile it is in profiles, the household's, else its name alone.
function togetherFace(x as object, profiles as object) as object
    if x.color <> invalid then return x
    for each p in profiles
        if p.id = x.accountId then return p
    end for
    return { name: x.name }
end function

' The leave dialog's line: Helga and Jason are still watching Dune.
function togetherStill(w as object, me as string) as string
    others = togetherOthers(w, me)
    verb = " are"
    if others.Count() = 1 then verb = " is"
    return togetherList(others) + verb + " still watching " + w.title + "."
end function

' Whether Back in the player asks before leaving: only once its stream
' plays, while anyone else is in it.
function togetherAsksToLeave(open as boolean, w as dynamic, me as string) as boolean
    return open and w <> invalid and togetherOthers(w, me).Count() > 0
end function

' The leave dialog, { title, message, options }: Keep watching first, so
' that it has focus.
function togetherLeaveMenu(w as object, me as string) as object
    return {
        title: "Leaving the player"
        message: togetherStill(w, me)
        options: [{ key: "stay", label: "Keep watching", checked: false, disabled: false }, { key: "leave", label: "Leave Watch Together", checked: false, disabled: false }, { key: "end", label: "End for all", labelTone: "bad", checked: false, disabled: false }]
    }
end function

' The scope the leave dialog's option leaves with: "self" for this TV,
' "everyone" only for End for all; invalid to keep watching.
function togetherLeaveScope(key as string) as dynamic
    if key = "leave" then return "self"
    if key = "end" then return "everyone"
    return invalid
end function

' What the router leaves for a details view it drops or covers while this
' TV is in w: { leaveTogether, leaveScope } for this TV alone; invalid for
' none.
function togetherLeaving(w as dynamic, me as string) as dynamic
    if w = invalid or togetherMember(w, me) = invalid then return invalid
    return { leaveTogether: w.id, leaveScope: "self" }
end function

' The leaveWatchTogether call, { op, params, query }, for what a leaving
' view held, { leaveTogether, leaveScope }; invalid for none.
function togetherLeaveCall(held as object) as dynamic
    if held.leaveTogether = invalid then return invalid
    return { op: "leaveWatchTogether", params: { watchTogetherId: held.leaveTogether }, query: { scope: held.leaveScope } }
end function

' What a member's player does with an answer, now invalid for a 404: close,
' then show notice, once it has ended; else play on, noting who left since
' was.
function togetherOutcome(was as object, now as dynamic, me as string) as object
    if now = invalid then return { close: true, notice: "" }
    if now.status = enumTogether().ended
        by = ""
        if now.endedByName <> invalid and now.endedById <> me then by = now.endedByName + " ended Watch Together"
        return { close: true, notice: by }
    end if
    here = {}
    for each x in now.members
        here.AddReplace(x.accountId + x.deviceName, true)
    end for
    gone = []
    for each x in was.members
        if not here.DoesExist(x.accountId + x.deviceName) and (x.accountId <> me or togetherElsewhere(x)) then gone.Push(togetherName(x, me))
    end for
    left = ""
    if gone.Count() > 0 then left = togetherList(gone) + " left"
    return { close: false, notice: left }
end function

' none; join while open to this TV; lobby while this TV waits in it for a
' play; joined once it started.
function togetherStage(w as dynamic, me as string) as string
    if w = invalid or w.status = enumTogether().ended then return "none"
    if togetherMember(w, me) = invalid then return "join"
    if w.started then return "joined"
    return "lobby"
end function

' The call a details view's Watch Together row id makes for its title
' item, w the one it shows: { kind, op, params, query, body }, kind
' the answer's as togetherAsk takes it; invalid for any other id. Leave
' leaves this TV alone.
function togetherAction(id as string, w as dynamic, item as dynamic) as dynamic
    if id = "together" then return { kind: "act", op: "openWatchTogether", params: {}, query: {}, body: { itemId: item.id } }
    if id = "join" then return { kind: "act", op: "joinWatchTogether", params: { watchTogetherId: w.id }, query: {}, body: invalid }
    if id = "leave" then return { kind: "gone", op: "leaveWatchTogether", params: { watchTogetherId: w.id }, query: { scope: "self" }, body: invalid }
    return invalid
end function

' The rows of Watch together in a details page's More menu, as { id, label },
' at this TV's stage: open one, join the opener's, or leave the one it is in.
function togetherMenuRows(w as dynamic, me as string) as object
    stage = togetherStage(w, me)
    if stage = "none" then return [{ id: "together", label: "Watch Together" }]
    if stage = "join" then return [{ id: "join", label: "Join " + togetherName(w.members[0], me) }]
    return [{ id: "leave", label: "Leave" }]
end function

' Milliseconds until the answer's change takes effect, sinceMs after it
' arrived, on the server's clock less oneWayMs, half the quickest round
' trip, the time the answer took to arrive; zero or less once it has.
' Server instants may pass 32 bits, so only their difference is used.
function togetherDue(w as object, sinceMs as integer, oneWayMs as dynamic) as dynamic
    return w.effectiveAtMs - w.serverTimeMs - oneWayMs - sinceMs
end function

' The shared position: as of the latest change, advancing from its
' instant while playing; a hold's own position while one is in progress.
function togetherExpected(w as object, sinceMs as integer, oneWayMs = 0 as dynamic) as dynamic
    if w.hold <> invalid then return w.hold.positionMs
    past = -togetherDue(w, sinceMs, oneWayMs)
    if w.playing and past > 0 then return w.effectivePositionMs + past
    return w.effectivePositionMs
end function

' How far off the shared position a player may drift before it seeks:
' every seek on a transcoded stream flushes its buffer and may restart
' the server's encoder, so a transcode is left wider than a file read
' as is. A hold waits on the exact frame, whatever the stream.
function togetherAllowance(stream as dynamic, held = false as boolean) as integer
    if held then return 500
    if type(stream) = "roAssociativeArray" and type(stream.entry) = "roAssociativeArray"
        if stream.entry.verdict = enumVerdicts().videoTranscode or stream.entry.verdict = enumVerdicts().audioTranscode then return 3000
    end if
    return 500
end function

' How far from a seek's target a player may land and count as on it: a
' file played as stored lands on the keyframe before the target. Also the
' furthest ahead a playing player waits to be caught up.
function togetherReachMs() as integer
    return 20000
end function

' What a member's player does to follow the shared state: wait waitMs for
' a change still ahead, else play or pause to match it and seek to seekMs
' (else -1) when more than allowMs off. A seek plays even a paused Video
' node, so every seek is a hold, a pause once the seek plays.
'
' A seek may land early, so none is repeated. Paused, a player that sought
' soughtMs stays where that landed. Playing, a player ahead pauses for
' waitMs to be caught up, and one behind seeks ahead of the shared
' position, aimMs, to wait where it lands: further ahead on each of three
' tries, tries counting them, after which it plays where it is.
function togetherFollow(w as object, sinceMs as integer, oneWayMs as dynamic, paused as boolean, atMs as integer, allowMs = 500 as integer, soughtMs = -1 as dynamic, tries = 0 as integer) as object
    ' Quoted keys and AddReplace keep their case; unquoted or dot-assigned ones lowercase.
    r = { "play": false, "pause": false, "seekMs": -1, "waitMs": 0, "hold": false, "aimMs": -1, "tries": tries }
    if w.status = enumTogether().ended then return r
    due = togetherDue(w, sinceMs, oneWayMs)
    if due > 0
        r.AddReplace("waitMs", due)
        return r
    end if
    expected = togetherExpected(w, sinceMs, oneWayMs)
    off = atMs - expected
    if not w.playing
        r.pause = not paused
        if Abs(off) <= allowMs or (soughtMs = expected and Abs(off) <= togetherReachMs()) then return r
        r.pause = false
        r.hold = true
        r.AddReplace("seekMs", expected)
        r.AddReplace("aimMs", expected)
        return r
    end if
    if Abs(off) <= allowMs
        r.play = paused
        r.tries = 0
        return r
    end if
    if off > 0 and off <= togetherReachMs()
        r.pause = not paused
        r.AddReplace("waitMs", off)
        return r
    end if
    if tries >= 3
        r.play = paused
        return r
    end if
    r.hold = true
    r.AddReplace("seekMs", expected + (4000 << tries))
    r.AddReplace("aimMs", expected)
    r.tries = tries + 1
    return r
end function

' Whether the viewer's own play, pause or seek is sent; a player that only
' follows the shared state, or meets a change still ahead, sends nothing.
' Nearer than 2 seconds, or than the drift allowance in force if wider, is
' the player catching up, not a seek.
function togetherLocal(w as object, sinceMs as integer, oneWayMs as dynamic, paused as boolean, atMs as integer, allowMs = 500 as integer) as boolean
    if w.status = enumTogether().ended or togetherDue(w, sinceMs, oneWayMs) > 0 then return false
    seekMs = 2000
    if allowMs > seekMs then seekMs = allowMs
    return w.playing = paused or Abs(atMs - togetherExpected(w, sinceMs, oneWayMs)) > seekMs
end function

' The state Play or Pause sends in a hold, which cancels the start for
' everyone: paused on the hold's frame. invalid outside a hold.
function togetherCancel(w as dynamic) as dynamic
    if w = invalid or w.hold = invalid then return invalid
    return { "playing": false, "positionMs": w.hold.positionMs }
end function

' The sync_jump event a seek to seekMs reports, from atMs with the shared
' position at aimMs.
function togetherJump(seekMs as dynamic, atMs as integer, aimMs as dynamic) as object
    return { "kind": "sync_jump", "positionMs": seekMs, "driftMs": atMs - aimMs }
end function

' Helga paused, while another member's pause holds.
function togetherPausedBy(w as object, me as string) as string
    if w.playing or w.pausedById = invalid or w.pausedById = me or w.pausedByName = invalid then return ""
    return w.pausedByName + " paused"
end function

' Whether the shared state plays or holds playback for everyone to be ready.
function togetherActive(w as object) as boolean
    return w.playing or w.hold <> invalid
end function

' Whether this TV, a member not in the player, opens it: the shared state
' turns to playing or to a hold, or this TV joins or first sees one that does.
function togetherStarts(was as dynamic, now as object, me as string) as boolean
    if not togetherActive(now) or togetherMember(now, me) = invalid then return false
    if was = invalid or was.id <> now.id or not togetherActive(was) then return true
    return togetherMember(was, me) = invalid
end function

' Whether Play together's answer now opens the player, was the state
' before it: only when it was already playing or holding and still is.
' One that turned to playing or to a hold opens it through togetherStarts,
' so it never opens twice.
function togetherReopens(was as dynamic, now as dynamic) as boolean
    return was <> invalid and togetherActive(was) and now <> invalid and togetherActive(now)
end function

' What this TV tells the server of itself in a hold: starting while its
' stream is not yet asked for, ready once the Video node is paused, no longer
' held to pause, on the hold's frame or where its seek to that frame,
' soughtMs, landed, else buffering.
function togetherStatus(open as boolean, state as string, held as boolean, atMs as integer, holdMs as integer, soughtMs = -1 as dynamic) as string
    if not open then return enumReadiness().starting
    off = Abs(atMs - holdMs)
    if state = "paused" and not held and (off <= 500 or (soughtMs = holdMs and off <= togetherReachMs())) then return enumReadiness().ready
    return enumReadiness().buffering
end function

' The readiness this TV reports in w's hold, { key, body }, as
' togetherStatus says it; invalid with no hold, or when reported, the key
' last sent, already says it, so each status is sent once.
function togetherReadiness(w as dynamic, reported as string, open as boolean, state as string, held as boolean, atMs as integer, soughtMs = -1 as dynamic) as dynamic
    if w = invalid or w.hold = invalid then return invalid
    status = togetherStatus(open, state, held, atMs, w.hold.positionMs, soughtMs)
    if w.hold.id + status = reported then return invalid
    return { key: w.hold.id + status, body: { "holdId": w.hold.id, "status": status } }
end function

' The waiting list's rows, { text, detail, mark, dim }: a device's name, its
' status in words, its mark (ring, spin or ready) and whether the row is
' dimmed. done shows everyone ready, as the card does for the moment before
' playback starts.
function togetherWaitRows(hold as object, done as boolean) as object
    details = { opening: "(opening the player)", starting: "(starting the stream)", buffering: "(buffering)", ready: "(ready)", not_responding: "(not responding)" }
    marks = { opening: "ring", starting: "spin", buffering: "spin", ready: "ready", not_responding: "ring" }
    rows = []
    for each d in hold.devices
        status = d.status
        if done then status = enumReadiness().ready
        text = d.name
        if d.deviceName <> invalid then text = text + " · " + d.deviceName
        rows.Push({ text: text, detail: details[status], mark: marks[status], dim: status = enumReadiness().notResponding })
    end for
    return rows
end function

' What the waiting card does as w's hold ends: "finish", showing everyone
' ready and fading as playback starts, else "remove" at once, as for a
' cancel.
function togetherWaitEnd(w as object) as string
    if w.playing then return "finish"
    return "remove"
end function

' An answer older than the state already taken, which polls crossing an
' action's answer can bring.
function togetherStale(was as dynamic, now as object) as boolean
    return was <> invalid and was.id = now.id and now.version < was.version
end function

' What a poll or an action tells the server this TV needs, so it leads no
' further ahead than the slowest member: tripMs, the latest round trip of a
' request that was not held (negative before one), and the least a Roku's
' player takes to start on time. Nothing before a round trip is measured,
' for which the server leads the full second.
function togetherReport(tripMs as integer) as object
    r = {}
    if tripMs < 0 then return r
    r.AddReplace("rttMs", tripMs)
    r.AddReplace("floorMs", 600)
    return r
end function

' query with what op tells the server this TV needs, as togetherReport;
' a readiness report is not a held poll, so carries none.
function togetherAskQuery(op as string, query as object, tripMs as integer) as object
    if op = "reportWatchTogetherReadiness" then return query
    report = togetherReport(tripMs)
    for each key in report
        query.AddReplace(key, report[key])
    end for
    return query
end function

' Whether the next poll goes at once: after a change, and after a held poll
' that ran out its hold, so no change falls in a gap nobody listens in. A
' failure, or an unchanged answer that came back quick, waits for the tick.
function togetherAsksAgain(answered as boolean, changed as boolean, quick as boolean, tripMs as integer) as boolean
    if not answered then return false
    return changed or (not quick and tripMs >= 1000)
end function

' How long after the last request the next poll waits, from the wait before:
' none after an answer, so the next tick polls; a second after a failure,
' doubled for each failure in a row up to 30 seconds, as live events back off.
function togetherRetryMs(waitMs as integer, answered as boolean) as integer
    if answered then return 0
    if waitMs < 1000 then return 1000
    if waitMs >= 15000 then return 30000
    return waitMs * 2
end function
