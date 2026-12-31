' params: { kind: "movie" or "show" } loads that library.
sub init()
    m.top.observeField("focusedChild", "onFocus")
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.view = "library"
    m.on = {}
    m.pick = invalid
    m.count = invalid
    m.note = ""
    m.all = []
    m.ids = {}
    m.titleIds = {}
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
    else if owed.stateVersion = true or owed.watch = true
        ' A read made for a change to something shown serves the list as one for the others.
        watchedNow()
        if owed.stateVersion = true then reloadStates()
        if owed.watch = true then onWatchRead()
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
    netDraw("grid", { kind: m.top.params.kind, profileId: m.global.profileId, kidsOnly: m.asked }, "onGrid")
end sub

sub reloadStates()
    netDraw("gridStates", { kind: m.top.params.kind, profileId: m.global.profileId }, "onGridStates")
end sub

' A change to a title, playlist or collection the view lists reads it at
' once; any other may move what the list follows, which reads under the
' once-a-minute rule.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") then return
    if liveTouches(event.getData(), m.ids)
        owe("watch")
    else
        watchedList(liveListFollows(m.view, m.sort))
    end if
end sub

sub onWatchRead()
    if m.view = "playlists"
        loadPlaylists()
        loadShared()
    else if m.view = "collections"
        loadCollections()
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
' those whose name, art, mark, bar or caption moved, which are made again;
' else the grid fills anew.
sub restate()
    list = keptTitles()
    same = m.grid.content <> invalid and list.Count() = m.items.Count()
    for i = 0 to list.Count() - 1
        if not same then exit for
        same = list[i].id = m.items[i].id
    end for
    if not same
        refill()
        return
    end if
    m.items = list
    root = m.grid.content
    for i = 0 to list.Count() - 1
        c = root.getChild(i)
        t = libraryTitleMarks(list[i], m.data.states, m.data.progress)
        if c.title <> itemTitle(list[i]) or c.hdPosterUrl <> uiArtUrl(list[i], "poster") or c.shortDescriptionLine1 <> t.caption or c.watchStep <> t.watchStep or not libraryFractionSame(c.progress, t.progress) then root.replaceChild(titleTile(list[i], m.data.states, m.data.progress, m.width, m.artHeight), i)
    end for
end sub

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

sub loadCollections()
    netDraw("list", { op: "listCollections", params: {}, query: {} }, "onCollections")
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

sub barFiltered()
    if rescoped() then load() else fill()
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
    m.all = r.data.items
    m.titleIds = {}
    for each x in m.all
        m.titleIds[x.id.ToStr()] = true
    end for
    ' A later answer of the library's own keeps the tiles it can.
    if m.view = "library" and m.grid.content <> invalid
        m.ids = m.titleIds
        restate()
        note = titleCount()
        if note <> m.note
            m.note = note
            drawBar()
        end if
    else
        refill()
    end if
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
    m.ids = m.titleIds
    m.items = keptTitles()
    m.note = titleCount()
    drawBar()
    root = CreateObject("roSGNode", "ContentNode")
    for each item in m.items
        root.appendChild(titleTile(item, m.data.states, m.data.progress, m.width, m.artHeight))
    end for
    m.grid.content = root
    m.empty.text = uiPick(m.items.Count() = 0, libraryEmptyText(m.top.params.kind, m.view), "")
end sub

' The count of the titles m.items lists, of all when the filters hide some.
function titleCount() as string
    if barOn() and m.count <> invalid then return formatCountOfAll(m.items.Count(), m.count, m.top.params.kind, false)
    return formatCountOf(m.items.Count(), m.top.params.kind)
end function

' The library's titles the filters keep, in the sort's order.
function keptTitles() as object
    list = libraryFilter(m.all, m.on, m.data.states, m.data.progress, m.data.favorites)
    if m.pick <> invalid then list = libraryOfGenre(list, m.pick.id)
    return librarySort(list, m.sort, m.data.states, m.data.progress, m.reversed)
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
    ' A station tile shows no watch mark, so what its programs do is no read.
    m.ids = {}
    if m.view <> "stations" then m.ids = liveIds([m.items])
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
    if m.view = "collections" then loadCollections()
    if m.view = "stations" then loadStations()
    fill()
end sub
