' params.kind is music or youtube. Sorting and filtering are mostly the
' server's, so every view, sort or filter change reloads the listing. Each
' view keeps its own filters while the app runs.
sub init()
    m.top.observeField("focusedChild", "onFocus")
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.items = []
    m.list = invalid
    m.total = invalid
    m.all = invalid
    m.ids = {}
    m.note = ""
    m.x = uiMargin()
    m.on = {}
    m.pick = invalid
    m.kept = {}
    m.genres = []
    m.channels = []
    m.grid = invalid
    m.shape = ""
    m.shared = false
    m.sorts = { albums: "added", songs: "title", videos: "newest", channels: "title" }
    m.reversed = {}
end sub

sub onParams()
    m.music = m.top.params.kind = enumLibraries().music
    ' The view is this device's and each list's sort the profile's, kept
    ' across launches.
    r = registryOpen()
    stored = r.Read(registryViewKey(m.top.params.kind))
    ' A kid's remembered Playlists stays until the server says none is shared.
    m.shared = stored = "playlists"
    m.view = libraryStoredView(m.top.params.kind, stored, profileIsAdult(m.global.me.profiles, m.global.profileId) or m.shared)
    ' A sort no longer offered falls back in its default direction; a stored
    ' Oldest is Newest reversed, as on tvOS.
    for each chip in m.sorts
        stored = r.Read(sortKey(chip))
        for each s in libraryMediaSorts(chip)
            if s[0] = stored
                m.sorts[chip] = stored
                m.reversed[chip] = registryFlag(r.Read(sortKey(chip) + ".reversed"))
            end if
        end for
        if chip = "videos" and stored = "oldest" then m.reversed.videos = true
    end for
    m.current = m.view
    m.bar = m.top.CreateChild("Group")
    m.bar.translation = [0, 172]
    drawBar()
    m.global.observeFieldScoped("stationVersion", "onVersion")
    m.global.observeFieldScoped("playlistVersion", "onVersion")
    loadShared()
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("libraryVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.global.observeFieldScoped("shownVersion", "onUncovered")
    m.top.observeField("visible", "onUncovered")
    m.empty = uiLabel(m.top, "", 30, false, "dim", m.x, 300)
    load()
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stationVersion")
    m.global.unobserveFieldScoped("playlistVersion")
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("libraryVersion")
    m.global.unobserveFieldScoped("watch")
    m.global.unobserveFieldScoped("shownVersion")
    netDropAll()
    return invalid
end function

' A scan, or the stations or playlists showing, load again as the server
' says they changed, keeping their place; unwatched dots follow playback,
' and Favorites a star toggled.
sub onOwed(owed as object)
    if owed.playlistVersion = true then loadShared()
    listing = { stations: "stationVersion", playlists: "playlistVersion" }[m.view]
    if owed.libraryVersion = true or (listing <> invalid and owed[listing] = true)
        if owed.libraryVersion = true
            m.channels = []
            m.genres = []
        end if
        reload()
    else if owed.watch = true or (owed.stateVersion = true and (not m.music or m.on.DoesExist("favorites")))
        reload()
    end if
end sub

' A load serves the list as a read for the watch changes before it. keep is
' the tile a reload keeps in focus, invalid for a fresh load.
sub load(keep = invalid as dynamic)
    watchedNow()
    batchStop()
    m.keep = keep
    args = { kind: m.top.params.kind, chip: m.view, sort: m.sorts[m.view], reversed: barReversed(), profileId: m.global.profileId, genres: m.genres.Count() = 0, channels: m.channels.Count() = 0, on: m.on, keep: keep }
    if m.pick <> invalid then args.filterId = m.pick.id
    netDraw("media", args, "onMedia")
end sub

sub onMedia(event as object)
    r = event.getData()
    if not r.ok
        m.items = []
        m.ids = {}
        ' drawBar drops an empty grid from the layout, out of reach but not out of sight.
        if m.grid <> invalid then m.grid.content = invalid
        m.empty.text = ""
        m.note = uiListFailedText(r)
        drawBar()
        return
    end if
    if r.data.genres.Count() > 0 then m.genres = r.data.genres
    if r.data.channels.Count() > 0 then m.channels = r.data.channels
    m.items = r.data.items
    ' Only YouTube's onWatch reads them.
    m.ids = invalid
    if not m.music then m.ids = liveIds([m.items])
    m.list = r.data.list
    m.total = r.data.total
    m.all = r.data.all
    if m.view = "videos" then m.all = libraryVideoCount(m.channels)
    fill(r.data.rest)
end sub

function sortKey(chip as string) as string
    return registrySortKey(m.top.params.kind, m.global.profileId, chip)
end function

function barSorts() as object
    return libraryMediaSorts(m.view)
end function

function barSorted() as string
    return m.sorts[m.view]
end function

function barReversed() as boolean
    return m.reversed[m.view] = true
end function

sub barSort(sort as string, reversed as boolean)
    m.sorts[m.view] = sort
    m.reversed[m.view] = reversed
    listingSortSave(sortKey(m.view), sort, reversed)
    load()
end sub

' Genre picks Music's albums, artists and songs, Channel YouTube's videos.
function barPicks() as object
    pick = barTabs().pick
    list = []
    if pick = "genre" then list = m.genres
    if pick = "channel" then list = m.channels
    out = []
    for each f in list
        name = f.name
        if name = invalid then name = f.title
        out.Push({ id: f.id, name: name })
    end for
    return out
end function

sub barFiltered()
    load()
end sub

' Artists and channels are round, albums, songs, music playlists and
' stations square, videos wide.
function shapeOf(chip as string) as string
    if chip = "artists" or chip = "channels" then return "round"
    if m.music or chip = "playlists" or chip = "stations" then return "square"
    return "wide"
end function

sub makeGrid(shape as string)
    m.shape = shape
    columns = 7
    if shape = "wide" then columns = 4
    m.width = (uiScreenWidth() - 2 * m.x - (columns - 1) * 28) \ columns
    m.artHeight = m.width
    if shape = "wide" then m.artHeight = Int(m.width * 9 / 16)
    ' Station tiles have a second caption line.
    listingGrid(columns, m.artHeight + 112)
end sub

sub fill(rest as dynamic)
    if shapeOf(m.view) <> m.shape then makeGrid(shapeOf(m.view))
    batchStart(m.grid, rest)
    root = CreateObject("roSGNode", "ContentNode")
    addTiles(root, m.items)
    m.grid.content = root
    if m.keep <> invalid and m.keep > 0 and m.keep < m.items.Count() then m.grid.jumpToItem = m.keep
    m.empty.text = uiPick(m.items.Count() = 0, libraryEmptyText(m.top.params.kind, m.view, barOn()), "")
    countNote()
end sub

sub countNote()
    noun = libraryTileKinds()[m.view].noun
    m.note = formatCountOfTotal(m.total, m.items.Count(), noun, batchMore())
    shown = m.items.Count()
    if m.total <> invalid then shown = m.total
    if barOn() and m.all <> invalid then m.note = formatCountOfAll(shown, m.all, noun, m.total = invalid and batchMore())
    drawBar()
end sub

sub addTiles(root as object, rows as object)
    today = formatToday()
    if m.view = "stations"
        for each x in rows
            root.appendChild(stationTile(x, m.width, m.artHeight))
        end for
        return
    end if
    if m.view = "playlists"
        for each x in rows
            listingPlaylistTile(root, x)
        end for
        return
    end if
    for each x in rows
        t = { title: x.title, caption: "", artId: x.id, watchStep: -1 }
        if m.view = "albums" or m.view = "songs" then t.caption = x.artistName
        if m.view = "songs" then t.artId = x.albumId
        if m.view = "artists" then t = { title: x.name, caption: formatCountOf(x.albumCount, "album"), artId: x.id, watchStep: -1 }
        if m.view = "channels" then t.caption = formatChannelCaption(x)
        if m.view = "videos"
            t.caption = formatVideoSubline(x, today, true)
            t.watchStep = libraryStateStep(x)
        end if
        c = root.CreateChild("ContentNode")
        c.title = t.title
        c.shortDescriptionLine1 = t.caption
        c.hdPosterUrl = ""
        colorId = x.id
        if t.artId <> invalid
            c.hdPosterUrl = uiArtUrl(x, "poster")
            colorId = t.artId
        end if
        c.addFields({ itemId: colorId, artWidth: m.width, artHeight: m.artHeight, watchStep: t.watchStep, glyph: m.view, round: shapeOf(m.view) = "round" })
        if m.view = "videos"
            done = libraryResumeFraction({ item: x, state: x, video: true })
            if done <> invalid then c.addFields({ progress: done })
        end if
    end for
end sub

sub onPick(event as object)
    i = event.getData()
    x = m.items[i]
    route = libraryTileRoute(m.view, x)
    if route <> invalid
        m.top.navigate = route
    else if m.view = "songs"
        playFrom(i)
    else if m.view = "stations"
        stationTuneIn(x)
    end if
end sub

' The songs list plays on from song i.
sub playFrom(i as integer)
    ' A copy: the player appends the rows it loads as the queue plays.
    songs = []
    songs.Append(m.items)
    more = invalid
    if m.list <> invalid
        more = {}
        more.Append(m.list)
        more.offset = m.items.Count()
        more.total = m.total
    end if
    playSongs(songs, i, "Songs", false, invalid, more)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if itemMenuKey(key) then return true
    ' A track plays as OK plays it.
    if key = "play" and m.view = "songs" and m.current = "grid" and m.items.Count() > 0
        playFrom(m.grid.itemFocused)
        return true
    end if
    if listingMenuKey(key) then return true
    ' A tile without a menu, a station's, still takes the options key.
    if key = "options" and m.current = "grid" and m.grid <> invalid and m.items.Count() > 0 then return true
    if barKey(key) then return true
    if key = "OK" and m.current = m.view
        ' The view showing stays as it is.
    else if key = "OK" and m.current <> "grid"
        choose(m.current)
    else
        return uiArrow(key)
    end if
    return true
end function

sub choose(chip as string)
    m.kept[m.view] = { on: m.on, pick: m.pick }
    m.view = chip
    kept = m.kept[m.view]
    if kept = invalid then kept = { on: {}, pick: invalid }
    m.on = kept.on
    m.pick = kept.pick
    listingKeep([[registryViewKey(m.top.params.kind), m.view]])
    m.items = []
    m.ids = {}
    m.total = invalid
    m.all = invalid
    m.note = ""
    if m.grid <> invalid then m.grid.content = invalid
    drawBar()
    load()
end sub

' A change to a title or playlist a YouTube list holds reads it at once; any
' other may move what the list follows, which reads under the once-a-minute
' rule.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") then return
    if not m.music and liveTouches(event.getData(), m.ids)
        owe("watch")
    else
        watchedList(liveListFollows(m.view, m.sorts[m.view]))
    end if
end sub

sub onWatchRead()
    reload()
end sub

sub reload()
    keep = invalid
    if m.grid <> invalid then keep = m.grid.itemFocused
    load(keep)
end sub

sub onUncovered()
    if uiDropped(m.global, "shownVersion") then return
    owedShown()
    watchedShown()
end sub
