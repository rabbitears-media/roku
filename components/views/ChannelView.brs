' params.channel is a YouTubeChannel.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("libraryVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.top.observeField("visible", "owedShown")
    m.page = invalid
    m.controls = {}
    m.rings = {}
    m.layout = []
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("libraryVersion")
    m.global.unobserveFieldScoped("watch")
    netDropAll()
    return invalid
end function

sub onOwed(_owed as object)
    load()
end sub

sub load()
    netDraw("channel", { channelId: m.top.params.channel.id, profileId: m.global.profileId }, "onChannel")
end sub

sub onChannel(event as object)
    r = event.getData()
    focused = m.top.isInFocusChain()
    uiClear(m.top)
    batchStop()
    m.controls = {}
    m.rings = {}
    if not r.ok
        m.page = invalid
        uiLoadFailed(m.top, r)
        ' The focused control is gone; the view keeps focus so Back still works.
        if focused then m.top.setFocus(true)
        return
    end if
    m.channel = r.data.channel
    m.videos = r.data.videos
    m.resume = r.data.resume
    m.favorite = r.data.favorite
    today = formatToday()
    m.page = m.top.CreateChild("Group")
    c = m.channel
    uiRound(m.page, c.id, uiMargin(), uiMargin(), 280, "channel", uiArtUrl(c, "poster"))
    overview = c.overview
    facts = [formatCountOf(c.videoCount, "video"), formatCount(c.unwatchedCount) + " unwatched"]
    if c.lastVideoOn <> invalid then facts.Push("Last video " + formatAgo(c.lastVideoOn, today))
    x = 432
    uiLabel(m.page, c.title, 76, true, "text", x, 90)
    parts = []
    for each f in facts
        parts.Push({ text: f })
    end for
    uiFacts(m.page, parts, x, 192)
    row = []
    m.layout = [controlsButtonIds(m.videos.Count() > 0, m.videos.Count() > 0)]
    if m.videos.Count() > 0
        m.controls.play = uiButton(m.page, "play", controlsPlayLabel(m.resume <> invalid), "p", 0, 0, false, "lucide-play-filled.png")
        row.Push(m.controls.play)
        m.controls.shuffle = uiButton(m.page, "shuffle", "", "s", 0, 0, false, "lucide-shuffle.png")
        row.Push(m.controls.shuffle)
    end if
    overall = libraryChannelStep(c)
    m.allWatched = overall = 100
    row.Push(watchedControl(m.page, overall))
    row.Push(favoriteControl(m.page))
    m.controls.more = uiButton(m.page, "more", "", "s", 0, 0, false, "lucide-ellipsis.png")
    row.Push(m.controls.more)
    uiRow(row, x, 250, 24)
    if overview <> invalid
        l = uiLabel(m.page, overview, 28, false, "sub", x, 360, 1100)
        l.maxLines = 2
    end if
    if m.videos.Count() > 0 then videoGrid(r.data.rest)
    if m.current = invalid or m.controls[m.current] = invalid then m.current = m.layout[0][0]
    if focused and m.current <> invalid then uiFocus(m.current)
end sub

sub videoGrid(rest as dynamic)
    uiLabel(m.page, "Videos", 30, true, "text", uiMargin(), 470)
    m.tileWidth = (uiScreenWidth() - 2 * uiMargin() - 3 * 28) \ 4
    m.tileHeight = Int(m.tileWidth * 9 / 16)
    grid = m.page.CreateChild("MarkupGrid")
    grid.itemComponentName = "TileItem"
    grid.numColumns = 4
    grid.numRows = 3
    uiGridLayout(grid, uiMargin(), 524, m.tileWidth, m.tileHeight + 80, 28, 36)
    ' Focus stays on the top row, whole on screen, with the next row peeking
    ' below; the last row too comes up to the top.
    grid.vertFocusAnimationStyle = "fixedFocus"
    grid.drawFocusFeedback = false
    root = CreateObject("roSGNode", "ContentNode")
    addTiles(root, m.videos)
    grid.content = root
    grid.observeFieldScoped("itemSelected", "onPick")
    m.controls.grid = grid
    m.layout.Push(["grid"])
    batchStart(grid, rest)
end sub

sub batchRows(rows as object)
    m.videos.Append(rows)
    addTiles(m.controls.grid.content, rows)
end sub

sub addTiles(root as object, videos as object)
    today = formatToday()
    for each v in videos
        t = root.CreateChild("ContentNode")
        t.title = v.title
        t.shortDescriptionLine1 = formatVideoSubline(v, today, false)
        tileStep = libraryStateStep(v)
        t.hdPosterUrl = uiArtUrl(v, "poster")
        t.addFields({ itemId: v.id, artWidth: m.tileWidth, artHeight: m.tileHeight, watchStep: tileStep, glyph: "video" })
        done = libraryResumeFraction({ item: v, state: v, video: true })
        if done <> invalid then t.addFields({ progress: done })
    end for
end sub

sub onPick(event as object)
    m.top.navigate = { to: "details", view: "VideoView", video: m.videos[event.getData()] }
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.page = invalid then return false
    key = uiPlayKey(key)
    if itemMenuKey(key) then return true
    if key = "play" and m.current = "grid" and m.videos.Count() > 0 then return itemMenuPlay(itemMenuVideo(m.videos[m.controls.grid.itemFocused]))
    if key = "OK" and m.current = "more"
        t = { item: m.channel, kind: enumKinds().channel, addable: itemMenuAdds() }
        if m.videos.Count() > 0
            t.together = true
            t.togetherItem = controlsChannelPlay(m.resume, m.videos).item
        end if
        itemMenuFor(t, m.channel)
        itemMenu(t)
        return true
    end if
    if key = "OK" and m.current = "shuffle"
        n = libraryQueueNext(controlsVideoShuffle(m.videos, libraryDraw))
        if n <> invalid
            n.to = "player"
            m.top.navigate = n
        end if
        return true
    end if
    if key = "OK" and m.current = "favorite"
        favoriteToggle(enumKinds().channel, m.channel.id)
        return true
    end if
    if key = "OK" and m.current = "play"
        route = controlsChannelPlay(m.resume, m.videos)
        if route <> invalid then m.top.navigate = route
        return true
    end if
    if key = "OK" and m.current = "watched"
        netCall("putYouTubeChannelWatchState", { profileId: m.global.profileId, channelId: m.channel.id }, {}, { watched: not m.allWatched }, "onMarked")
        return true
    end if
    moved = uiArrow(key)
    ' The page rises to give the grid the screen while it has focus.
    y = 0
    if m.current = "grid" then y = -430 - m.top.getParent().translation[1]
    m.page.translation = [0, y]
    return moved
end function

' Only a change to a video of the channel reloads it.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") or m.page = invalid then return
    if liveTouches(event.getData(), liveIds([m.channel, m.videos])) then owe("watch")
end sub
