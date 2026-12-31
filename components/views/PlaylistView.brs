' params.list is a Playlist of movies, tv or music. Each entry is one row,
' a container too; Play, and the remote's Play on a row, play the play
' order, which the server expands and this view reads whole, from the top or
' from that entry's place. OK on a row opens its page, and plays from a song.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.list = invalid
    m.starting = false
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("playlistVersion", "onVersion")
    m.global.observeFieldScoped("libraryVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.global.observeFieldScoped("shownVersion", "onUncovered")
    m.top.observeField("visible", "onUncovered")
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("playlistVersion")
    m.global.unobserveFieldScoped("libraryVersion")
    m.global.unobserveFieldScoped("watch")
    m.global.unobserveFieldScoped("shownVersion")
    netDropAll()
    return invalid
end function

sub load()
    loadAt(invalid)
end sub

' keep is the entry a reload keeps in focus, whose entries load with the
' first batch; invalid for a fresh load.
sub loadAt(keep as dynamic)
    list = m.top.params.list
    m.music = list.kind = enumLibraries().music
    netDraw("container", { kind: enumKinds().playlist, id: list.id, profileId: m.global.profileId, music: m.music, entries: true, keep: keep }, "onContainer")
end sub

' The place, its star, the states and the entries. A reload updates the
' page in place, drawing it again only when its entries come or go, and
' one that fails leaves it as it is.
sub onContainer(event as object)
    r = event.getData()
    drawn = m.entries <> invalid
    if not r.ok
        if not drawn then uiLoadFailed(m.top, r)
        return
    end if
    m.rows = r.data.rows
    m.ids = liveIds([m.rows, m.top.params.list])
    m.progress = r.data.progress
    m.favorite = r.data.favorite
    m.states = r.data.states
    m.holder = r.data.holder
    m.entries = r.data.entries
    if not drawn or (m.list <> invalid) <> (m.entries.Count() > 0)
        draw(r.data.rest)
    else if m.list <> invalid
        batchStart(m.list, r.data.rest)
        refresh()
    end if
end sub

' What Play starts, and the rows and the control row as the place has them.
sub refresh()
    m.place = controlsContainerPlay(m.progress, m.rows)
    m.placeItem = invalid
    if m.place <> invalid
        order = playOrderFrom(m.rows, invalid)
        if m.place.index < order.playables.Count() then m.placeItem = order.playables[m.place.index]
    end if
    if m.controls.play <> invalid and m.place <> invalid
        m.controls.play.text = controlsPlayLabel(m.place.resuming)
        m.span.text = m.place.span
    end if
    watchedRefresh(controlsRowsStep(m.holder, m.rows, m.states))
    favoriteRefresh()
    if rowsRestate() then return
    at = m.list.itemFocused
    root = CreateObject("roSGNode", "ContentNode")
    addRows(root, m.entries)
    m.list.content = root
    if at > 0 and at < m.entries.Count() then m.list.jumpToItem = at
end sub

sub draw(rest as dynamic)
    focused = m.top.isInFocusChain()
    uiClear(m.top)
    m.controls = {}
    m.rings = {}
    m.list = invalid
    batchStop()
    list = m.top.params.list
    art = list.artItemId
    if art = invalid then art = list.id
    url = uiArtUrl(list, "poster")
    if list.imageUrl <> invalid then url = uiServerArt(list.imageUrl)
    uiArt(m.top, { id: art }, "poster", uiMargin(), uiMargin(), 360, 360, url, "playlist")
    title = uiLabel(m.top, list.name, 60, true, "text", uiMargin(), 476, 560)
    title.maxLines = 2
    y = 476 + Int(title.boundingRect().height) + 12
    uiFacts(m.top, [{ text: playlistCaption(list) }, { text: formatDuration(list.durationMs) }, { icon: "lucide-sparkles.png", show: list.smart = true }], uiMargin(), y)
    m.notice = uiLabel(m.top, "", 26, false, "dim", uiMargin(), y + 70, 560)
    if m.entries.Count() = 0
        uiLabel(m.top, "Nothing in this playlist yet.", 28, false, "dim", 704, 196)
        m.current = invalid
        ' The focused control is gone; the view keeps focus so Back still works.
        if focused then m.top.setFocus(true)
        watchedRedrawn()
        return
    end if
    m.place = controlsContainerPlay(m.progress, m.rows)
    label = "Play"
    span = ""
    if m.place <> invalid
        label = controlsPlayLabel(m.place.resuming)
        span = m.place.span
    end if
    m.controls.play = uiButton(m.top, "play", label, "p", 0, 0, true, "lucide-play-filled.png")
    m.controls.shuffle = uiButton(m.top, "shuffle", "", "s", 0, 0, true, "lucide-shuffle.png")
    buttons = [m.controls.play, m.controls.shuffle]
    ids = ["play", "shuffle"]
    if not m.music
        buttons.Push(watchedControl(m.top, controlsRowsStep(m.holder, m.rows, m.states), true))
        ids.Push("watched")
    end if
    buttons.Push(favoriteControl(m.top, true))
    ids.Push("favorite")
    m.controls.more = uiButton(m.top, "more", "", "s", 0, 0, true, "lucide-ellipsis.png")
    buttons.Push(m.controls.more)
    ids.Push("more")
    m.span = containerRow(m.top, buttons, span, 704, uiMargin(), 20, 380)
    m.rowIds = ids
    m.list = m.top.CreateChild("MarkupList")
    m.list.itemComponentName = "EntryItem"
    uiGridLayout(m.list, 704, 196, 1128, 96, 0, 6)
    m.list.numRows = 8
    m.list.vertFocusAnimationStyle = "floatingFocus"
    m.list.drawFocusFeedback = false
    m.list.observeFieldScoped("itemSelected", "onEntry")
    m.controls.entries = m.list
    batchStart(m.list, rest)
    if m.current = invalid or m.controls[m.current] = invalid then m.current = "play"
    refresh()
    m.layout = [m.rowIds, ["entries"]]
    if focused then uiFocus(m.current)
    watchedRedrawn()
end sub

sub batchRows(rows as object)
    m.entries.Append(rows)
    addRows(m.list.content, rows)
end sub

sub addRows(root as object, entries as object)
    for each e in entries
        root.appendChild(entryRow(e))
    end for
end sub

function entryRow(e as object) as object
    f = entryFields(e)
    c = CreateObject("roSGNode", "ContentNode")
    c.title = f.title
    c.shortDescriptionLine1 = f.caption
    c.hdPosterUrl = f.art
    c.addFields({ entryId: e.id, itemId: f.itemId, rowWidth: 1128, glyph: f.glyph, watchStep: f.watchStep, current: f.current })
    if f.progress <> invalid then c.addFields({ progress: f.progress })
    return c
end function

' What a row shows of entry e: progress is the resume bar's fill, invalid for none.
function entryFields(e as object) as object
    glyph = "movie"
    if e.collectionId <> invalid then glyph = "collection"
    if e.song <> invalid then glyph = "album"
    if e.video <> invalid then glyph = "video"
    if e.channel <> invalid then glyph = "channel"
    f = { title: playlistEntryTitle(e), caption: playlistEntryCaption(e), art: uiServerArt(playlistEntryArtPath(e)), itemId: playlistEntryArtId(e), glyph: glyph, watchStep: libraryEntryStep(e, m.states), progress: invalid, current: controlsProgressOpen(m.progress) and m.progress.entryId = e.id }
    ' A container's row plays its play order, whose first title the entry does not name.
    if e.item <> invalid and (e.kind = enumKinds().movie or e.kind = enumKinds().episode)
        f.progress = libraryResumeFraction({ item: e.item, state: m.states[e.itemId.ToStr()], video: false })
    end if
    return f
end function

' Rows of the same entries in the same order are kept, but for those whose
' fields moved, which are made again; false, with the rows as they were,
' when the entries differ.
function rowsRestate() as boolean
    root = m.list.content
    if root = invalid or root.getChildCount() <> m.entries.Count() then return false
    for i = 0 to m.entries.Count() - 1
        if root.getChild(i).entryId <> m.entries[i].id then return false
    end for
    for i = 0 to m.entries.Count() - 1
        c = root.getChild(i)
        f = entryFields(m.entries[i])
        if c.title <> f.title or c.shortDescriptionLine1 <> f.caption or c.hdPosterUrl <> f.art or c.itemId <> f.itemId or c.glyph <> f.glyph or c.watchStep <> f.watchStep or c.current <> f.current or not libraryFractionSame(c.progress, f.progress)
            root.replaceChild(entryRow(m.entries[i]), i)
        end if
    end for
    return true
end function

' entryId invalid plays from the place a playlist of movies, tv or YouTube
' is at, and a music playlist from the top. A music playlist reads its play
' order first, as it holds none; another starts from the rows held.
sub play(entryId as dynamic, shuffle as boolean)
    if m.starting then return
    if entryId = invalid and not shuffle and not m.music
        containerPlay(container(), false)
        return
    end if
    m.entryId = entryId
    m.shuffle = shuffle
    m.notice.text = ""
    if not m.music
        playRows(m.rows)
        return
    end if
    m.starting = true
    netLoad("playOrder", { profileId: m.global.profileId, playlistId: m.top.params.list.id }, "onOrder")
end sub

' The playlist as container.brs plays and moves it.
function container() as object
    list = m.top.params.list
    return { kind: enumKinds().playlist, id: list.id, name: list.name, progress: m.progress }
end function

sub onOrder(event as object)
    m.starting = false
    r = event.getData()
    if not r.ok
        m.notice.text = "Couldn't play: " + r.message
        return
    end if
    playRows(r.data)
end sub

sub playRows(rows as object)
    order = playOrderFrom(rows, m.entryId, m.states)
    count = order.playables.Count()
    if count = 0 or order.index = invalid then return
    list = m.top.params.list
    if m.music
        at = order.index
        if m.shuffle then at = Rnd(count) - 1
        playSongs(order.playables, at, list.name, m.shuffle, list.id, playOrderMore(m.global.profileId, list.id, rows, order.playables))
        return
    end if
    ' A shuffle keeps no place: it sends no index.
    if m.shuffle
        n = libraryQueueNext(controlsShufflePlayables(order.playables, libraryDraw))
        if n <> invalid
            n.to = "player"
            m.top.navigate = n
        end if
        return
    end if
    route = controlsPlaylistRoute(list, rows, order.index)
    if route <> invalid then m.top.navigate = route
end sub

sub onEntry(event as object)
    e = m.entries[event.getData()]
    route = playlistEntryRoute(e)
    if route <> invalid
        m.top.navigate = route
    else if e.song <> invalid
        play(e.id, false)
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.list = invalid then return false
    key = uiPlayKey(key)
    if itemMenuKey(key) then return true
    if key = "play" and m.current = "entries" and m.entries.Count() > 0
        play(m.entries[m.list.itemFocused].id, false)
        return true
    end if
    if key = "options" and m.current = "entries" and m.music and m.entries.Count() > 0
        e = m.entries[m.list.itemFocused]
        if e.song <> invalid then itemMenu(itemMenuSong(e.song, invalid))
        return true
    end if
    if key = "OK" and m.current = "play"
        play(invalid, false)
    else if key = "OK" and m.current = "shuffle"
        play(invalid, true)
    else if key = "OK" and m.current = "favorite"
        favoriteToggle(enumKinds().playlist, m.top.params.list.id)
    else if key = "OK" and m.current = "watched"
        netLoad("markAll", { profileId: m.global.profileId, itemIds: [m.top.params.list.id], watched: controlsRowsStep(m.holder, m.rows, m.states) < 100 }, "onMarked")
    else if key = "OK" and m.current = "more"
        itemMenu(moreTarget())
    else
        return uiArrow(key)
    end if
    return true
end function

' More's menu for the playlist: its progress, Watch together on the title it
' plays now, the audience of nothing, as playlists have no For, and for an
' adult Add to playlist and Add to station, which add its items.
function moreTarget() as object
    list = m.top.params.list
    c = container()
    t = { item: list, kind: enumKinds().playlist, container: c, progress: controlsProgressOpen(m.progress), together: not m.music, togetherItem: m.placeItem }
    t.addIds = playlistAddIds(m.entries, m.rows, m.music)
    if m.music and batchMore() then t.addRest = m.batch.rest
    t.addable = itemMenuAdds() and t.addIds.Count() > 0
    return t
end function

' The place and the rows read again for whatever the view owes; a music
' playlist's rows show no watch state.
sub onOwed(owed as object)
    if m.music then owed.Delete("stateVersion")
    if m.entries <> invalid and owed.Count() > 0 then onWatchRead()
end sub

' A smart playlist's rules read watch state across every title, so it
' reads under the once-a-minute rule; another playlist reloads only for a
' title it holds or its own progress.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") or m.entries = invalid then return
    if m.top.params.list.smart = true
        watchedList(true)
    else if liveTouches(event.getData(), m.ids)
        owe("watch")
    end if
end sub

sub onWatchRead()
    keep = invalid
    if m.list <> invalid then keep = m.list.itemFocused
    loadAt(keep)
end sub

sub onUncovered()
    if uiDropped(m.global, "shownVersion") then return
    owedShown()
    watchedShown()
end sub
