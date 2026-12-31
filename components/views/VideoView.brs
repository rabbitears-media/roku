' params.video is the YouTubeVideo; its file, this device's verdict, its
' neighbors and more from its channel are loaded.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("libraryVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.top.observeField("visible", "owedShown")
    m.d = invalid
    m.controls = {}
    m.rings = {}
    m.layout = []
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("libraryVersion")
    m.global.unobserveFieldScoped("watch")
    m.global.unobserveFieldScoped("live")
    netDropAll()
    return invalid
end function

sub onOwed(_owed as object)
    load()
end sub

' Leaves this TV's Watch together when the router drops or covers the view.
function leaveTogether() as dynamic
    return togetherHeld()
end function

sub load()
    netDraw("video", { videoId: m.top.params.video.id, profileId: m.global.profileId }, "onVideo")
end sub

sub onVideo(event as object)
    r = event.getData()
    if not r.ok
        focused = m.top.isInFocusChain()
        uiClear(m.top)
        m.controls = {}
        m.rings = {}
        m.d = invalid
        uiLoadFailed(m.top, r)
        ' The focused control is gone; the view keeps focus so Back still works.
        if focused then m.top.setFocus(true)
        return
    end if
    m.d = r.data
    redraw()
end sub

' Watch together's answers may land while the error shows; nothing to draw.
sub redraw()
    if m.d = invalid then return
    focused = m.top.isInFocusChain()
    uiClear(m.top)
    m.controls = {}
    m.rings = {}
    v = m.d.video
    togetherStart(m.top.params.video)
    started = v.positionMs > 0
    still = uiArt(m.top, v, "poster", uiMargin(), uiMargin(), 640, 360, "", "video")
    uiProgress(still, 0, 354, 640, libraryResumeFraction({ item: v, state: v, video: true }))
    x = 792
    y = headerDraw({ eyebrow: [], title: v.title, rating: "" }, x, 90, 68, 1032) + 12
    ' The channel's name, after the facts, opens its page.
    line = uiLabel(m.top, formatVideoSubline(v, formatToday(), false), 28, false, "dim", x, y)
    cx = x + Int(line.boundingRect().width)
    if line.text <> "" then cx = cx + Int(uiLabel(m.top, " · ", 28, false, "dim", cx, y).boundingRect().width)
    link = uiPanel(m.top, "channel", 12, cx - 12, y - 9, 0, 52, "ground")
    name = uiLabel(link, v.channelTitle, 28, true, "accent", 12, 10)
    link.GetChild(0).width = 24 + Int(name.boundingRect().width)
    m.rings.channel.width = link.GetChild(0).width + 20
    y = headerFormatLine(formatFormatLine(m.d.file), x, y)
    m.controls.play = uiButton(m.top, "play", uiPick(started, "Resume", "Play"), "p", 0, 0, false, "lucide-play-filled.png")
    row = [m.controls.play]
    m.layout = [["play"]]
    m.favorite = m.d.favorite
    after = [watchedControl(m.top, libraryStateStep(v)), favoriteControl(m.top)]
    target = itemMenuPage(v, enumKinds().video, started, m.d.channel)
    target.dismiss = started
    target.play = { to: "player", item: v }
    target.channel = { to: "details", view: "ChannelView", channel: { id: v.channelId, title: v.channelTitle } }
    extra = togetherRow(row, x, y + 62, 1000, after, target)
    m.layout.Unshift(["channel"])
    y = y + 178 + extra
    if v.overview <> invalid
        l = uiLabel(m.top, v.overview, 28, false, "sub", x, y, 1000)
        l.maxLines = 3
        y = y + Int(l.boundingRect().height) + 24
    end if
    facts(x, y, extra > 0)
    more(690 + neighborCards(m.d.related, {}, 690))
    if m.current = invalid or m.controls[m.current] = invalid then m.current = "play"
    if focused then uiFocus(m.current)
    lift(m.liftFor)
end sub

' Chapters, Subtitles and the video line with this device's verdict.
' Short, under Watch together's lobby or second line, is the video line
' alone, and only while it ends above the rows below.
sub facts(x as integer, y as integer, short as boolean)
    file = m.d.file
    if file = invalid then return
    chapters = ""
    if file.chapters <> invalid and file.chapters.Count() > 0 then chapters = file.chapters.Count().ToStr()
    rows = [["Chapters", chapters], ["Subtitles", formatSubtitles(file.tracks)], ["Video", formatVideo(file)]]
    if short then rows = [rows[2]]
    for each r in rows
        if short and y + 44 > 674 then exit for
        if r[1] <> ""
            uiLabel(m.top, r[0], 28, false, "dim", x, y)
            l = uiLabel(m.top, r[1], 28, false, "text", x + 138, y)
            if r[0] = "Video" and m.d.playability <> invalid
                lx = x + 138 + Int(l.boundingRect().width)
                verdict = m.d.playability.verdict
                v = uiLabel(m.top, " · " + qualityVerdict(verdict), 28, false, uiPick(qualityDirectPlay(verdict), "ok", "accent"), lx, y)
                uiLabel(m.top, " on this device", 28, false, "text", lx + Int(v.boundingRect().width), y)
            end if
            y = y + 44
        end if
    end for
end sub

sub more(y as integer)
    if m.d.more.Count() = 0 then return
    uiLabel(m.top, "More from " + m.d.video.channelTitle, 30, true, "text", uiMargin(), y)
    w = (uiScreenWidth() - 2 * uiMargin() - 3 * 28) \ 4
    h = Int(w * 9 / 16)
    today = formatToday()
    row = []
    for i = 0 to m.d.more.Count() - 1
        v = m.d.more[i]
        id = "m" + i.ToStr()
        px = uiMargin() + i * (w + 28)
        p = uiPanel(m.top, id, 16, px, y + 56, w, h, "card")
        uiArt(p, v, "poster", 0, 0, w, h, "", "video")
        uiProgress(p, 0, h - 6, w, libraryResumeFraction({ item: v, state: v, video: true }))
        uiWatchMark(p, libraryStateStep(v), 0, 0, w)
        p.removeChild(m.rings[id])
        p.appendChild(m.rings[id])
        uiLabel(m.top, v.title, 26, true, "text", px, y + 56 + h + 12).width = w
        uiLabel(m.top, formatVideoSubline(v, today, false), 24, false, "dim", px, y + 56 + h + 46, w).maxLines = 1
        row.Push(id)
    end for
    m.layout.Push(row)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.d = invalid then return false
    key = uiPlayKey(key)
    if itemMenuKey(key) then return true
    v = m.d.video
    ' The next and previous cards and More from the channel have menus, and
    ' play as their pages' Play.
    if key = "options" or key = "play"
        card = invalid
        if m.current = "previous" or m.current = "next" then card = m.neighbors[m.current].video
        if m.current <> "more" and Left(m.current, 1) = "m" then card = m.d.more[m.current.Mid(1).ToInt()]
        if card <> invalid and key = "play" then return itemMenuPlay(itemMenuVideo(card))
        if card <> invalid
            itemMenu(itemMenuVideo(card))
            return true
        end if
    end if
    if key = "OK" and m.current = "play"
        togetherPlay(invalid)
    else if key = "OK" and togetherSelect(m.current)
        return true
    else if key = "OK" and m.current = "favorite"
        favoriteToggle(enumKinds().video, v.id)
    else if key = "OK" and m.current = "watched"
        netCall("putWatchState", { profileId: m.global.profileId, itemId: v.id }, {}, { watched: libraryStateStep(v) < 100, positionMs: 0 }, "onMarked")
    else if key = "OK" and m.current = "channel"
        m.top.navigate = { to: "details", view: "ChannelView", channel: { id: v.channelId, title: v.channelTitle } }
    else if key = "OK" and (m.current = "previous" or m.current = "next")
        m.top.navigate = m.neighbors[m.current]
    else if key = "OK" and Left(m.current, 1) = "m"
        m.top.navigate = { to: "details", view: "VideoView", video: m.d.more[m.current.Mid(1).ToInt()] }
    else
        moved = uiArrow(key)
        lift(m.current)
        return moved
    end if
    return true
end function

' Only a change to the video or one shown beside it reloads it.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") or m.d = invalid then return
    if liveTouches(event.getData(), liveIds([m.d.video, m.d.related, m.d.more])) then owe("watch")
end sub
