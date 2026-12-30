' params: { kind: "movie" or "show" } loads that library.
sub init()
    m.top.observeField("focusedChild", "onFocus")
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.view = "library"
    m.on = {}
    m.pick = invalid
    m.genreIds = invalid
    m.genreOf = ""
    m.genreAsk = ""
    m.count = invalid
    m.note = ""
    m.all = []
    m.items = []
    m.playlists = []
    m.collections = []
    m.stations = []
    m.totals = {}
    m.kidsOnly = false
    m.shared = false
    m.grid = invalid
    m.listed = ""
    m.data = { states: {}, progress: {}, genres: [], favorites: {} }
    m.top.observeField("visible", "onUncovered")
end sub

sub onParams()
    m.sortKey = registrySortKey(m.top.params.kind, m.global.profileId, "library")
    r = registryOpen()
    stored = r.Read(m.sortKey)
    m.sort = libraryStoredSort(stored)
    ' A sort no longer offered falls back in its default direction.
    m.reversed = (m.sort = stored and registryFlag(r.Read(m.sortKey + ".reversed")))
    m.x = uiMargin()
    m.columns = 7
    makeGrid(false)
    m.current = "grid"
    m.bar = m.top.CreateChild("Group")
    m.bar.translation = [0, 172]
    drawBar()
    m.empty = uiLabel(m.top, "", 30, false, "dim", m.x, 300)
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("libraryVersion", "onVersion")
    m.global.observeFieldScoped("stationVersion", "onVersion")
    m.global.observeFieldScoped("playlistVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.global.observeFieldScoped("shownVersion", "onUncovered")
    load()
    loadShared()
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("libraryVersion")
    m.global.unobserveFieldScoped("stationVersion")
    m.global.unobserveFieldScoped("playlistVersion")
    m.global.unobserveFieldScoped("watch")
    m.global.unobserveFieldScoped("shownVersion")
    netDropAll()
    return invalid
end function

' The titles load again as a scan changes the library, their states as
' watch states change, and the stations or playlists showing as the server
' says they changed.
sub onOwed(owed as object)
    if owed.libraryVersion = true
        load()
    else if owed.stateVersion = true
        reloadStates()
    end if
    if m.view = "stations" and owed.stationVersion = true then loadStations()
    if m.view = "playlists" and owed.playlistVersion = true then loadPlaylists()
    if owed.playlistVersion = true then loadShared()
end sub

' Posters, or wide tiles four across with two caption lines for stations.
sub makeGrid(wide as boolean)
    if m.grid <> invalid and m.wide = wide then return
    m.wide = wide
    columns = m.columns
    if wide then columns = 4
    m.width = (uiScreenWidth() - uiMargin() - m.x - (columns - 1) * 28) \ columns
    m.artHeight = Int(m.width * 1.5)
    extra = 80
    if wide
        m.artHeight = Int(m.width * 9 / 16)
        extra = 112
    end if
    listingGrid(columns, m.artHeight + extra)
end sub

sub load()
    m.asked = libraryKidsOnly(m.on, profileHidesKids(m.global.me.profiles, m.global.profileId))
    m.askedGenre = ""
    args = { kind: m.top.params.kind, profileId: m.global.profileId, kidsOnly: m.asked }
    if m.pick <> invalid
        args.genreId = m.pick.id
        m.askedGenre = m.pick.id
    end if
    netDraw("grid", args, "onGrid")
end sub

sub reloadStates()
    netDraw("gridStates", { kind: m.top.params.kind, profileId: m.global.profileId }, "onGridStates")
end sub

' A watch change names no title this list shows.
sub onWatch()
    if uiDropped(m.global, "watch") then return
    watchedList(liveListFollows(m.view, m.sort))
end sub

sub onWatchRead()
    if m.view = "playlists"
        loadPlaylists()
        loadShared()
    else if m.view = "collections"
        netDraw("list", { op: "listCollections", params: {}, query: {} }, "onCollections")
    else
        reloadStates()
    end if
end sub

sub onUncovered()
    if uiDropped(m.global, "shownVersion") then return
    owedShown()
    watchedShown()
end sub

sub onGridStates(event as object)
    r = event.getData()
    if not r.ok then return
    m.data.Append(r.data)
    if m.view = "library" then restate()
end sub

' Titles listed as before and in the same order keep their tiles but for
' those whose mark, bar or caption moved, which are made again; else the
' grid fills anew.
sub restate()
    list = titles()
    same = m.grid.content <> invalid and list.Count() = m.items.Count()
    for i = 0 to list.Count() - 1
        if not same then exit for
        same = list[i].id = m.items[i].id
    end for
    if not same
        refill()
        return
    end if
    root = m.grid.content
    for i = 0 to list.Count() - 1
        c = root.getChild(i)
        t = titleMarks(list[i])
        if c.shortDescriptionLine1 <> t.caption or c.watchStep <> t.watchStep or not sameFraction(c.progress, t.progress) then root.replaceChild(titleTile(list[i]), i)
    end for
end sub

function sameFraction(a as dynamic, b as dynamic) as boolean
    if a = invalid or b = invalid then return a = invalid and b = invalid
    return a = b
end function

' Whether the filters need the titles loaded the other way: an adult who
' hides kids' content has the Kids filter's titles from the server, apart
' from the rest.
function rescoped() as boolean
    if m.view <> "library" then return false
    return libraryKidsOnly(m.on, profileHidesKids(m.global.me.profiles, m.global.profileId)) <> m.kidsOnly
end function

sub loadPlaylists()
    kind = libraryKindOf(m.top.params.kind)
    netDraw("list", { op: "listPlaylists", params: { profileId: m.global.profileId }, query: { kind: kind } }, "onPlaylists")
end sub

sub loadStations()
    netDraw("list", { op: "listStations", params: {}, query: { kind: libraryKindOf(m.top.params.kind) } }, "onStations")
end sub

function barSorts() as object
    if m.view <> "library" then return []
    sorts = []
    for each sort in librarySorts()
        sorts.Push([sort, { added: "Recently added", title: "Title", watched: "Last watched", year: "Released" }[sort]])
    end for
    return sorts
end function

function barSorted() as string
    return m.sort
end function

function barReversed() as boolean
    return m.reversed
end function

sub barSort(sort as string, reversed as boolean)
    m.sort = sort
    m.reversed = reversed
    listingSortSave(m.sortKey, sort, reversed)
    fill()
end sub

function barPicks() as object
    if m.view <> "library" then return []
    return m.data.genres
end function

' A genre not yet asked loads its ids first.
sub barFiltered()
    if rescoped()
        load()
    else if m.pick <> invalid and m.pick.id <> m.genreOf
        m.genreAsk = m.pick.id
        netDraw("genre", { kind: m.top.params.kind, genreId: m.pick.id, kidsOnly: m.kidsOnly }, "onGenreItems")
    else
        fill()
    end if
end sub

sub onGrid(event as object)
    r = event.getData()
    if not r.ok
        m.note = uiListFailedText(r)
        drawBar()
        return
    end if
    ' A library opens on its first poster.
    if m.grid.content = invalid then m.current = "grid"
    m.data = r.data
    m.kidsOnly = m.asked
    if not m.asked then m.count = r.data.items.Count()
    m.genreIds = r.data.genreIds
    m.genreOf = m.askedGenre
    m.all = r.data.items
    refill()
end sub

' A reload keeps the same title in focus while it stays listed.
sub refill()
    was = invalid
    at = m.grid.itemFocused
    if m.grid.content <> invalid and at >= 0 and at < m.items.Count() then was = m.items[at].id
    fill()
    for i = 0 to m.items.Count() - 1
        if m.items[i].id = was then m.grid.jumpToItem = i
    end for
end sub

sub fill()
    listing = { playlists: m.playlists, collections: m.collections, stations: m.stations }[m.view]
    if listing <> invalid
        fillListing(listing)
        return
    end if
    makeGrid(false)
    m.listed = ""
    m.items = titles()
    m.note = formatCountOf(m.items.Count(), m.top.params.kind)
    if barOn() and m.count <> invalid then m.note = formatCountOfAll(m.items.Count(), m.count, m.top.params.kind, false)
    drawBar()
    root = CreateObject("roSGNode", "ContentNode")
    for each item in m.items
        root.appendChild(titleTile(item))
    end for
    m.grid.content = root
    m.empty.text = uiPick(m.items.Count() = 0, libraryEmptyText(m.top.params.kind, m.view), "")
end sub

' The library's titles the filters keep, in the sort's order.
function titles() as object
    list = libraryFilter(m.all, m.on, m.data.states, m.data.progress, m.data.favorites)
    if m.pick <> invalid and m.pick.id = m.genreOf
        kept = []
        for each item in list
            if m.genreIds.DoesExist(item.id.ToStr()) then kept.Push(item)
        end for
        list = kept
    end if
    return librarySort(list, m.sort, m.data.states, m.data.progress, m.reversed)
end function

function titleTile(item as object) as object
    t = titleMarks(item)
    c = CreateObject("roSGNode", "ContentNode")
    c.title = itemTitle(item)
    c.shortDescriptionLine1 = t.caption
    c.hdPosterUrl = uiArtUrl(item, "poster")
    c.addFields({ itemId: item.id, artWidth: m.width, artHeight: m.artHeight, watchStep: t.watchStep, glyph: item.kind })
    if t.progress <> invalid then c.addFields({ progress: t.progress })
    return c
end function

' What of a title's tile follows its watch state.
function titleMarks(item as object) as object
    return { caption: libraryCaption(item, m.data.progress), watchStep: libraryTileStep(item, m.data.states, m.data.progress), progress: libraryResumeFraction({ item: item, state: m.data.states[item.id.ToStr()], video: false }) }
end function

' The profile's playlists of this tab's kind or the collections it may see,
' as posters, or this tab's kind of stations, as wide tiles.
sub fillListing(items as object)
    makeGrid(m.view = "stations")
    ' A listing loaded again keeps its place.
    at = -1
    if m.listed = m.view then at = m.grid.itemFocused
    m.listed = m.view
    m.items = items
    countNote()
    root = CreateObject("roSGNode", "ContentNode")
    addTiles(root, m.items)
    m.grid.content = root
    ' Until the view's list has answered, an empty one is not known to be empty.
    m.empty.text = uiPick(m.items.Count() = 0 and m.totals.DoesExist(m.view), libraryEmptyText(m.top.params.kind, m.view), "")
    if at > 0 and at < m.items.Count() then m.grid.jumpToItem = at
end sub

sub countNote()
    noun = libraryTileKinds()[m.view].noun
    m.note = formatCountOfTotal(m.totals[m.view], m.items.Count(), noun, batchMore())
    drawBar()
end sub

sub addTiles(root as object, rows as object)
    for each x in rows
        if m.view = "stations"
            root.appendChild(stationTile(x, m.width, m.artHeight))
        else if m.view = "playlists"
            listingPlaylistTile(root, x)
        else
            c = root.CreateChild("ContentNode")
            c.title = x.name
            c.shortDescriptionLine1 = collectionCaption(x)
            c.hdPosterUrl = uiArtUrl(x, "poster")
            c.addFields({ itemId: x.id, artWidth: m.width, artHeight: m.artHeight, watchStep: libraryCollectionStep(x), glyph: "collection" })
        end if
    end for
end sub

sub onStations(event as object)
    r = event.getData()
    if r.ok then m.stations = r.data
    listed("stations", r)
end sub

sub onCollections(event as object)
    r = event.getData()
    if r.ok then m.collections = r.data
    listed("collections", r)
end sub

sub onPlaylists(event as object)
    r = event.getData()
    if r.ok then m.playlists = r.data
    listed("playlists", r)
end sub

' The view's further batches load while it shows. Choosing the view drew
' its grid, so fill keeps the m.grid the batches watch; a reply for a view
' no longer showing is kept for when it is chosen again.
sub listed(view as string, r as object)
    if r.ok then m.totals[view] = r.total
    if m.view <> view then return
    if r.ok then batchStart(m.grid, r.rest)
    fill()
end sub

sub onPick(event as object)
    x = m.items[event.getData()]
    if m.view = "stations"
        stationTuneIn(x)
    else if m.view = "library"
        m.top.navigate = { to: "details", item: x }
    else
        m.top.navigate = libraryTileRoute(m.view, x)
    end if
end sub

sub onGenreItems(event as object)
    r = event.getData()
    if r.ok
        m.genreIds = r.data
        m.genreOf = m.genreAsk
    else if m.pick <> invalid and m.pick.id = m.genreAsk
        m.pick = invalid
    end if
    fill()
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if listingMenuKey(key) then return true
    if barKey(key) then return true
    if key = "OK" and m.current <> "grid"
        if m.current <> m.view then choose(m.current)
        return true
    end if
    return uiArrow(key)
end function

sub choose(view as string)
    batchStop()
    m.view = view
    if m.view = "playlists" then loadPlaylists()
    if m.view = "collections" then netDraw("list", { op: "listCollections", params: {}, query: {} }, "onCollections")
    if m.view = "stations" then loadStations()
    fill()
end sub
