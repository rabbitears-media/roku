' Requests, opened from the profile menu while Me has them on. Browse
' shows TMDB's rows of titles, or what a search finds, each marked by what
' the library and the requests say of it; My requests lists the profile's
' own, and OK on one offers Open and Withdraw. Everything is read live,
' again for a request event and whenever the screen is uncovered.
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
    m.mode = 0
    m.query = ""
    m.shown = []
    m.rowsQuery = ""
    m.rowsKey = ""
    m.browseNote = ""
    m.items = []
    m.mineKey = ""
    m.mineRead = false
    title = uiLabel(m.top, "Requests", 48, true, "text", uiMargin(), 60)
    m.tabsAt = uiMargin() + Int(title.boundingRect().width) + 64
    m.tabGroup = m.top.CreateChild("Group")
    m.tabGroup.focusable = true
    m.controls.tabs = m.tabGroup
    m.prompt = uiLabel(m.top, "Search movies and TV to request", 26, false, "dim", uiMargin(), 176)
    m.keyboard = m.top.CreateChild("MiniKeyboard")
    m.keyboard.translation = [uiMargin(), 220]
    m.keyboard.observeFieldScoped("text", "onText")
    m.controls.keyboard = m.keyboard
    m.results = m.top.CreateChild("RowList")
    m.results.itemComponentName = "TileItem"
    m.results.numRows = 2
    m.results.itemSize = [1240, 410]
    uiRowsAt(m.results, 680, 200, 18)
    m.results.showRowLabel = [true]
    m.results.rowLabelFont = uiFont(30, true)
    m.results.rowLabelColor = uiColor("text")
    m.results.rowFocusAnimationStyle = "floatingFocus"
    m.results.drawFocusFeedback = false
    m.results.observeFieldScoped("rowItemSelected", "onPick")
    m.controls.results = m.results
    m.mine = m.top.CreateChild("MarkupList")
    m.mine.itemComponentName = "RequestItem"
    uiGridLayout(m.mine, uiMargin(), 200, 1728, 150, 0, 6)
    m.mine.numRows = 5
    m.mine.vertFocusAnimationStyle = "floatingFocus"
    m.mine.drawFocusFeedback = false
    m.mine.observeFieldScoped("itemSelected", "onMinePick")
    m.controls.mine = m.mine
    m.note = uiLabel(m.top, "", 30, false, "dim", 680, 200, 1140)
    m.said = uiLabel(m.top, "", 26, false, "bad", uiMargin(), 1000, 1728)
    m.wait = uiTimer(0.3, false, "onWait")
    m.current = "keyboard"
    setMode(0)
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

' The view or the mode shown, and the tabs that name it.
sub setMode(mode as integer)
    m.mode = mode
    uiClear(m.tabGroup)
    tabs = uiTabs(m.tabGroup, ["Browse", "My requests"], mode, m.tabsAt, 72, 40)
    m.rings.tabs = tabs[mode].ring
    m.rings.tabs.visible = m.current = "tabs" and m.top.isInFocusChain()
    browse = mode = 0
    m.prompt.visible = browse
    m.keyboard.visible = browse
    m.results.visible = browse
    m.mine.visible = not browse
    m.said.text = ""
    m.note.text = ""
    if browse
        m.note.translation = [680, 200]
        m.layout = [["tabs"], ["keyboard", "results"]]
        if m.shown.Count() = 0 then m.note.text = m.browseNote
    else
        m.note.translation = [uiMargin(), 200]
        m.layout = [["tabs"], ["mine"]]
        showMine()
    end if
    readMode()
end sub

' Reads what the mode shows, as it is now: the rows, what the query finds,
' or the profile's requests.
sub readMode()
    if m.mode = 1
        netCall("listRequests", {}, { mine: true }, invalid, "onMineRead")
    else if m.query = ""
        netCall("getDiscover", {}, {}, invalid, "onRows")
    else
        netCall("searchDiscover", {}, { q: m.query }, invalid, "onFound")
    end if
end sub

sub onOwed(_owed as object)
    readMode()
end sub

sub requestsFailed(text as string)
    m.said.text = text
end sub

' What the keyboard holds is searched for once typing pauses.
sub onText()
    m.wait.control = "stop"
    m.wait.control = "start"
end sub

sub onWait()
    q = Left(m.keyboard.text.Trim(), 100)
    if q = m.query then return
    m.query = q
    if q = ""
        netDrop("onFound")
        m.note.text = ""
    end if
    readMode()
end sub

' The rows, unless a search has the results.
sub onRows(event as object)
    if m.query <> "" then return
    r = event.getData()
    if not r.ok
        if requestsOffReply(r) then requestsLeave(true) else browseFailed(uiListFailedText(r))
        return
    end if
    read = requestsRows(r.data)
    if not read.ok
        browseFailed(apiUnreadable(r.status).message)
        return
    end if
    requestsReport("requests.rows", read.bad)
    showSections(read.rows, "Nothing to browse yet.", FormatJson(r.data))
end sub

' A slower answer never replaces a newer one: only the one for the query
' now in the box is drawn. A search that fails clears the results, which
' would read as this query's.
sub onFound(event as object)
    asked = event.getRoSGNode().request.query.q
    if requestsStale(asked, m.query) then return
    r = event.getData()
    if not r.ok
        if requestsOffReply(r)
            requestsLeave(true)
        else if requestsUnavailable(r)
            showSections([], requestsSearchDown(), "")
        else
            showSections([], uiListFailedText(r), "")
        end if
        return
    end if
    read = requestsFound(r.data, asked)
    if not read.ok
        showSections([], apiUnreadable(r.status).message, "")
        return
    end if
    requestsReport("requests.search", read.bad)
    showSections(read.rows, read.none, FormatJson(r.data))
end sub

' What a failed read says, only while nothing is drawn: a read again that
' fails leaves what is shown.
sub browseFailed(text as string)
    if m.shown.Count() = 0 then showSections([], text, "")
end sub

' The rows of sections, or text where they would be. One drawn again for
' the same query, and answered as it was, is left; its place is kept as
' the content is replaced.
sub showSections(sections as object, text as string, key as string)
    if sections.Count() > 0 then text = ""
    m.browseNote = text
    if key <> "" and key = m.rowsKey and m.query = m.rowsQuery then return
    at = m.results.rowItemFocused
    same = m.rowsQuery = m.query
    m.rowsKey = key
    m.rowsQuery = m.query
    m.shown = sections
    root = CreateObject("roSGNode", "ContentNode")
    sizes = []
    heights = []
    for each s in sections
        row = root.CreateChild("ContentNode")
        row.title = s.label
        for each t in s.titles
            row.appendChild(requestTile(t))
        end for
        sizes.Push([220, 410])
        heights.Push(480)
    end for
    m.results.rowItemSize = uiRowSizes(sizes)
    m.results.rowHeights = heights
    m.results.content = root
    if m.mode = 0 then m.note.text = text
    if sections.Count() = 0
        if m.current = "results" then uiFocus("keyboard")
    else if same and at.Count() = 2 and at[0] >= 0 and at[1] >= 0 and at[0] < sections.Count()
        col = at[1]
        if col >= sections[at[0]].titles.Count() then col = sections[at[0]].titles.Count() - 1
        m.results.jumpToRowItem = [at[0], col]
    end if
end sub

' A title as a tile of a row: its poster, name, kind and year, and the
' status over the art that the library or its request gives.
function requestTile(t as object) as object
    c = CreateObject("roSGNode", "ContentNode")
    c.title = t.title
    c.shortDescriptionLine1 = requestsCaption(t)
    c.hdPosterUrl = uiServerArt(t.posterUrl)
    c.addFields({ itemId: requestsTint(t.tmdbId), artWidth: 220, artHeight: 330, watchStep: -1, glyph: t.kind, requestStatus: t.state })
    return c
end function

sub onPick(event as object)
    at = event.getData()
    requestsOpen(m.shown[at[0]].titles[at[1]])
end sub

' The profile's requests, newest first as the server gives them.
sub onMineRead(event as object)
    r = event.getData()
    if not r.ok
        if requestsOffReply(r)
            requestsLeave(true)
        else if not m.mineRead
            m.note.text = uiListFailedText(r)
        end if
        return
    end if
    read = requestsMine(r.data)
    if not read.ok
        if not m.mineRead then m.note.text = apiUnreadable(r.status).message
        return
    end if
    requestsReport("requests.mine", read.bad)
    key = FormatJson(r.data)
    if m.mineRead and key = m.mineKey then return
    m.mineKey = key
    m.mineRead = true
    m.items = read.items
    showMine()
end sub

' The list drawn from m.items, the row in focus kept.
sub showMine()
    at = m.mine.itemFocused
    root = CreateObject("roSGNode", "ContentNode")
    for each e in m.items
        n = root.CreateChild("ContentNode")
        n.title = e.title
        n.shortDescriptionLine1 = requestsCaption(e)
        n.hdPosterUrl = uiServerArt(e.posterUrl)
        reason = ""
        if e.reason <> "" then reason = "Reason: " + e.reason
        n.addFields({ itemId: requestsTint(e.tmdbId), glyph: e.kind, rowWidth: 1728, status: e.status, seasons: requestsSeasonsLine(e), reason: reason })
    end for
    m.mine.content = root
    if m.items.Count() = 0
        if m.mineRead and m.mode = 1 then m.note.text = "You have not requested anything yet."
        if m.current = "mine" then uiFocus("tabs")
        return
    end if
    if m.mode = 1 then m.note.text = ""
    if at > 0 then m.mine.jumpToItem = clampTo(at, m.items.Count() - 1)
end sub

function clampTo(n as integer, most as integer) as integer
    if n > most then return most
    return n
end function

sub onMinePick(event as object)
    openMenu(event.getData())
end sub

' OK on a request: its page, or to take the ask back. Its reason, which a
' row can't hold whole, is read here.
sub openMenu(i as integer)
    e = m.items[i]
    m.target = e
    m.menu = m.top.CreateChild("OptionMenu")
    m.menu.title = e.title
    if e.reason <> "" then m.menu.message = "Reason: " + e.reason
    m.menu.options = [{ label: "Open", checked: false, disabled: false }, { label: "Withdraw", checked: false, disabled: false }]
    m.menu.translation = [(uiScreenWidth() - 660) \ 2, 200]
    m.menu.observeFieldScoped("chosen", "onMenuChosen")
    m.menu.observeFieldScoped("cancelled", "closeMenu")
    m.menu.setFocus(true)
end sub

sub closeMenu()
    if m.menu = invalid then return
    m.top.removeChild(m.menu)
    m.menu = invalid
    uiFocus(m.current)
end sub

sub onMenuChosen(event as object)
    choice = event.getData()
    e = m.target
    closeMenu()
    if choice = 0
        title = { kind: e.kind, tmdbId: e.tmdbId, itemId: "" }
        if requestsEntryTarget(e) = "library" then title.itemId = e.itemId
        requestsOpen(title)
    else
        m.said.text = ""
        m.withdrawing = e.id
        netCall("deleteRequest", { requestId: e.id }, { withdraw: true }, invalid, "onWithdrawn")
    end if
end sub

' A request withdrawn leaves the list at once; a refusal is said and the
' list read again.
sub onWithdrawn(event as object)
    r = event.getData()
    if r.ok
        m.items = requestsWithout(m.items, m.withdrawing)
        m.mineKey = ""
        showMine()
    else if requestsOffReply(r)
        requestsLeave(true)
    else
        m.said.text = r.message
        readMode()
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.current = "tabs"
        if key = "left" and m.mode > 0 then setMode(m.mode - 1)
        if key = "right" and m.mode < 1 then setMode(m.mode + 1)
        if key = "left" or key = "right" then return true
        if key = "OK" then key = "down"
        ' An empty list would hold focus without drawing a ring.
        if key = "down" and m.mode = 1 and m.items.Count() = 0 then return true
    end if
    if key = "right" and m.current = "keyboard" and m.shown.Count() = 0 then return true
    if key = "options" and m.current = "mine" and m.items.Count() > 0
        openMenu(m.mine.itemFocused)
        return true
    end if
    return uiArrow(key)
end function
