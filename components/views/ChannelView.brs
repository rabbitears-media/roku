' params.channel is a YouTubeChannel.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("libraryVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.top.observeField("visible", "owedShown")
    m.page = invalid
    m.head = invalid
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.index = {}
    m.touched = {}
    m.whole = false
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("libraryVersion")
    m.global.unobserveFieldScoped("watch")
    netDropAll()
    return invalid
end function

' A scan may add videos, and the channel's own watch state marks every one:
' either reads the whole list again, as does a read of some still in
' flight, which a new one would drop. Changes to some videos read those
' alone, and one to the profile's state the channel, its resume and its star.
sub onOwed(owed as object)
    ids = m.touched.Keys()
    m.touched = {}
    if owed.libraryVersion = true or m.whole or m.page = invalid or ids.Count() > 20 or m.netTasks.DoesExist("onPatch")
        m.whole = false
        load()
        return
    end if
    netDraw("channel", { channelId: m.top.params.channel.id, profileId: m.global.profileId, videoIds: ids }, "onPatch")
end sub

sub load()
    netDraw("channel", { channelId: m.top.params.channel.id, profileId: m.global.profileId }, "onChannel")
end sub

sub onChannel(event as object)
    r = event.getData()
    focused = m.top.isInFocusChain()
    at = 0
    if m.controls.grid <> invalid then at = m.controls.grid.itemFocused
    uiClear(m.top)
    batchStop()
    m.controls = {}
    m.rings = {}
    m.head = invalid
    if not r.ok
        m.page = invalid
        uiLoadFailed(m.top, r)
        ' The focused control is gone; the view keeps focus so Back still works.
        if focused then m.top.setFocus(true)
        return
    end if
    m.channel = r.data.channel
    m.videos = r.data.videos
    m.index = {}
    indexVideos(0)
    m.resume = r.data.resume
    m.favorite = r.data.favorite
    m.page = m.top.CreateChild("Group")
    m.layout = [controlsButtonIds(m.videos.Count() > 0, m.videos.Count() > 0)]
    header()
    if m.videos.Count() > 0
        videoGrid(r.data.rest)
        if at > 0 and at < m.videos.Count() then m.controls.grid.jumpToItem = at
    end if
    if m.current = invalid or m.controls[m.current] = invalid then m.current = m.layout[0][0]
    if focused and m.current <> invalid then uiFocus(m.current)
    rise()
end sub

' The channel, its resume and star, and the videos named, as they stand
' now, in place; a failure leaves them as they are.
sub onPatch(event as object)
    r = event.getData()
    if not r.ok or m.page = invalid then return
    m.channel = r.data.channel
    m.resume = r.data.resume
    m.favorite = r.data.favorite
    for each v in r.data.videos
        i = m.index[v.id]
        if i <> invalid
            m.videos[i] = v
            m.controls.grid.content.replaceChild(videoTile(v, formatToday()), i)
        end if
    end for
    focused = m.current <> "grid" and m.top.isInFocusChain()
    header()
    if focused and m.controls[m.current] <> invalid then uiFocus(m.current)
end sub

' The channel's art, facts and buttons, in a group of their own that a
' patch draws again.
sub header()
    if m.head <> invalid then m.page.removeChild(m.head)
    m.head = m.page.CreateChild("Group")
    today = formatToday()
    c = m.channel
    uiRound(m.head, c.id, uiMargin(), uiMargin(), 280, "channel", uiArtUrl(c, "poster"))
    overview = c.overview
    facts = [formatCountOf(c.videoCount, "video"), formatCount(c.unwatchedCount) + " unwatched"]
    if c.lastVideoOn <> invalid then facts.Push("Last video " + formatAgo(c.lastVideoOn, today))
    x = 432
    uiLabel(m.head, c.title, 76, true, "text", x, 90)
    parts = []
    for each f in facts
        parts.Push({ text: f })
    end for
    uiFacts(m.head, parts, x, 192)
    row = []
    if m.videos.Count() > 0
        m.controls.play = uiButton(m.head, "play", controlsPlayLabel(m.resume <> invalid), "p", 0, 0, false, "lucide-play-filled.png")
        row.Push(m.controls.play)
        m.controls.shuffle = uiButton(m.head, "shuffle", "", "s", 0, 0, false, "lucide-shuffle.png")
        row.Push(m.controls.shuffle)
    end if
    overall = libraryChannelStep(c)
    m.allWatched = overall = 100
    row.Push(watchedControl(m.head, overall))
    row.Push(favoriteControl(m.head))
    m.controls.more = uiButton(m.head, "more", "", "s", 0, 0, false, "lucide-ellipsis.png")
    row.Push(m.controls.more)
    uiRow(row, x, 250, 24)
    if overview <> invalid
        l = uiLabel(m.head, overview, 28, false, "sub", x, 360, 1100)
        l.maxLines = 2
    end if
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
    from = m.videos.Count()
    m.videos.Append(rows)
    indexVideos(from)
    addTiles(m.controls.grid.content, rows)
end sub

' Each video's place in m.videos, by id, from index from on.
sub indexVideos(from as integer)
    for i = from to m.videos.Count() - 1
        m.index[m.videos[i].id] = i
    end for
end sub

sub addTiles(root as object, videos as object)
    today = formatToday()
    for each v in videos
        root.appendChild(videoTile(v, today))
    end for
end sub

function videoTile(v as object, today as string) as object
    t = CreateObject("roSGNode", "ContentNode")
    t.title = v.title
    t.shortDescriptionLine1 = formatVideoSubline(v, today, false)
    t.hdPosterUrl = uiArtUrl(v, "poster")
    t.addFields({ itemId: v.id, artWidth: m.tileWidth, artHeight: m.tileHeight, watchStep: libraryStateStep(v), glyph: "video" })
    done = libraryResumeFraction({ item: v, state: v, video: true })
    if done <> invalid then t.addFields({ progress: done })
    return t
end function

sub onShuffleVideos(event as object)
    r = event.getData()
    if r.ok then playShuffled(r.data)
end sub

sub playShuffled(videos as object)
    n = libraryQueueNext(controlsVideoShuffle(videos, libraryDraw))
    if n = invalid then return
    n.to = "player"
    m.top.navigate = n
end sub

sub onPick(event as object)
    m.top.navigate = { to: "details", view: "VideoView", video: m.videos[event.getData()] }
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.page = invalid then return false
    key = uiPlayKey(key)
    if itemMenuKey(key) then return true
    if (key = "options" or key = "play") and m.current = "grid" and m.videos.Count() > 0
        t = itemMenuVideo(m.videos[m.controls.grid.itemFocused])
        if key = "play" then return itemMenuPlay(t)
        t.channel = invalid
        itemMenuFor(t, m.channel)
        itemMenu(t)
        return true
    end if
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
        ' Shuffle deals from every video, as tvOS, read whole while the grid
        ' has some still to load.
        if batchMore()
            netLoad("rest", { op: "listYouTubeVideos", params: {}, query: { channelId: m.channel.id }, offset: 0 }, "onShuffleVideos")
        else
            playShuffled(m.videos)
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
    rise()
    return moved
end function

' The page rises to give the grid the screen while it has focus.
sub rise()
    y = 0
    if m.current = "grid" then y = -430 - m.top.getParent().translation[1]
    m.page.translation = [0, y]
end sub

' Only a change to the channel or to a video of it shown reads them again.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") or m.page = invalid then return
    change = event.getData()
    if change = invalid then return
    moved = change.ids.DoesExist(m.channel.id)
    if moved then m.whole = true
    for each id in change.ids
        if m.index.DoesExist(id)
            m.touched[id] = true
            moved = true
        end if
    end for
    if moved then owe("watch")
end sub
