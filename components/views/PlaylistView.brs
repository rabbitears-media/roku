' params.list is a Playlist of movies, tv or music. Each entry is one row,
' a container too; Play, and the remote's Play on a row, play the play
' order, which the server expands and this view reads whole, from the top or
' from that entry. OK on a row opens its page, and plays from a song.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.page = m.top
    m.list = invalid
    m.starting = false
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.global.observeFieldScoped("stateVersion", "onStateVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.global.observeFieldScoped("shownVersion", "onUncovered")
    m.top.observeField("visible", "onUncovered")
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("watch")
    m.global.unobserveFieldScoped("shownVersion")
    return invalid
end function

sub load()
    list = m.top.params.list
    m.music = list.kind = enumLibraries().music
    netLoad("container", { kind: enumKinds().playlist, id: list.id, profileId: m.global.profileId, music: m.music }, "onContainer")
end sub

' The place, its star and the states come first: the entries are drawn over them.
sub onContainer(event as object)
    r = event.getData()
    if not r.ok
        uiLoadFailed(m.top, r)
        return
    end if
    m.rows = r.data.rows
    m.progress = r.data.progress
    m.favorite = r.data.favorite
    m.states = r.data.states
    if m.list <> invalid
        refresh()
        return
    end if
    list = m.top.params.list
    args = { op: "listPlaylistEntries", params: { profileId: m.global.profileId, playlistId: list.id }, query: {} }
    netLoad("list", args, "onEntries")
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
    if m.controls.watched <> invalid
        m.controls.watched.icon = watchedButton(controlsRowsStatus(m.rows, m.states)).icon
        m.controls.watched.text = ""
    end if
    at = m.list.itemFocused
    root = CreateObject("roSGNode", "ContentNode")
    addRows(root, m.entries)
    m.list.content = root
    if at > 0 then m.list.jumpToItem = at
end sub

sub onEntries(event as object)
    r = event.getData()
    if not r.ok
        uiLoadFailed(m.top, r)
        return
    end if
    list = m.top.params.list
    m.entries = r.data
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
        buttons.Push(watchedControl(m.top, controlsRowsStatus(m.rows, m.states), true))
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
    root = CreateObject("roSGNode", "ContentNode")
    addRows(root, m.entries)
    m.list.content = root
    batchStart(m.list, r.rest)
    m.current = "play"
    refresh()
    m.layout = [m.rowIds, ["entries"]]
    if m.top.isInFocusChain() then uiFocus(m.current)
end sub

sub batchRows(rows as object)
    m.entries.Append(rows)
    addRows(m.list.content, rows)
end sub

sub addRows(root as object, entries as object)
    for each e in entries
        c = root.CreateChild("ContentNode")
        c.title = playlistEntryTitle(e)
        c.shortDescriptionLine1 = playlistEntryCaption(e)
        artId = playlistEntryArtId(e)
        c.hdPosterUrl = uiServerArt(playlistEntryArtPath(e))
        glyph = "movie"
        if e.collectionId <> invalid then glyph = "collection"
        if e.song <> invalid then glyph = "album"
        if e.video <> invalid then glyph = "video"
        if e.channel <> invalid then glyph = "channel"
        status = ""
        ' A container's row plays its play order, whose first title the entry does not name.
        if e.item <> invalid and (e.kind = enumKinds().movie or e.kind = enumKinds().episode)
            done = libraryResumeFraction({ item: e.item, state: m.states[e.itemId.ToStr()], video: false })
            if done <> invalid then c.addFields({ progress: done })
            status = libraryStateStatus(m.states[e.itemId.ToStr()])
        else if e.video <> invalid
            status = libraryStateStatus(e.video)
        end if
        current = controlsProgressOpen(m.progress) and m.progress.entryId = e.id
        c.addFields({ itemId: artId, rowWidth: 1128, glyph: glyph, watchStatus: status, current: current })
    end for
end sub

' entryId invalid plays from the place a playlist of movies, tv or YouTube
' is at, and a music playlist from the top.
sub play(entryId as dynamic, shuffle as boolean)
    if m.starting then return
    if entryId = invalid and not shuffle and not m.music
        containerPlay(container(), false)
        return
    end if
    m.starting = true
    m.entryId = entryId
    m.shuffle = shuffle
    m.notice.text = ""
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
    order = playOrderFrom(r.data, m.entryId)
    count = order.playables.Count()
    if count = 0 then return
    list = m.top.params.list
    if m.music
        at = order.index
        if m.shuffle then at = Rnd(count) - 1
        playSongs(order.playables, at, list.name, m.shuffle, list.id)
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
    route = controlsPlaylistRoute(list, r.data, order.index)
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
        netLoad("markAll", { profileId: m.global.profileId, itemIds: [m.top.params.list.id], watched: controlsRowsStatus(m.rows, m.states) <> "WATCHED" }, "onMarked")
    else if key = "OK" and m.current = "more"
        itemMenu(moreTarget())
    else
        return uiArrow(key)
    end if
    return true
end function

' More's menu for the playlist: its progress, Watch together on the title it
' plays now, and the audience of nothing, as playlists have no For.
function moreTarget() as object
    list = m.top.params.list
    c = container()
    t = { item: list, kind: enumKinds().playlist, container: c, progress: controlsProgressOpen(m.progress), together: not m.music, togetherItem: m.placeItem }
    return t
end function

' The place and the rows follow the profile's state, as after playback; a
' view the router dropped stops listening.
sub onStateVersion()
    if uiDropped(m.global, "stateVersion") then return
    if m.list <> invalid
        netLoad("container", { kind: enumKinds().playlist, id: m.top.params.list.id, profileId: m.global.profileId, music: m.music }, "onContainer")
    end if
end sub

' A smart playlist's rules read watch state across every title, so it
' reads under the once-a-minute rule; another playlist reloads only for a
' title it holds or its own progress.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") or m.list = invalid then return
    list = m.top.params.list
    if list.smart = true
        watchedList(true)
    else if liveTouches(event.getData(), liveIds([m.rows, list]))
        onWatchRead()
    end if
end sub

sub onWatchRead()
    netLoad("container", { kind: enumKinds().playlist, id: m.top.params.list.id, profileId: m.global.profileId, music: m.music }, "onContainer")
end sub

sub onUncovered()
    if not uiDropped(m.global, "shownVersion") then watchedShown()
end sub
