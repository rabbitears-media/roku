' The server's live events as the TV follows them, and "Playing on": a
' title still playing on another device of the profile is asked about
' before it plays here. An event names a kind and ids; what changed is
' read again through the ordinary operations.

' The query of a poll from cursor, "" for a first one: a finished scan, a
' household's changed preferences and a move of a playlist's or collection's
' place are heard only by a client that names their kinds; so are requests',
' which it names only while a Requests screen shows.
function liveQuery(cursor as string, requests = false as boolean) as object
    query = { kinds: ["library", "household", "progress"] }
    if requests then query.kinds.Push("request")
    if cursor <> "" then query["after"] = cursor
    return query
end function

' What following does after one answer to listEvents, from state { cursor,
' waitMs }: the state to go on from; events to tell, invalid for none and
' empty for a resync, when everything loads again; waitMs before the next
' poll, which a failure doubles to 30 seconds; and done, for a device
' signed out or locked. Any other failure, a 4xx too, is tried again.
function liveStep(state as object, r as object) as object
    if r.ok
        events = invalid
        if r.data.events.Count() > 0 or r.data.resync then events = r.data.events
        return { state: { cursor: r.data.cursor, waitMs: 1000 }, events: events, waitMs: 0, done: false }
    end if
    return { state: { cursor: state.cursor, waitMs: limitBackoffMs(state.waitMs) }, events: invalid, waitMs: state.waitMs, done: apiSignedOut(r) or (r.status = 403 and apiLocked(r)) }
end function

' Whether a batch changes what every browsing view shows: only a resync.
' A scan, a station and a playlist reach the views by their own counters,
' watch changes only the views they touch, by liveWatched; a household's
' change the app reads /me for, and Watch together details asks about.
function liveMoves(events as object) as boolean
    return events.Count() = 0
end function

function liveWatchKind(kind as string) as boolean
    return kind = "watch_state" or kind = "progress" or kind = "playback"
end function

' What the scene holds for the views behind the player, the batches
' heard while it played as one: invalid for none, empty for a resync,
' which stays one, else every watch change and one event of each other
' kind, for the counters and asks a kind raises.
function liveHeld(held as dynamic, events as object) as object
    if events.Count() = 0 or (held <> invalid and held.Count() = 0) then return []
    out = []
    kinds = {}
    if held <> invalid then out = held
    for each e in out
        kinds[e.kind] = true
    end for
    for each e in events
        if liveWatchKind(e.kind) or not kinds.DoesExist(e.kind) then out.Push(e)
        kinds[e.kind] = true
    end for
    return out
end function

' What a batch moves of the profile's watch state, as { ids } keyed by the
' id of each title, playlist or collection; invalid for none. The server
' sends a profile only its own events, this device's playback too. A
' start moves nothing; a stop or a move naming no title has none to match.
function liveWatched(events as object) as dynamic
    ids = {}
    for each e in events
        id = invalid
        if e.kind = "watch_state"
            id = e.itemId
        else if e.kind = "progress"
            id = e.playlistId
            if id = invalid then id = e.collectionId
        else if e.kind = "playback" and e.change <> "started"
            id = e.itemId
        end if
        if id <> invalid then ids[id.ToStr()] = true
    end for
    if ids.Count() = 0 then return invalid
    return { ids: ids }
end function

' What a write this device made moves, from its request and the data the
' server answered: { kind, ids }, "watch" for the watch state of the
' titles, playlists, collections or channel named, "playlist" for a
' playlist's entries, and "state" for anything else a view may show, as a
' star or an audience.
function liveWrote(request as object, data as dynamic) as object
    kind = "watch"
    if request.load <> invalid
        ids = {}
        if request.load <> "markAll" then return { kind: "state", ids: ids }
        for each x in request.args.itemIds
            ids[x] = true
        end for
        return { kind: kind, ids: ids }
    end if
    op = request.op
    p = request.params
    id = invalid
    if op = "putWatchState" or op = "dismissWatchState"
        id = p.itemId
    else if op = "putYouTubeChannelWatchState"
        id = p.channelId
    else if op = "putPlaylistProgress" or op = "deletePlaylistProgress"
        id = p.playlistId
    else if op = "putCollectionProgress" or op = "deleteCollectionProgress"
        id = p.collectionId
    else if op = "addPlaylistEntry" or op = "addPlaylistEntries"
        kind = "playlist"
        id = p.playlistId
    else if op = "createPlaylist"
        kind = "playlist"
        id = data.id
    else
        return { kind: "state", ids: {} }
    end if
    ids = {}
    ids[id] = true
    return { kind: kind, ids: ids }
end function

' A batch less the server's echoes of this device's writes, which were
' told as they were made: a watch state, a place or a playlist naming an
' id wrote holds, keyed to the second it was written, no longer than
' limitSeconds("echo") before now. invalid when nothing is left, which is
' no resync.
function liveUnechoed(events as object, wrote as object, now as float) as dynamic
    if events.Count() = 0 then return events
    out = []
    for each e in events
        id = invalid
        if e.kind = "watch_state"
            id = e.itemId
        else if e.kind = "progress" or e.kind = "playlist"
            id = e.playlistId
            if id = invalid then id = e.collectionId
        end if
        if id <> invalid then id = id.ToStr()
        if id = invalid or not wrote.DoesExist(id) or now - wrote[id] > limitSeconds("echo") then out.Push(e)
    end for
    if out.Count() = 0 then return invalid
    return out
end function

' The ids of the titles, shows, playlists and collections a screen shows,
' by the id, itemId and showId of what its parts hold, however deep. Pass
' the parts that are shown, never a map of every state the profile has.
function liveIds(parts as dynamic) as object
    ids = {}
    liveCollect(parts, ids)
    return ids
end function

sub liveCollect(node as dynamic, ids as object)
    kind = Type(node)
    if kind = "roArray"
        for each x in node
            liveCollect(x, ids)
        end for
    else if kind = "roAssociativeArray"
        for each k in node
            v = node[k]
            if (k = "id" or k = "itemId" or k = "showId") and GetInterface(v, "ifString") <> invalid
                ids[v] = true
            else
                liveCollect(v, ids)
            end if
        end for
    end if
end sub

' Whether a watch change moves something shown, as liveIds gives it.
function liveTouches(change as dynamic, shown as object) as boolean
    if change = invalid then return false
    for each id in change.ids
        if shown.DoesExist(id) then return true
    end for
    return false
end function

' What a watch change moves in a list of titles, as the ids to keep: those
' of it that are shown, and, for any that is not, the list's shows, as it
' may be one of their episodes, which the list does not hold; invalid for
' none.
function liveDecorTouched(change as dynamic, shown as object, titles as object) as dynamic
    if change = invalid then return invalid
    named = {}
    unshown = false
    for each id in change.ids
        if shown.DoesExist(id) then named[id] = true else unshown = true
    end for
    if unshown
        for each t in titles
            if t.kind = enumKinds().show then named[t.id.ToStr()] = true
        end for
    end if
    if named.Count() = 0 then return invalid
    return named
end function

' What a list of titles reads after watch changes to touched, ids as
' liveIds gives them: { items, shows }, the titles whose watch states and
' the shows whose progress to read, an episode by its show too and a show
' by its episode; invalid past ten, for reading every state and every
' show's progress instead.
function liveDecorAsk(titles as object, touched as object) as dynamic
    ask = { items: [], shows: [] }
    shows = {}
    for each t in titles
        if t.showId <> invalid and touched.DoesExist(t.id.ToStr()) then shows[t.showId.ToStr()] = true
    end for
    for each t in titles
        id = t.id.ToStr()
        if touched.DoesExist(id) or shows.DoesExist(id) or (t.showId <> invalid and touched.DoesExist(t.showId.ToStr()))
            if t.kind = enumKinds().show then ask.shows.Push(id) else ask.items.Push(id)
        end if
    end for
    if ask.items.Count() + ask.shows.Count() > 10 then return invalid
    return ask
end function

' The places in titles of the rows a read of only items and shows, as
' liveDecorAsk gave them, changes; invalid when it read every state.
function liveDecorAt(titles as object, items as dynamic, shows as dynamic) as dynamic
    if items = invalid then return invalid
    named = {}
    for each id in items
        named[id] = true
    end for
    for each id in shows
        named[id] = true
    end for
    at = []
    for i = 0 to titles.Count() - 1
        if named.DoesExist(titles[i].id.ToStr()) then at.Push(i)
    end for
    return at
end function

' held, states or progress keyed by id, with each of asked taken from read,
' a read of those alone, as none when read lacks it; read itself when
' asked is invalid, a read of every one.
function liveMerged(held as object, read as object, asked as dynamic) as object
    if asked = invalid then return read
    for each id in asked
        held.Delete(id)
        if read.DoesExist(id) then held[id] = read[id]
    end for
    return held
end function

' Whether a list in view, sorted by sort, follows a watch change that names
' none of its tiles: its tiles show watched marks, resume bars or unwatched
' counts, its rows their counts, or Popular orders it by plays.
function liveListFollows(view as string, sort as dynamic) as boolean
    if view = "library" or view = "videos" or view = "channels" or view = "playlists" or view = "collections" then return true
    return view = "songs" and sort = "popular"
end function

' A list that follows watch changes without naming what it shows: state,
' from liveReadNew, says whether one arrived since its last read and when
' that was, in seconds. The first change reads at once, later ones at most
' once a minute, and one that arrived while hidden reads once on showing.
function liveReadNew() as object
    return { dirty: false, last: invalid }
end function

function liveReadNote(state as object) as object
    return { dirty: true, last: state.last }
end function

' { state, read, wait }: whether to read now, else seconds to wait before
' asking again, 0 for none.
function liveReadStep(state as object, visible as boolean, now as float, shown as boolean) as object
    if not state.dirty or not visible then return { state: state, read: false, wait: 0 }
    if shown or state.last = invalid or now - state.last >= limitSeconds("watchRead")
        return { state: { dirty: false, last: now }, read: true, wait: 0 }
    end if
    return { state: state, read: false, wait: limitSeconds("watchRead") - (now - state.last) }
end function

' Whether the active profile's Hide kids' content differs between two
' answers of getMe; another active profile is a change the app boots for.
function liveHideMoved(was as object, now as object) as boolean
    if was.activeProfileId <> now.activeProfileId then return false
    return profileHidesKids(was.profiles, was.activeProfileId) <> profileHidesKids(now.profiles, now.activeProfileId)
end function

' Whether a batch has an event of kind, as an empty one, a resync, has of
' every kind.
function liveNames(events as object, kind as string) as boolean
    for each e in events
        if e.kind = kind then return true
    end for
    return events.Count() = 0
end function

function liveHas(events as object, kind as string, change as string, sessionId as dynamic) as dynamic
    for each e in events
        if e.kind = kind and e.change <> invalid and e.change = change and e.sessionId <> invalid and e.sessionId = sessionId then return e
    end for
    return invalid
end function

' Whether another device took the player's session with Move here.
function liveMoved(events as object, sessionId as dynamic) as boolean
    return liveHas(events, "playback", "moved", sessionId) <> invalid
end function

' The Watch together another device opened from the player's session, for
' the player to join; invalid for none.
function liveAsked(events as object, sessionId as dynamic) as dynamic
    e = liveHas(events, "watch_together", "opened", sessionId)
    if e = invalid then return invalid
    return e.watchTogetherId
end function

' The profile's session on the title on another device; invalid for none.
function liveElsewhere(sessions as object) as dynamic
    for each s in sessions
        if not s.thisDevice then return s
    end for
    return invalid
end function

' Playing on Living Room at 41:12.
function liveTitle(there as object) as string
    return "Playing on " + there.deviceName + " at " + formatClock(there.positionMs \ 1000)
end function

' What "Playing on" offers, Move here first so that it has focus.
function liveChoices() as object
    return ["Move here", "Watch Together", "Cancel"]
end function
