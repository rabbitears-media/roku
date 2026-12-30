' Draws the MusicPlayer's now and follows it; Back returns to where it was
' opened. Play/pause, or OK on the bar, toggles; Previous and Next, and
' rewind and fast forward, change track; Favorite stars the song;
' Stop clears the queue; the options key (*) swaps the art for the song's
' file details and back. Right from Stop goes to Up next, whose rows play
' when selected and leave it on *, and whose Clear empties it. A station has
' only Stop and a read-only Up next; off air it shows the station's name and
' when it is back, and Back stops it.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.music = m.global.music
    m.music.observeFieldScoped("now", "onNow")
    m.music.observeFieldScoped("position", "onPosition")
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.top.observeField("visible", "owedShown")
    m.controls = {}
    m.rings = {}
    m.layout = [["previous", "next", "shuffle", "repeat", "favorite", "stop"], ["seek"]]
    m.list = []
    m.current = "seek"
    m.favorite = false
    m.favoriteOf = ""
    m.hint = invalid
    m.clock = invalid
    m.knob = invalid
    m.drawn = false
    m.shown = invalid
    m.art = invalid
    m.groups = []
    m.details = false
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.music.unobserveFieldScoped("now")
    m.music.unobserveFieldScoped("position")
    m.global.unobserveFieldScoped("stateVersion")
    netDropAll()
    return invalid
end function

sub load()
    draw()
end sub

sub onNow()
    if gone() then return
    now = m.music.now
    moved = musicNowMoved(m.shown, now)
    if moved = "all"
        draw()
    else if moved = "audio" and m.art <> invalid
        m.shown = now
        drawArt(now)
        hint()
    end if
end sub

sub onPosition()
    if gone() then return
    tick()
end sub

' A popped Now playing stops following the music.
function gone() as boolean
    if not uiDetached() then return false
    m.music.unobserveFieldScoped("now")
    m.music.unobserveFieldScoped("position")
    m.global.unobserveFieldScoped("stateVersion")
    return true
end function

' A star toggled anywhere, here too, has the song's asked again.
sub onOwed(_owed as object)
    loadFavorite()
end sub

sub loadFavorite()
    if gone() or m.favoriteOf = "" then return
    netDraw("favorite", { profileId: m.global.profileId, itemId: m.favoriteOf }, "onFavoriteState")
end sub

' Asks whether the song is starred whenever the song changes; until the
' answer the button shows it is not.
sub askFavorite(song as object)
    if song.id = m.favoriteOf then return
    m.favoriteOf = song.id
    m.favorite = false
    loadFavorite()
end sub

sub onFavoriteState(event as object)
    r = event.getData()
    if not r.ok or r.data.on = m.favorite then return
    m.favorite = r.data.on
    draw()
end sub

sub draw()
    now = m.music.now
    if now.song = invalid and now.station = invalid
        ' The queue ran out or the station stopped: nothing is left to show.
        if m.drawn then m.top.navigate = { to: "back" }
        return
    end if
    m.drawn = true
    m.shown = now
    song = now.song
    ' Read before the redraw removes the focused control.
    focused = m.top.isInFocusChain()
    uiClear(m.top)
    m.controls = {}
    m.rings = {}
    m.clock = invalid
    m.knob = invalid
    m.hint = invalid
    m.art = invalid
    m.layout = [["previous", "next", "shuffle", "repeat", "favorite", "stop"], ["seek"]]
    m.list = []
    if now.station <> invalid then m.layout = [["stop"]]
    if song = invalid
        offAir(now)
        refocus(focused)
        return
    end if
    tint = uiRect(m.top, 0, 0, uiScreenWidth(), uiScreenHeight(), uiArtColor(song.albumId))
    tint.opacity = 0.25
    uiImage(m.top, "fade.png", 0, 0, uiScreenWidth(), uiScreenHeight())
    m.art = m.top.CreateChild("Group")
    drawArt(now)
    x = 652
    if now.station <> invalid
        uiLabel(m.top, "Station · " + now.station, 26, false, "sub", x, 358)
    else if now.from <> ""
        uiLabel(m.top, "Playing from " + now.from, 26, false, "sub", x, 358)
    end if
    ' Title, artist and album sit at fixed heights, the title's two lines
    ' reserved, so the controls below never move between songs.
    fitTitle(uiLabel(m.top, song.title, 64, true, "text", x, 395, 540))
    oneLine(song.artistName, 36, true, x, 563)
    oneLine(song.albumTitle, 32, false, x, 613)
    if now.station <> invalid
        m.controls.stop = uiButton(m.top, "stop", "", "s", x, 683, true, "lucide-square-filled.png")
    else
        m.controls.previous = uiButton(m.top, "previous", "", "s", 0, 0, true, "lucide-skip-back-filled.png")
        m.controls.next = uiButton(m.top, "next", "", "s", 0, 0, true, "lucide-skip-forward-filled.png")
        m.controls.shuffle = uiButton(m.top, "shuffle", "", uiPick(now.shuffle, "p", "s"), 0, 0, true, "lucide-shuffle.png")
        m.controls.repeat = uiButton(m.top, "repeat", "", uiPick(now.repeat <> "off", "p", "s"), 0, 0, true, musicRepeatIcon(now.repeat))
        askFavorite(song)
        favoriteControl(m.top, true)
        m.controls.stop = uiButton(m.top, "stop", "", "s", 0, 0, true, "lucide-square-filled.png")
        uiRow([m.controls.previous, m.controls.next, m.controls.shuffle, m.controls.repeat, m.controls.favorite, m.controls.stop], x, 683, 20)
    end if
    m.clock = uiLabel(m.top, "", 30, false, "text", uiMargin(), 764)
    m.left = uiLabel(m.top, "", 30, false, "text", 1012, 764)
    m.left.width = 96
    m.left.horizAlign = "right"
    m.bar = m.top.CreateChild("Group")
    m.bar.translation = [182, 780]
    m.barWidth = 826
    uiRect(m.bar, 0, 0, m.barWidth, 8, uiColor("track"))
    m.fill = uiRect(m.bar, 0, 0, 0, 8, uiColor("accent"))
    if now.station <> invalid
        uiLabel(m.top, "On " + now.station + ". The station sets the order; songs cannot be skipped.", 26, false, "sub", uiMargin(), 824, 1012)
    else
        m.knob = m.bar.CreateChild("Group")
        m.knob.focusable = true
        uiImage(m.knob, "disc.png", -14, -10, 28, 28, uiColor("accent"))
        m.controls.seek = m.knob
        m.rings.seek = uiImage(m.knob, "disc-ring.png", -24, -20, 48, 48, uiColor("accent"))
        m.rings.seek.visible = false
    end if
    hintY = 824
    if now.station <> invalid then hintY = 864
    m.hint = uiLabel(m.top, "", 26, false, "sub", uiMargin(), hintY, 1012)
    upNext(now.upNext, now.station <> invalid)
    tick()
    refocus(focused)
end sub

' The title spans to Up next in two lines, a size smaller at a time until
' it fits them, and is cut short only at the smallest.
sub fitTitle(title as object)
    for each size in [64, 56, 48]
        title.font = uiFont(size, true)
        title.wrap = false
        line = title.boundingRect().height
        title.wrap = true
        title.maxLines = 0
        if title.boundingRect().height < line * 2.5 then exit for
    end for
    title.maxLines = 2
end sub

' One line, cut with an ellipsis rather than wrapped, so what follows
' stays put.
sub oneLine(text as dynamic, size as integer, bold as boolean, x as integer, y as integer)
    if text = invalid then return
    uiLabel(m.top, text, size, bold, "accent", x, y, 480).maxLines = 1
end sub

' The song's art, or with details its file details in the art's place.
sub drawArt(now as object)
    uiClear(m.art)
    m.groups = musicDetails(now.audio)
    if m.details and m.groups.Count() > 0
        detailsPanel(m.groups)
    else
        uiArt(m.art, { id: now.song.albumId }, "poster", uiMargin(), 225, 500, 500, uiArtUrl(now.song, "poster"), "album")
    end if
end sub

' The file details in the art's place, 500 x 500: each group's title over
' its rows, a dim label at the left and the value at the right edge, the
' whole centered.
sub detailsPanel(groups as object)
    uiShape(m.art, 16, uiMargin(), 225, 500, 500, uiColor("raised"))
    height = 24 * (groups.Count() - 1)
    for each g in groups
        height = height + 34 + 38 * g.rows.Count()
    end for
    y = 225 + (500 - height) \ 2
    for each g in groups
        uiLabel(m.art, g.title, 24, true, "sub", 128, y)
        y = y + 34
        for each r in g.rows
            uiLabel(m.art, r.label, 26, false, "dim", 128, y)
            v = uiLabel(m.art, r.value, 26, false, r.tone, 0, y)
            right = 564 - Int(v.boundingRect().width)
            v.translation = [right, y]
            if r.tag <> ""
                chip = uiShape(m.art, 12, 0, y + 1, 0, 30, uiColor("tag"))
                l = uiLabel(m.art, r.tag, 22, true, "text", 0, y + 4)
                chip.width = l.boundingRect().width + 20
                chip.translation = [right - 10 - chip.width, y + 1]
                l.translation = [right - chip.width, y + 4]
            end if
            y = y + 38
        end for
        y = y + 24
    end for
end sub

' Focus stays on its control while the screen has it, or on Up next's last
' row once its own is gone; a station and the queue have none in common.
sub refocus(focused as boolean)
    if m.controls[m.current] = invalid and m.list.Count() > 0 and (m.current = "clear" or Left(m.current, 1) = "u") then m.current = m.list.Peek()
    if m.controls[m.current] = invalid then m.current = m.layout[m.layout.Count() - 1][0]
    if focused then uiFocus(m.current)
    hint()
end sub

sub focus(id as string)
    uiFocus(id)
    hint()
end sub

' The lines under the seek bar say what the keys do on the control focused.
sub hint()
    if m.hint = invalid then return
    m.hint.text = musicHints(m.current, m.details, m.groups.Count() > 0).Join(Chr(10))
end sub

' A station with nothing playing: its own image, else the brand mark, in
' the art's place, its name, when it is back or what is next, and Stop.
sub offAir(now as object)
    uiShape(m.top, 16, uiMargin(), 225, 500, 500, uiColor("raised"))
    if now.imageUrl <> invalid
        uiArt(m.top, { id: 0 }, "poster", uiMargin(), 225, 500, 500, uiServerArt(now.imageUrl))
    else
        uiImage(m.top, "brand.png", 266, 395, 160, 160)
    end if
    x = 652
    uiLabel(m.top, "Station", 26, false, "sub", x, 358)
    title = uiLabel(m.top, now.station, 64, true, "text", x, 395, 480)
    title.maxLines = 2
    y = 395 + Int(title.boundingRect().height) + 12
    if now.lines.Count() > 0 then uiLabel(m.top, now.lines[0], 36, false, "sub", x, y)
    m.controls.stop = uiButton(m.top, "stop", "", "s", x, y + 122, true, "lucide-square-filled.png")
end sub

' A queue's rows, with Clear while it has any, are m.list, top to bottom;
' a station's are read-only.
sub upNext(songs as object, station as boolean)
    if songs.Count() = 0 and station then return
    uiLabel(m.top, "Next up", 36, true, "text", 1220, 226)
    if songs.Count() > 0 and not station
        clear = uiButton(m.top, "clear", "Clear", "s", 0, 216, true)
        clear.translation = [1808 - Int(clear.boundingRect().width), 216]
        m.controls.clear = clear
        m.list.Push("clear")
    end if
    y = 298
    if songs.Count() = 0 then uiLabel(m.top, "Nothing after this", 30, false, "dim", 1220, y)
    ' Rows past seven, as a station's ten or a queue's eight, close up to stay on screen.
    pitch = 96
    if songs.Count() > 7 then pitch = 742 \ songs.Count()
    for i = 0 to songs.Count() - 1
        s = songs[i]
        row = m.top.CreateChild("Group")
        row.translation = [1208, y - 12]
        if not station
            id = "u" + i.ToStr()
            row.focusable = true
            m.controls[id] = row
            m.rings[id] = uiRing(row, 0, 0, 612, 84)
            m.list.Push(id)
        end if
        uiArt(row, { id: s.albumId }, "poster", 12, 12, 60, 60, uiArtUrl(s, "poster"), "album")
        uiLabel(row, s.title, 30, true, "text", 96, 6).width = 400
        uiLabel(row, s.artistName, 26, false, "dim", 96, 46).width = 400
        if s.durationMs <> invalid
            d = uiLabel(row, formatClock(Int(s.durationMs / 1000)), 30, false, "dim", 500, 22)
            d.width = 100
            d.horizAlign = "right"
        end if
        y = y + pitch
    end for
end sub

sub tick()
    if m.clock = invalid then return
    at = m.music.position
    duration = m.music.duration
    m.clock.text = formatClock(at)
    m.left.text = "-" + formatClock(duration - at)
    x = 0
    if duration > 0 then x = Int(m.barWidth * at / duration)
    if x > m.barWidth then x = m.barWidth
    m.fill.width = x
    if m.knob <> invalid then m.knob.translation = [x, 0]
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    now = m.music.now
    ' Off air, leaving stops the station rather than leave it to start
    ' unseen. The view leaves first, so the stop's redraw cannot leave again.
    if key = "back" and now.station <> invalid and now.song = invalid
        m.top.navigate = { to: "back" }
        m.music.command = { op: "stopStation" }
        return true
    end if
    if Left(m.current, 1) = "u" and m.controls[m.current] <> invalid and (key = "OK" or key = "options")
        entry = now.upNext[m.current.Mid(1).ToInt()].entry
        m.music.command = { op: uiPick(key = "OK", "jumpTo", "remove"), entry: entry }
        return true
    end if
    if key = "options" and now.song <> invalid and m.groups.Count() > 0
        m.details = not m.details
        drawArt(now)
        hint()
        return true
    end if
    if key = "OK" and m.current = "stop"
        m.music.command = { op: uiPick(now.station <> invalid, "stopStation", "stop") }
        return true
    end if
    if key = "OK" and m.current = "clear"
        m.music.command = { op: "clearUpNext" }
        return true
    end if
    if key = "OK" and m.current = "favorite"
        favoriteToggle(enumKinds().song, now.song.id)
        return true
    end if
    op = musicKeyOp(key, m.current)
    if op <> invalid
        m.music.command = { op: op }
        return true
    end if
    return listArrow(key)
end function

' Up next is a column right of the controls: up and down move along it,
' left goes back to Stop.
function listArrow(key as string) as boolean
    at = -1
    for i = 0 to m.list.Count() - 1
        if m.list[i] = m.current then at = i
    end for
    if at < 0 and key = "right" and m.current = "stop" and m.list.Count() > 0
        focus(m.list[0])
        return true
    end if
    if at < 0
        moved = uiArrow(key)
        hint()
        return moved
    end if
    if key = "left" then focus("stop")
    if key = "up" and at > 0 then focus(m.list[at - 1])
    if key = "down" and at < m.list.Count() - 1 then focus(m.list[at + 1])
    return key = "left" or key = "right" or key = "up" or key = "down"
end function
