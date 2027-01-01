' A title's page in Requests, for params.kind (movie or show) and
' params.tmdbId: what it is, its state, and Request. A movie has one
' Request, and a checklist of its collection's movies with their own; a
' show has a checklist of the seasons the library and its request do not
' hold. Everything is read live, again for a request event and whenever
' the page is uncovered.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.top.observeField("visible", "owedShown")
    m.global.requestScreens = m.global.requestScreens + 1
    m.global.observeFieldScoped("me", "onMe")
    m.global.observeFieldScoped("live", "onLive")
    m.global.observeFieldScoped("shownVersion", "onUncovered")
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.picked = {}
    m.pickedParts = {}
    m.sending = false
    m.error = ""
    m.errorAt = ""
    m.reason = ""
    m.body = m.top.CreateChild("Group")
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.requestScreens = m.global.requestScreens - 1
    m.global.unobserveFieldScoped("me")
    m.global.unobserveFieldScoped("live")
    m.global.unobserveFieldScoped("shownVersion")
    netDropAll()
    return invalid
end function

sub load()
    op = "getDiscoverMovie"
    if m.top.params.kind = enumKinds().show then op = "getDiscoverShow"
    netCall(op, { tmdbId: m.top.params.tmdbId }, {}, invalid, "onDetails")
end sub

sub onOwed(_owed as object)
    load()
end sub

sub requestsFailed(text as string)
    m.error = text
    m.errorAt = "lead"
    if m.d <> invalid then redraw()
end sub

' A first read that fails says so; one read again that fails leaves the
' page as drawn.
sub onDetails(event as object)
    r = event.getData()
    if not r.ok
        if requestsOffReply(r)
            requestsLeave(true)
        else if m.d = invalid
            drawFailed(r)
        end if
        return
    end if
    d = requestsDetails(r.data)
    if d = invalid
        requestsReport("requests.title", 1)
        if m.d = invalid then drawFailed(apiUnreadable(r.status))
        return
    end if
    id = requestsReasonOf(d)
    if id = "" then m.reason = ""
    answer = FormatJson(d)
    if id <> "" then netCall("getRequest", { requestId: id }, {}, invalid, "onReason")
    if answer = m.answer then return
    m.answer = answer
    m.d = d
    m.picked = requestsPickSet(requestsPicked(requestsOpenSeasons(d), m.picked), true)
    m.pickedParts = requestsPickSet(requestsPicked(requestsOpenParts(d), m.pickedParts), true)
    redraw()
end sub

' The reason a declined or failed request gives, read from its own page; a
' reader who may not see it goes without.
sub onReason(event as object)
    r = event.getData()
    reason = ""
    if r.ok and Type(r.data) = "roAssociativeArray" then reason = requestsText(r.data.reason)
    if not r.ok and requestsOffReply(r)
        requestsLeave(true)
        return
    end if
    if reason = m.reason or m.d = invalid then return
    m.reason = reason
    redraw()
end sub

sub drawFailed(r as object)
    focused = m.top.isInFocusChain()
    uiClear(m.body)
    uiLoadFailed(m.body, r)
    ' The view keeps focus so Back still works.
    if focused then m.top.setFocus(true)
end sub

' Draws the page again, keeping focus on the same control while it exists,
' and the checklist's place.
sub redraw()
    keep = m.current
    at = 0
    if m.list <> invalid then at = m.list.itemFocused
    ' Read before the redraw removes the focused control.
    focused = m.top.isInFocusChain()
    draw()
    if keep <> invalid and m.controls[keep] <> invalid then m.current = keep
    if m.list <> invalid and at > 0 then m.list.jumpToItem = clampTo(at, m.rowIds.Count() - 1)
    if not focused then return
    if m.current <> invalid then uiFocus(m.current) else m.top.setFocus(true)
end sub

function clampTo(n as integer, most as integer) as integer
    if n > most then return most
    return n
end function

sub draw()
    d = m.d
    uiClear(m.body)
    m.controls = {}
    m.rings = {}
    m.current = invalid
    m.list = invalid
    m.rowIds = []
    if m.poster = invalid
        m.poster = uiArt(m.top, { id: requestsTint(d.tmdbId) }, "poster", uiMargin(), uiMargin(), 300, 450, uiServerArt(d.posterUrl), d.kind)
    end if
    drawSummary(d)
    lead = requestsLead(d)
    ids = []
    x = 704
    y = uiMargin()
    if lead = "library"
        m.controls.lead = uiButton(m.body, "lead", "Available", "s", x, y, true, "lucide-check.png")
        ids.Push("lead")
    else if lead = "ask"
        m.controls.lead = uiButton(m.body, "lead", "Request", "p", x, y, true)
        ids.Push("lead")
    else if lead = "badge"
        chip = uiChip(m.body, requestsStatusLabel(d.requestStatus), requestsStatusTone(d.requestStatus), "dot", 64, 28)
        chip.translation = [x, y]
    end if
    y = y + 88
    if m.error <> "" and m.errorAt = "lead"
        uiLabel(m.body, m.error, 26, false, "bad", x, y, 1120)
        y = y + 44
    end if
    if m.reason <> ""
        uiLabel(m.body, "Reason", 24, false, "dim", x, y)
        text = uiLabel(m.body, m.reason, 26, false, "sub", x, y + 32, 1100)
        text.maxLines = 3
        y = y + 32 + Int(text.boundingRect().height) + 24
    end if
    layout = []
    if ids.Count() > 0 then layout.Push(ids)
    if d.kind = enumKinds().show and d.seasons.Count() > 0
        y = drawChecklist(d, "Seasons", requestsSeasonRows(d, m.picked), requestsOpenSeasons(d), m.picked, x, y, layout)
    else if d.kind = enumKinds().movie and d.parts.Count() > 0
        y = drawChecklist(d, d.collectionName, requestsPartRows(d, m.pickedParts), requestsOpenParts(d), m.pickedParts, x, y, layout)
    end if
    m.layout = layout
    if layout.Count() > 0 then m.current = layout[0][0]
end sub

' The left column: the title, its facts and its overview, under the poster.
sub drawSummary(d as object)
    x = uiMargin()
    title = uiLabel(m.body, d.title, 42, true, "text", x, 570, 560)
    title.maxLines = 2
    y = 570 + Int(title.boundingRect().height) + 12
    seasons = ""
    if d.seasons.Count() > 0 then seasons = formatCountOf(d.seasons.Count(), "season")
    lines = [formatParts([d.year, formatRuntime(d.runtimeMinutes), seasons]), d.genres.Join(", ")]
    if d.kind = enumKinds().movie and formatDate(d.releaseDate) <> "" then lines.Push("Released " + formatDate(d.releaseDate))
    for each line in lines
        if line <> ""
            uiLabel(m.body, line, 26, false, "dim", x, y, 560).maxLines = 1
            y = y + 34
        end if
    end for
    if d.overview <> ""
        text = uiLabel(m.body, d.overview, 26, false, "sub", x, y + 12, 560)
        text.maxLines = 6
    end if
end sub

' A checklist under heading from y: Select All, Select None and Request
' over its rows, and what is picked beside them. A declined request
' closes a show's: its rows are read, nothing is picked. Answers where
' the checklist ends.
function drawChecklist(d as object, heading as string, rows as object, open as object, picked as object, x as integer, y as integer, layout as object) as integer
    closed = requestsClosed(d)
    if heading = "" then heading = "Collection"
    uiLabel(m.body, heading, 30, true, "text", x, y)
    y = y + 56
    m.open = open
    m.rowIds = []
    count = requestsPicked(open, picked).Count()
    if not closed
        m.controls.all = uiButton(m.body, "all", "Select All", "s", x, y, true)
        m.controls.none = uiButton(m.body, "none", "Select None", "s", x, y, true)
        m.controls.send = uiButton(m.body, "send", "Request", "p", x, y, true)
        uiRow([m.controls.all, m.controls.none, m.controls.send], x, y, 16)
        m.selected = uiLabel(m.body, "", 24, false, "dim", x, y + 16)
        m.selected.translation = [m.controls.send.translation[0] + Int(m.controls.send.boundingRect().width) + 24, y + 16]
        layout.Push(["all", "none", "send"])
        paintPicks(count)
        y = y + 88
        if m.error <> "" and m.errorAt = "list"
            uiLabel(m.body, m.error, 26, false, "bad", x, y - 12, 1120)
            y = y + 40
        end if
    end if
    m.list = m.body.CreateChild("MarkupList")
    m.list.itemComponentName = "PickItem"
    uiGridLayout(m.list, x, y, 1120, 84, 0, 6)
    m.list.numRows = clampTo(Int((1040 - y) / 90), 8)
    if m.list.numRows < 2 then m.list.numRows = 2
    m.list.vertFocusAnimationStyle = "floatingFocus"
    m.list.drawFocusFeedback = false
    m.list.observeFieldScoped("itemSelected", "onRow")
    m.controls.list = m.list
    layout.Push(["list"])
    m.rows = rows
    for each r in rows
        m.rowIds.Push(r.id)
    end for
    m.list.content = rowContent(rows)
    return y + m.list.numRows * 90
end function

function rowContent(rows as object) as object
    root = CreateObject("roSGNode", "ContentNode")
    for each r in rows
        n = root.CreateChild("ContentNode")
        n.title = r.title
        n.shortDescriptionLine1 = r.line
        n.addFields({ rowWidth: 1120, status: r.state, locked: r.locked, checked: r.checked })
    end for
    return root
end function

' What the picks say: how many, and which of the buttons would change
' anything.
sub paintPicks(count as integer)
    noun = "season"
    none = "Nothing new to request"
    if m.d.kind = enumKinds().movie
        noun = "movie"
        none = "Nothing selected"
    end if
    m.selected.text = requestsSelected(count, noun, none)
    dimWhen(m.controls.all, count = m.open.Count())
    dimWhen(m.controls.none, count = 0)
    dimWhen(m.controls.send, count = 0 or m.sending)
end sub

sub dimWhen(button as object, off as boolean)
    if off then button.opacity = 0.45 else button.opacity = 1.0
end sub

' OK on a row ticks or clears it, unless it is held by the library or a
' request.
sub onRow(event as object)
    i = event.getData()
    row = m.rows[i]
    if row.locked or requestsClosed(m.d) then return
    set = m.picked
    if m.d.kind = enumKinds().movie then set = m.pickedParts
    if not set.Delete(row.id) then set[row.id] = true
    refreshPicks()
end sub

' The rows and buttons as the picks stand, in place.
sub refreshPicks()
    set = m.picked
    rows = requestsSeasonRows(m.d, set)
    if m.d.kind = enumKinds().movie
        set = m.pickedParts
        rows = requestsPartRows(m.d, set)
    end if
    m.rows = rows
    at = m.list.itemFocused
    m.list.content = rowContent(rows)
    if at > 0 then m.list.jumpToItem = at
    paintPicks(requestsPicked(m.open, set).Count())
end sub

sub onSelect(id as string)
    if id = "lead"
        if m.d.itemId <> ""
            requestsOpen({ itemId: m.d.itemId, kind: m.d.kind, tmdbId: m.d.tmdbId })
        else
            sendTitle()
        end if
    else if id = "all" or id = "none"
        set = requestsPickSet(m.open, id = "all")
        if m.d.kind = enumKinds().movie then m.pickedParts = set else m.picked = set
        refreshPicks()
    else if id = "send"
        if m.d.kind = enumKinds().movie then sendParts() else sendSeasons()
    end if
end sub

' Request is sent once: a press while one is on its way does nothing.
sub sendTitle()
    if m.sending then return
    m.sending = true
    m.error = ""
    netCall("createRequest", {}, {}, { kind: m.d.kind, tmdbId: m.d.tmdbId }, "onSent")
end sub

sub sendSeasons()
    picks = requestsPicked(m.open, m.picked)
    if m.sending or picks.Count() = 0 then return
    seasons = []
    for each id in picks
        seasons.Push(id.ToInt())
    end for
    m.sending = true
    m.error = ""
    netCall("createRequest", {}, {}, { kind: m.d.kind, tmdbId: m.d.tmdbId, seasons: seasons }, "onSent")
    paintPicks(picks.Count())
end sub

' The title's own request, or a show's seasons.
sub onSent(event as object)
    m.sending = false
    r = event.getData()
    if r.ok
        m.error = ""
        m.d = requestsRecord(m.d, r.data)
        m.answer = FormatJson(m.d)
    else
        fail(r, uiPick(m.d.kind = enumKinds().movie, "lead", "list"))
    end if
    redraw()
end sub

' What a refusal says, at where it belongs; a 409 is the title's state
' changed under the page, which is read again.
sub fail(r as object, at as string)
    if requestsOffReply(r)
        requestsLeave(true)
        return
    end if
    m.error = requestsError(r)
    m.errorAt = at
    if requestsConflict(r) then load()
end sub

' One request per picked movie, in turn; each that succeeds shows at once,
' and the first refusal is said after the rest are tried.
sub sendParts()
    ids = requestsPicked(m.open, m.pickedParts)
    if m.sending or ids.Count() = 0 then return
    m.sending = true
    m.error = ""
    m.batch = requestsBatch(ids)
    paintPicks(ids.Count())
    sendPart()
end sub

sub sendPart()
    netCall("createRequest", {}, {}, { kind: enumKinds().movie, tmdbId: m.batch.ids[m.batch.at].ToInt() }, "onPartSent")
end sub

sub onPartSent(event as object)
    r = event.getData()
    if r.ok then m.d = requestsRecord(m.d, r.data)
    m.batch = requestsBatchStep(m.batch, r)
    if not m.batch.done
        redraw()
        sendPart()
        return
    end if
    m.sending = false
    if m.batch.failed = invalid
        m.pickedParts = {}
        m.error = ""
    else
        fail(m.batch.failed, "list")
    end if
    m.answer = FormatJson(m.d)
    redraw()
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.d = invalid then return false
    if key = "OK" and m.current <> invalid and m.current <> "list"
        onSelect(m.current)
        return true
    end if
    return uiArrow(key)
end function
