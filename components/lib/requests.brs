' Requests: TMDB's titles to browse or search, each marked by what the
' library and the requests say of it, a title's page, and the profile's own
' requests. Everything is read live and written at once; nothing is kept or
' queued. A part of an answer that can't be read is left out and counted.

' Whether the profile's Requests shows: Me says requests are on for it, and
' the server takes a withdrawal (Health's request-withdraw), which My
' requests offers.
function requestsOn(me as dynamic, withdraws as boolean) as boolean
    return withdraws and requestsMe(me)
end function

function requestsMe(me as dynamic) as boolean
    return Type(me) = "roAssociativeArray" and me.requests = true
end function

' Whether a batch of events is one a Requests screen reads again for: a
' request's, or a resync, which is every kind.
function requestsHeard(events as object) as boolean
    if events.Count() = 0 then return true
    for each e in events
        if e.kind = "request" then return true
    end for
    return false
end function

function requestsLabels() as object
    return { trending: "Trending", popular_movies: "Popular movies", popular_shows: "Popular shows", upcoming_movies: "Upcoming movies", upcoming_shows: "Upcoming shows" }
end function

' A status as the web client words it; "" for one this build doesn't know.
function requestsStatusLabel(status as dynamic) as string
    label = { pending: "Requested", approved: "Approved", processing: "Processing", failed: "Failed", declined: "Declined", available: "Available" }[requestsText(status)]
    if label = invalid then return ""
    return label
end function

' The uiColor a status is shown in.
function requestsStatusTone(status as dynamic) as string
    tone = { pending: "accent", approved: "text", processing: "info", failed: "bad", declined: "dim", available: "ok" }[requestsText(status)]
    if tone = invalid then return "dim"
    return tone
end function

function requestsText(value as dynamic) as string
    if GetInterface(value, "ifString") <> invalid then return value
    return ""
end function

function requestsNumber(value as dynamic) as boolean
    kind = Type(value)
    return kind = "Integer" or kind = "roInt" or kind = "LongInteger" or kind = "roLongInteger" or kind = "Float" or kind = "roFloat" or kind = "Double" or kind = "roDouble"
end function

function requestsKindLabel(kind as string) as string
    if kind = enumKinds().movie then return "Movie"
    return "TV"
end function

' Movie · 2026, or TV alone without a date.
function requestsCaption(title as object) as string
    return formatParts([requestsKindLabel(title.kind), title.year])
end function

' What colors a title's placeholder: its TMDB id's digits, which end the
' way a tint reads.
function requestsTint(tmdbId as dynamic) as string
    text = requestsId(tmdbId)
    if Len(text) < 2 then text = "0" + text
    return text
end function

function requestsId(tmdbId as dynamic) as string
    return tmdbId.ToStr().Trim()
end function

' A title of Discover, a collection's movie or a request as the app reads
' it, or invalid when what names it is missing. state is what a page shows
' of it: in the library, else its request's status; requested, whether a
' request holds it.
function requestsTitle(t as dynamic) as dynamic
    if Type(t) <> "roAssociativeArray" or not requestsNumber(t.tmdbId) or requestsText(t.kind) = "" or requestsText(t.title) = "" then return invalid
    out = { kind: t.kind, tmdbId: t.tmdbId, title: t.title, releaseDate: requestsText(t.releaseDate), posterUrl: requestsText(t.posterUrl), itemId: requestsText(t.itemId), requested: false, requestStatus: "", requestId: "", state: "" }
    out.year = Left(out.releaseDate, 4)
    if Type(t.request) = "roAssociativeArray"
        out.requested = true
        out.requestStatus = requestsText(t.request.status)
        out.requestId = requestsText(t.request.id)
    end if
    out.state = out.requestStatus
    if out.itemId <> "" then out.state = enumRequestStatuses().available
    return out
end function

' The titles of list that can be read; each that can't adds to tally.bad.
function requestsTitles(list as object, tally as object) as object
    out = []
    for each t in list
        read = requestsTitle(t)
        if read = invalid
            tally.bad = tally.bad + 1
        else
            out.Push(read)
        end if
    end for
    return out
end function

' getDiscover's rows as { ok, rows, bad }: each of the five feeds in the
' order the server gives them, a feed it does not name by its id, and
' none that hold no title.
function requestsRows(data as dynamic) as object
    out = { ok: false, rows: [], bad: 0 }
    if Type(data) <> "roAssociativeArray" or Type(data.rows) <> "roArray" then return out
    out.ok = true
    labels = requestsLabels()
    for each r in data.rows
        if Type(r) <> "roAssociativeArray" or Type(r.titles) <> "roArray" or requestsText(r.id) = ""
            out.bad = out.bad + 1
        else
            titles = requestsTitles(r.titles, out)
            label = labels[r.id]
            if label = invalid then label = r.id
            if titles.Count() > 0 then out.rows.Push({ id: r.id, label: label, titles: titles })
        end if
    end for
    return out
end function

' searchDiscover's answer for query q as { ok, rows, bad, none }: movies,
' then TV, and what says nothing matches when neither holds a title.
function requestsFound(data as dynamic, q as string) as object
    out = { ok: false, rows: [], bad: 0, none: "" }
    if Type(data) <> "roAssociativeArray" or Type(data.titles) <> "roArray" then return out
    out.ok = true
    titles = requestsTitles(data.titles, out)
    for each group in [{ id: "movie", label: "Movies" }, { id: "show", label: "TV" }]
        of = []
        for each t in titles
            if t.kind = group.id then of.Push(t)
        end for
        if of.Count() > 0 then out.rows.Push({ id: group.id, label: group.label, titles: of })
    end for
    if out.rows.Count() = 0 then out.none = "Nothing matches “" + q + "”."
    return out
end function

' Whether an answer is for a query no longer the one asked: a slower one
' never replaces a newer one.
function requestsStale(asked as string, current as string) as boolean
    return asked <> current
end function

function requestsSearchDown() as string
    return "Search is unavailable right now. Try again in a moment."
end function

function requestsUnavailable(r as object) as boolean
    return r.code = enumErrors().upstreamUnavailable
end function

' Whether the server answered that requests are off.
function requestsOffReply(r as object) as boolean
    return r.code = enumErrors().requestsOff
end function

' What a refused request says: the library already has the title, or its
' request was declined, else the server's own words.
function requestsError(r as object) as string
    if r.code = enumErrors().available then return "This title is already in the library."
    if r.code = enumErrors().requestDeclined then return "This title’s request was declined."
    return r.message
end function

' Whether the answer says the title's state changed under the page.
function requestsConflict(r as object) as boolean
    return r.status = 409
end function

' getDiscoverMovie's or getDiscoverShow's answer as the page reads it, or
' invalid when it can't be. genres are text, seasons and parts each one
' that can be read.
function requestsDetails(data as dynamic) as dynamic
    d = requestsTitle(data)
    if d = invalid then return invalid
    d.overview = requestsText(data.overview)
    d.runtimeMinutes = invalid
    if requestsNumber(data.runtimeMinutes) then d.runtimeMinutes = Int(data.runtimeMinutes)
    d.genres = []
    if Type(data.genres) = "roArray"
        for each g in data.genres
            if requestsText(g) <> "" then d.genres.Push(g)
        end for
    end if
    d.seasons = []
    if Type(data.seasons) = "roArray"
        for each s in data.seasons
            if Type(s) = "roAssociativeArray" and requestsNumber(s.number)
                episodes = 0
                if requestsNumber(s.episodes) then episodes = Int(s.episodes)
                d.seasons.Push({ number: Int(s.number), name: requestsText(s.name), episodes: episodes, year: Left(requestsText(s.airDate), 4), available: s.available = true, requested: s.requested = true })
            end if
        end for
    end if
    d.collectionName = ""
    d.parts = []
    if Type(data.collection) = "roAssociativeArray" and Type(data.collection.parts) = "roArray"
        d.collectionName = requestsText(data.collection.name)
        tally = { bad: 0 }
        d.parts = requestsTitles(data.collection.parts, tally)
    end if
    return d
end function

' What stands first on the page: the library's own page (library), a
' request's status (badge), Request (ask), or nothing (none). A movie shows
' any request that still holds it; a show, whose seasons say the rest,
' only a dead end; a request of a status this build doesn't know shows
' nothing to press.
function requestsLead(d as object) as string
    if d.itemId <> "" then return "library"
    if requestsBadge(d) <> "" then return "badge"
    if d.requested and requestsStatusLabel(d.requestStatus) = "" then return "none"
    if d.kind = enumKinds().movie then return "ask"
    return "none"
end function

' The status a page shows as its badge, "" for none.
function requestsBadge(d as object) as string
    status = d.requestStatus
    if requestsStatusLabel(status) = "" then return ""
    if d.kind = enumKinds().movie
        if status <> enumRequestStatuses().available then return status
    else if status = enumRequestStatuses().declined or status = enumRequestStatuses().failed
        return status
    end if
    return ""
end function

' A declined request closes a show's list of seasons.
function requestsClosed(d as object) as boolean
    return d.requestStatus = enumRequestStatuses().declined
end function

' A season the library has or a request holds can't be picked.
function requestsSeasonHeld(s as object) as boolean
    return s.available or s.requested
end function

' A collection movie the library has or a request holds; one whose request
' it left is open again.
function requestsPartHeld(p as object) as boolean
    return p.itemId <> "" or (p.requested and p.requestStatus <> enumRequestStatuses().available)
end function

' The ids, as text, of the seasons a show's request could still add.
function requestsOpenSeasons(d as object) as object
    open = []
    for each s in d.seasons
        if not requestsSeasonHeld(s) then open.Push(s.number.ToStr())
    end for
    return open
end function

function requestsOpenParts(d as object) as object
    open = []
    for each p in d.parts
        if not requestsPartHeld(p) then open.Push(requestsId(p.tmdbId))
    end for
    return open
end function

' The ids of open that picked, a set of ids, holds, in open's order.
function requestsPicked(open as object, picked as object) as object
    out = []
    for each id in open
        if picked.DoesExist(id) then out.Push(id)
    end for
    return out
end function

' Every open id, or none.
function requestsPickSet(open as object, all as boolean) as object
    set = {}
    if all
        for each id in open
            set[id] = true
        end for
    end if
    return set
end function

' The checklist of a show's seasons as rows { id, title, line, state,
' locked, checked }: a held season, or any of them once the request is
' declined, is locked, and one the library has or a request holds is checked.
function requestsSeasonRows(d as object, picked as object) as object
    rows = []
    closed = requestsClosed(d)
    for each s in d.seasons
        id = s.number.ToStr()
        held = requestsSeasonHeld(s)
        title = s.name
        if title = "" then title = "Season " + id
        state = ""
        if s.available
            state = enumRequestStatuses().available
        else if s.requested
            state = d.requestStatus
            if state = "" then state = enumRequestStatuses().pending
        end if
        rows.Push({ id: id, title: title, line: formatParts([formatCountOf(s.episodes, "episode"), s.year]), state: state, locked: held or closed, checked: held or picked.DoesExist(id) })
    end for
    return rows
end function

' The same for a collection's movies, the page's own marked.
function requestsPartRows(d as object, picked as object) as object
    rows = []
    for each p in d.parts
        id = requestsId(p.tmdbId)
        held = requestsPartHeld(p)
        state = ""
        if p.itemId <> ""
            state = enumRequestStatuses().available
        else if held
            state = p.requestStatus
        end if
        own = ""
        if p.tmdbId = d.tmdbId then own = "This movie"
        rows.Push({ id: id, title: p.title, line: formatParts([own, p.year]), state: state, locked: held, checked: held or picked.DoesExist(id) })
    end for
    return rows
end function

' What stands beside a checklist's Request: how many are picked.
function requestsSelected(count as integer, noun as string, none as string) as string
    if count = 0 then return none
    return formatCountOf(count, noun) + " selected"
end function

' What createRequest's answer r, a MediaRequest, changes on a page d: the
' page's title and its seasons, and its row in the collection.
function requestsRecord(d as object, r as dynamic) as object
    if Type(r) <> "roAssociativeArray" or not requestsNumber(r.tmdbId) then return d
    id = requestsText(r.id)
    status = requestsText(r.status)
    if r.tmdbId = d.tmdbId
        d.requested = true
        d.requestId = id
        d.requestStatus = status
        for each s in d.seasons
            s.requested = false
            if Type(r.seasons) = "roArray"
                for each x in r.seasons
                    if Type(x) = "roAssociativeArray" and x.number = s.number then s.requested = true
                end for
            end if
        end for
    end if
    for each p in d.parts
        if p.tmdbId = r.tmdbId
            p.requested = true
            p.requestId = id
            p.requestStatus = status
        end if
    end for
    return d
end function

' Whether the page needs the reason of its request: a declined or failed
' one, which its own page holds. Its id, "" for none.
function requestsReasonOf(d as object) as string
    if d.requestStatus = enumRequestStatuses().declined or d.requestStatus = enumRequestStatuses().failed then return d.requestId
    return ""
end function

' One request per picked movie, in turn: the batch before the first is
' sent, { ids, at, failed }.
function requestsBatch(ids as object) as object
    return { ids: ids, at: 0, failed: invalid }
end function

' The batch once r, the answer for the movie at at, is in: the first
' failure is kept, and done says every movie was tried.
function requestsBatchStep(batch as object, r as object) as object
    failed = batch.failed
    if not r.ok and failed = invalid then failed = r
    at = batch.at + 1
    return { ids: batch.ids, at: at, failed: failed, done: at >= batch.ids.Count() }
end function

' listRequests' answer as { ok, items, bad }, one entry for each request that
' can be read, newest first as the server gives them. An entry carries its
' id, status and reason, and how many of its seasons are available.
function requestsMine(data as dynamic) as object
    out = { ok: false, items: [], bad: 0 }
    if Type(data) <> "roAssociativeArray" or Type(data.items) <> "roArray" then return out
    out.ok = true
    for each r in data.items
        e = requestsTitle(r)
        if e = invalid or requestsText(r.id) = ""
            out.bad = out.bad + 1
        else
            e.id = r.id
            e.status = requestsText(r.status)
            e.state = e.status
            e.reason = requestsText(r.reason)
            e.total = 0
            e.have = 0
            if Type(r.seasons) = "roArray"
                for each s in r.seasons
                    if Type(s) = "roAssociativeArray"
                        e.total = e.total + 1
                        if s.available = true then e.have = e.have + 1
                    end if
                end for
            end if
            out.items.Push(e)
        end if
    end for
    return out
end function

' 1 of 3 seasons available, "" for a request with no seasons.
function requestsSeasonsLine(e as object) as string
    if e.total = 0 then return ""
    return e.have.ToStr() + " of " + formatCountOf(e.total, "season") + " available"
end function

' A request opens the library's page once it is available and has one, else
' its own.
function requestsEntryTarget(e as object) as string
    if e.status = enumRequestStatuses().available and e.itemId <> "" then return "library"
    return "page"
end function

' items less the request id.
function requestsWithout(items as object, id as string) as object
    out = []
    for each e in items
        if e.id <> id then out.Push(e)
    end for
    return out
end function
