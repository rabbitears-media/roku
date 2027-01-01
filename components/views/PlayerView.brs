' params: { item, editionId, positionMs, audioTrackId, together, queue,
' playlistId, collectionId, containerName, containerCount, index, shuffle }, or { station } to tune in. index is the
' playlist row playing; collectionId, the collection a movie plays in, and
' containerName and containerCount, what the Up next card says it is in;
' queue is a playlist's play order after it, or with
' shuffle Shuffle's rows, which Up next and Next follow to the last with no
' getUpNext. At the end Up next offers what the server plays next, Play now
' focused, and with Autoplay on plays it after a countdown; with nothing
' next, or in a Watch together, the player closes. The options key passes
' through.
' A station plays what is on with no pause, seek or knob, and between
' programs and off schedule shows its name until it asks again. A title
' still playing on another device of the profile is asked about first:
' Move here, Watch together or Cancel. Another device may in turn take
' this player's session, which closes it, or ask it into a Watch together.
' Back while others watch together asks whether to keep watching, leave,
' or end it for all. A play, or a seek, in a Watch together holds everyone
' paused on one frame until every player reports ready; the player says
' whether it is, and after a second of waiting shows who is not.
' While the playhead is in a file's intro or credits, Skip Intro or Skip
' Credits shows over the bar's right end, or the profile's auto skips it.
sub init()
    m.quality = { auto: true }
    m.subtitle = "forced"
    ' Whether the viewer picked a subtitle in this player, which then wins
    ' over the Roku's captions mode.
    m.picked = false
    ' The subtitle track and captions mode last written to the Video node.
    m.trackSet = ""
    m.modeSet = ""
    ' The quality pill the overlay was drawn with, as FormatJson has it.
    m.pillShown = ""
    m.stalls = 0
    m.played = false
    m.hold = false
    m.startMs = invalid
    m.gone = false
    m.segment = invalid
    m.scrub = invalid
    m.bif = invalid
    m.bifSession = invalid
    m.menu = invalid
    m.tg = invalid
    ' The card of a hold that lasted past a second, the hold it shows and the
    ' card fading out as playback starts.
    m.waitCard = invalid
    m.waitFading = invalid
    m.waitHold = invalid
    m.syncKey = ""
    m.syncBusy = false
    m.notice = ""
    m.queue = []
    m.shuffle = false
    m.upNext = invalid
    m.station = invalid
    m.tuning = false
    ' Failed tune-ins in a row, which space out the next ask.
    m.retries = 0
    ' One playback's segments, which a station has none of, by the modes of
    ' the profile it started as; the segment whose Skip control shows, and
    ' that control.
    m.skips = invalid
    m.skipProfile = invalid
    m.skipShown = invalid
    m.skipButton = invalid
    m.knob = invalid
    m.gaps = invalid
    ' The chapter focused on the open strip, or -1 while it is closed.
    m.strip = -1
    m.controls = {}
    m.rings = {}
    m.video = m.top.CreateChild("Video")
    m.video.setHttpAgent(homeStreamAgent())
    m.video.width = uiScreenWidth()
    m.video.height = uiScreenHeight()
    m.video.enableUI = false
    m.video.observeFieldScoped("state", "onState")
    m.video.observeFieldScoped("position", "onPosition")
    m.video.observeFieldScoped("duration", "onDuration")
    m.video.observeFieldScoped("streamingSegment", "onSegment")
    m.loading = uiLabel(m.top, "Loading", 30, true, "sub", 0, 520)
    m.loading.width = uiScreenWidth()
    m.loading.horizAlign = "center"
    m.overlay = m.top.CreateChild("Group")
    m.overlay.visible = false
    ' A scrub press marks pressAt; its key, held, scans until released.
    m.pressAt = CreateObject("roTimespan")
    m.pressSteps = 0
    m.pressWay = 0
    m.quick = false
    m.scanKey = ""
    m.scanStage = 0
    m.scan = uiTimer(0.25, true, "onScan")
    m.quickGone = uiTimer(0.6, false, "onQuickGone")
    m.hide = uiTimer(3, false, "onHide")
    m.report = uiTimer(limitSeconds("report"), true, "onReport")
    ' The uptime second playback paused, and where a resume that asked the
    ' server first plays from; invalid for none.
    m.pausedAt = invalid
    m.resuming = invalid
    m.watch = CreateObject("roSGNode", "DeviceWatchTask")
    m.watch.observeFieldScoped("changed", "onChanged")
    m.top.observeField("focusedChild", "uiRestore")
end sub

sub start()
    p = m.top.params
    ' Kept, as reading params copies the queue with it.
    m.item = p.item
    m.global.observeFieldScoped("server", "onServerMoved")
    if p.station <> invalid
        m.station = p.station
        m.ends = uiTimer(1, false, "onProgramEnd")
        m.waiting = m.top.CreateChild("Group")
        tune()
        return
    end if
    m.global.observeFieldScoped("live", "onLive")
    if p.together = invalid
        netCall("listPlaybackSessions", {}, { itemId: p.item.id }, invalid, "onElsewhere")
    else
        begin(p)
    end if
end sub

sub onElsewhere(event as object)
    if m.gone then return
    r = event.getData()
    m.there = invalid
    if r.ok then m.there = liveElsewhere(r.data.items)
    if m.there = invalid
        begin(m.top.params)
        return
    end if
    m.choices = liveChoices()
    m.chose = false
    d = CreateObject("roSGNode", "StandardMessageDialog")
    d.title = liveTitle(m.there)
    d.buttons = m.choices
    d.observeFieldScoped("buttonSelected", "onHandoff")
    d.observeFieldScoped("wasClosed", "onHandoffClosed")
    m.top.getScene().dialog = d
end sub

sub onHandoff(event as object)
    choice = m.choices[event.getData()]
    m.chose = true
    m.top.getScene().dialog.close = true
    if choice = "Move here"
        netCall("movePlaybackSession", { sessionId: m.there.id }, {}, invalid, "onMovedHere")
    else if choice = "Watch Together"
        netCall("openWatchTogether", {}, {}, { itemId: m.item.id, fromSessionId: m.there.id }, "onOpenedThere")
    else
        leave("back")
    end if
end sub

' Back on the dialog is Cancel.
sub onHandoffClosed()
    if not m.chose then leave("back")
end sub

' The session there has ended; this one starts where it was.
sub onMovedHere(event as object)
    r = event.getData()
    if m.gone then return
    if not r.ok
        fail(r.message)
        return
    end if
    p = m.top.params
    p.positionMs = r.data.positionMs
    begin(p)
end sub

' The device there joins by itself and plays for both.
sub onOpenedThere(event as object)
    r = event.getData()
    if m.gone
        if r.ok then netCall("leaveWatchTogether", { watchTogetherId: r.data.id }, {}, invalid, "onReported")
        return
    end if
    if not r.ok
        fail(r.message)
        return
    end if
    p = m.top.params
    p.together = r.data
    p.positionMs = m.there.positionMs
    begin(p)
end sub

sub onLive()
    if m.gone or m.stream = invalid then return
    events = m.global.live.events
    session = m.stream.sessionId
    if liveMoved(events, session) then netCall("getPlaybackSession", { sessionId: session }, {}, invalid, "onTaken")
    asked = liveAsked(events, session)
    if asked <> invalid and m.tg = invalid then netCall("joinWatchTogether", { watchTogetherId: asked }, {}, invalid, "onAsked")
end sub

' Another device took the session with Move here. The server has ended
' it, so the router is given none to end.
sub onTaken(event as object)
    r = event.getData()
    n = close()
    if n = invalid then return
    name = "another device"
    if r.ok and r.data.movedToDeviceName <> invalid then name = r.data.movedToDeviceName
    n.endSession = invalid
    n.to = "back"
    n.notice = "Moved to " + name
    m.top.navigate = n
end sub

' Joined to the Watch together another device opened from this session,
' the player plays for both from where it is.
sub onAsked(event as object)
    r = event.getData()
    if m.gone or not r.ok or m.tg <> invalid then return
    m.info.nextId = invalid
    syncStart(r.data)
    syncAsk("setWatchTogetherState", { "playing": true, "positionMs": nowMs() })
end sub

sub begin(p as object)
    args = { itemId: p.item.id, profileId: m.global.profileId, quality: m.quality }
    if p.positionMs <> invalid then args.positionMs = p.positionMs
    if p.audioTrackId <> invalid then args.audioTrackId = p.audioTrackId
    if p.editionId <> invalid then args.editionId = p.editionId
    ' Always a boolean: a device will not compare an absent value to true.
    args.video = p.item.channelId <> invalid
    controlsPlaybackArgs(p, args)
    m.containerCount = p.containerCount
    if p.collectionId <> invalid and p.containerCount = invalid then netLoad("rest", { op: "listCollectionMovies", params: { collectionId: p.collectionId }, query: {}, offset: 0 }, "onCollectionMovies")
    if p.queue <> invalid then m.queue = p.queue
    if p.shuffle <> invalid then m.shuffle = p.shuffle
    if p.together <> invalid then syncStart(p.together)
    netLoad("play", args, "onStarted")
end sub

' A collection started from Home knows neither its size nor its movies; the Up
' next card names where in it the next one sits.
sub onCollectionMovies(event as object)
    r = event.getData()
    if not r.ok then return
    m.collectionIds = []
    for each movie in r.data
        m.collectionIds.Push(movie.id)
    end for
    m.containerCount = m.collectionIds.Count()
end sub

sub onStarted(event as object)
    r = event.getData()
    if m.gone
        ' Back while loading: nothing plays, and the session the server opened is closed.
        if r.ok then netCall("endPlayback", { sessionId: r.data.stream.sessionId }, {}, invalid, "onReported")
        return
    end if
    if not r.ok
        fail(r.message)
        return
    end if
    m.info = r.data
    ' A restarted session is the same playback.
    if m.skips = invalid
        m.skips = segmentsPlayback(m.info.segments)
        m.skipProfile = profileActive(m.global.me, m.global.profileId)
    end if
    m.info.nextId = playerNextId(m.info.nextId, m.top.params, m.tg <> invalid, m.shuffle, m.queue)
    if m.watch.state <> "run" then m.watch.control = "run"
    m.report.control = "start"
    ' In a Watch together the stream waits held for its shared state to start it.
    load(r.data.stream, m.tg <> invalid)
    if not m.picked then followCaptionMode()
    if m.tg <> invalid
        syncFollow()
        syncReport()
    end if
    ' A restarted session is the same title: its first session's frames serve it.
    if r.data.stream.previews <> invalid and m.bifSession = invalid
        m.bifSession = r.data.stream.sessionId
        netLoad("bif", { url: r.data.stream.previews.bifUrl, sessionId: m.bifSession }, "onBif")
    end if
end sub

sub tune()
    m.tuning = true
    m.loading.visible = true
    netLoad("station", { stationId: m.station.id, quality: m.quality }, "onTuned")
end sub

' Plays what is on until it ends, or shows the station waiting; either way
' m.ends asks again when the server said.
sub onTuned(event as object)
    m.tuning = false
    r = event.getData()
    if m.gone
        if r.ok and r.data.stream <> invalid then netCall("endPlayback", { sessionId: r.data.stream.sessionId }, {}, invalid, "onReported")
        return
    end if
    plan = stationTuneStep(m.station.kind, r, CreateObject("roDateTime").AsSeconds(), m.retries)
    if plan.mode = "retry"
        m.retries = m.retries + 1
    else
        m.retries = 0
    end if
    if plan.mode = "failed"
        fail(r.message)
        return
    end if
    ' A retried failure shows waiting too, while m.ends asks again.
    if plan.askIn > 0
        m.ends.duration = plan.askIn
        m.ends.control = "start"
    end if
    uiClear(m.waiting)
    if plan.mode <> enumOnAir().onAir
        m.loading.visible = false
        waiting(plan.lines)
        return
    end if
    now = r.data.onAir.now
    m.info = r.data
    m.info.title = m.station.name
    m.info.subtitle = plan.lines[0]
    m.info.durationMs = now.durationMs
    m.info.nextId = invalid
    ' A program's subtitle tracks are its own.
    if m.subtitle <> "off" then m.subtitle = "forced"
    if m.watch.state <> "run" then m.watch.control = "run"
    m.report.control = "start"
    load(r.data.stream)
end sub

' A station between programs or off schedule: its own image or the brand
' mark, its name, and Next or Back.
sub waiting(lines as object)
    uiRect(m.waiting, 0, 0, uiScreenWidth(), uiScreenHeight(), uiColor("ground"))
    if m.station.imageUrl <> invalid
        uiArt(m.waiting, { id: 0 }, "poster", 760, 152, 400, 400, uiServerArt(m.station.imageUrl))
    else
        uiImage(m.waiting, "brand.png", 880, 352, 160, 160)
    end if
    name = uiLabel(m.waiting, m.station.name, 76, true, "text", 0, 572)
    name.width = uiScreenWidth()
    name.horizAlign = "center"
    if lines.Count() = 0 then return
    line = uiLabel(m.waiting, lines[0], 36, false, "sub", 0, 690)
    line.width = uiScreenWidth()
    line.horizAlign = "center"
end sub

' The program ended, by its stream or its endsAt: its session ends and the
' station is asked again, which starts the next program or says when.
sub onProgramEnd()
    if m.gone or m.tuning then return
    m.ends.control = "stop"
    if m.stream <> invalid
        m.report.control = "stop"
        m.video.control = "stop"
        if m.menu <> invalid then m.overlay.removeChild(m.menu)
        m.menu = invalid
        m.overlay.visible = false
        m.top.setFocus(true)
        netCall("endPlayback", { sessionId: m.stream.sessionId }, {}, invalid, "onReported")
        m.stream = invalid
    end if
    tune()
end sub

' The stream playing, from where it is, at the server's new address: the
' session and its key go on.
sub onServerMoved()
    if m.stream = invalid or m.gone then return
    stream = m.stream
    stream.positionMs = Int(m.video.position * 1000)
    load(stream, m.video.state = "paused")
end sub

' Plays a stream from its positionMs, with its sidecars as subtitle tracks;
' hold pauses it once it plays, since a Video node cannot start paused.
' An answer that arrives after the viewer left plays nothing.
sub load(stream as object, hold = false as boolean)
    if m.gone then return
    m.stream = stream
    m.hold = hold
    m.startMs = stream.positionMs
    c = CreateObject("roSGNode", "ContentNode")
    c.url = apiJoin(homeStreamBase(m.global.server, m.global.home, m.global.trust), stream.streamUrl)
    if c.url = ""
        m.video.control = "stop"
        clientFailure("The stream's address is not on the server.")
        return
    end if
    c.streamFormat = capabilityStreamFormat(stream.streamKind, m.info.container)
    c.title = m.info.title
    c.playStart = stream.positionMs / 1000
    tracks = []
    for each s in stream.sidecars
        url = apiJoin(homeMediaBase(m.global.server, m.global.trust), s.url)
        if url <> "" then tracks.Push({ Language: s.language, TrackName: url, Description: formatLanguage(s.language) })
    end for
    c.subtitleTracks = tracks
    m.sidecars = FormatJson(stream.sidecars)
    ' A new stream's first buffering is not a stall.
    m.played = false
    m.video.content = c
    m.trackSet = ""
    m.video.control = "play"
    captions()
    drawOverlay()
end sub

' The chosen sidecar, or the forced one the server always sends; the
' captions mode changes only on a pick. Each is written only when it
' changes, as a write may reload the track.
sub captions()
    c = playerCaptions(m.subtitle, m.picked, m.stream.sidecars)
    if c.url <> invalid
        url = apiJoin(homeMediaBase(m.global.server, m.global.trust), c.url)
        if url <> "" and url <> m.trackSet
            m.video.subtitleTrack = url
            m.trackSet = url
        end if
    end if
    if c.mode <> invalid and c.mode <> m.modeSet
        m.video.globalCaptionMode = c.mode
        m.modeSet = c.mode
    end if
end sub

' Without a pick the subtitle follows the profile's subtitle language, else
' the Roku's captions mode; a track the stream lacks is asked of the server
' as a pick is.
sub followCaptionMode()
    if m.info.subtitles = invalid or m.stream = invalid then return
    di = CreateObject("roDeviceInfo")
    want = playerSubtitleStart(profileActive(m.global.me, m.global.profileId), m.top.params.audioTrackId, m.info, m.stream.sidecars, di.GetCaptionsMode(), di.GetPreferredCaptionLanguage())
    if want = m.subtitle then return
    m.subtitle = want
    update([{ op: "selectPlaybackTracks", body: apiTrackBody(m.top.params.audioTrackId, want) }])
end sub

' The rung the player is on, for the pill and the Auto row.
function rungInUse() as dynamic
    r = telemetryRung(m.segment, m.stream.rungs)
    if r.rungBitrate = invalid then return invalid
    return { height: r.rungHeight, bitrate: r.rungBitrate }
end function

sub drawOverlay()
    ' Read before the redraw removes the focused control. A hidden overlay
    ' holds focus too; left on a removed control, no key reaches the player.
    focused = m.overlay.isInFocusChain()
    uiClear(m.overlay)
    m.controls = {}
    m.rings = {}
    uiRect(m.overlay, 0, 0, uiScreenWidth(), 260, "0x00000080")
    uiImage(m.overlay, "fade.png", 0, 640, uiScreenWidth(), 440, "0x000000FF")
    m.stripGroup = m.overlay.CreateChild("Group")
    m.stripCards = []
    title = uiLabel(m.overlay, m.info.title, 44, true, "text", uiMargin(), 72)
    m.pausedTag = m.overlay.CreateChild("Group")
    m.pausedTag.translation = [uiMargin() + Int(title.boundingRect().width) + 24, 80]
    tag = uiShape(m.pausedTag, 12, 0, 0, 0, 40, uiColor("tag"))
    l = uiLabel(m.pausedTag, "Paused", 24, true, "text", 14, 0)
    l.height = 40
    l.vertAlign = "center"
    tag.width = Int(l.boundingRect().width) + 28
    markPaused()
    uiLabel(m.overlay, m.info.subtitle, 28, false, "sub", uiMargin(), 130)
    m.clock = uiLabel(m.overlay, "", 28, false, "text", uiMargin(), 888)
    m.left = uiLabel(m.overlay, "", 28, false, "text", 1824 - 120, 888)
    m.left.width = 120
    m.left.horizAlign = "right"
    m.bar = m.overlay.CreateChild("Group")
    m.bar.translation = [232, 904]
    m.barWidth = 1456
    uiRect(m.bar, 0, 0, m.barWidth, 8, uiColor("track"))
    m.fill = uiRect(m.bar, 0, 0, 0, 8, uiColor("accent"))
    m.gaps = m.bar.CreateChild("Group")
    drawGaps()
    m.chapterLine = uiLabel(m.overlay, "", 26, false, "sub", 232, 836)
    ' Where playback is while a scrub is pending.
    m.mark = uiRect(m.bar, 0, -10, 4, 28, uiColor("text"))
    m.mark.visible = false
    m.knob = invalid
    if m.station = invalid
        m.knob = m.bar.CreateChild("Group")
        m.knob.focusable = true
        uiImage(m.knob, "disc.png", -14, -10, 28, 28, uiColor("accent"))
        m.controls.seek = m.knob
        m.rings.seek = uiImage(m.knob, "disc-ring.png", -24, -20, 48, 48, uiColor("accent"))
        m.rings.seek.visible = false
    end if
    m.preview = m.bar.CreateChild("Group")
    m.preview.visible = false
    m.previewParts = invalid
    pill = qualityPill(m.stream, rungInUse())
    m.pillShown = FormatJson(pill)
    p = uiPanel(m.overlay, "pill", 28, 0, 952, 0, 64, "glass")
    x = 22
    for each t in pill.tags
        tag = uiShape(p, 12, x, 15, 0, 34, uiColor("tag"))
        l = uiLabel(p, t, 22, true, "text", x + 10, 17)
        tag.width = l.boundingRect().width + 20
        x = x + tag.width + 14
    end for
    l = uiLabel(p, pill.text, 26, true, "text", x, 16)
    x = x + l.boundingRect().width + 14
    l = uiLabel(p, pill.rate, 26, false, "sub", x, 16)
    w = x + l.boundingRect().width + 22
    p.GetChild(0).width = w
    m.rings.pill.width = w + 20
    p.translation = [(uiScreenWidth() - w) \ 2, 952]
    ' Nobody pauses a station: Play/Pause shows the overlay, its pause dimmed
    ' ahead of the pill and out of the layout, so focus never reaches it.
    if m.station <> invalid
        m.pauseOff = uiButton(m.overlay, "pauseOff", "", "s", p.translation[0] - 20 - 64, 952, true, "lucide-pause-filled.png")
        m.pauseOff.opacity = 0.4
    end if
    row = ["pill"]
    right = 1824
    if m.info.nextId <> invalid
        nextButton = uiButton(m.overlay, "next", uiPick(m.queue.Count() > 0, "Next", "Next episode"), "s", 0, 952, true, "lucide-skip-forward-filled.png")
        right = right - nextButton.boundingRect().width
        nextButton.translation = [right, 952]
        right = right - 20
        m.controls.next = nextButton
    end if
    subs = uiButton(m.overlay, "subtitles", "Subtitles", "s", 0, 952, true, "lucide-captions.png")
    subs.translation = [right - subs.boundingRect().width, 952]
    m.controls.subtitles = subs
    row.Push("subtitles")
    if m.controls.next <> invalid then row.Push("next")
    m.layout = [["seek"], row]
    if m.station <> invalid then m.layout = [row]
    m.hint = uiLabel(m.overlay, "", 26, false, "sub", 0, 972)
    m.hint.width = uiScreenWidth()
    m.hint.horizAlign = "center"
    togetherOverlay()
    if m.skipButton <> invalid then m.controls.skip = m.skipButton
    if m.current = invalid or m.controls[m.current] = invalid then m.current = m.layout[0][0]
    tick()
    drawPreview()
    ' The old controls are gone; focus moves to their replacements.
    if (m.overlay.visible or focused) and m.menu = invalid then uiFocus(m.current)
    drawStrip()
end sub

' Up from the bar, on a title with chapters, opens the strip on the
' chapter in play; the knob keeps focus and its ring moves to the card.
sub openStrip()
    m.strip = playerChapterAt(m.info.chapters, m.video.position * 1000)
    if m.strip < 0 then m.strip = 0
    drawStrip()
end sub

sub closeStrip()
    m.strip = -1
    drawStrip()
    uiFocus("seek")
end sub

' Five chapter cards above the bar, each with the BIF frame just after its
' start, or none before the BIF loads; the one in play says Playing. The
' cards are made once an overlay; a move changes only their frames, text
' and which one has the ring.
sub drawStrip()
    open = m.strip >= 0
    drawSkip()
    m.chapterLine.visible = not open
    m.stripGroup.visible = open
    if not open then return
    m.rings.seek.visible = false
    if m.stripCards.Count() = 0 then makeStrip()
    chapters = m.info.chapters
    playing = playerChapterAt(chapters, m.video.position * 1000)
    first = playerStripFirst(m.strip, chapters.Count())
    for k = 0 to 4
        card = m.stripCards[k]
        i = first + k
        card.group.visible = i < chapters.Count()
        if card.group.visible
            c = chapters[i]
            path = ""
            if m.bif <> invalid then path = bifFrameFile(m.bifSession, bifFrameAt(m.bif.index, (c.startMs + m.bif.index.intervalMs - 1) / 1000))
            if card.image.uri <> path then card.image.uri = path
            card.ring.visible = i = m.strip
            card.name.text = playerChapterName(chapters, i)
            card.at.text = formatClock(c.startMs / 1000) + uiPick(i = playing, " · Playing", "")
            card.at.color = uiColor(uiPick(i = playing, "accent", "sub"))
        end if
    end for
end sub

sub makeStrip()
    uiImage(m.stripGroup, "fade.png", 0, 300, uiScreenWidth(), 780, "0x000000FF")
    for k = 0 to 4
        g = m.stripGroup.CreateChild("Group")
        g.translation = [uiMargin() + k * 352, 568]
        uiShape(g, 12, 0, 0, 320, 180, uiColor("raised"))
        image = g.CreateChild("Poster")
        image.width = 320
        image.height = 180
        image.loadDisplayMode = "scaleToFit"
        ring = uiRing(g, 0, 0, 320, 180)
        name = uiLabel(g, "", 26, true, "text", 0, 192)
        name.width = 320
        at = uiLabel(g, "", 24, false, "sub", 0, 230)
        m.stripCards.Push({ group: g, image: image, ring: ring, name: name, at: at })
    end for
end sub

' Left and Right move along the open strip, OK plays from the focused
' chapter's start, Down closes it; any other key closes it and goes on.
function stripKey(key as string) as boolean
    if key = "left" and m.strip > 0 then m.strip = m.strip - 1
    if key = "right" and m.strip < m.info.chapters.Count() - 1 then m.strip = m.strip + 1
    if key = "left" or key = "right" or key = "up"
        drawStrip()
        return true
    end if
    if key = "OK"
        m.scrub = m.info.chapters[m.strip].startMs / 1000
        closeStrip()
        endScrub(true)
        return true
    end if
    closeStrip()
    return key = "down"
end function

' The clock, remaining time and the bar, at the scrub position while
' scrubbing.
' Paused shows beside the title while playback is paused or scrubbing, and
' in a Watch together while it is paused for both.
sub markPaused()
    if m.pausedTag = invalid then return
    together = m.tg <> invalid and not m.tg.playing
    m.pausedTag.visible = playerPaused(m.video.state, m.hold) or m.scrub <> invalid or together
end sub

sub tick()
    markPaused()
    if m.clock = invalid then return
    duration = m.video.duration
    if m.station <> invalid then duration = m.info.durationMs / 1000
    at = m.video.position
    ' A Watch together and a station keep what the node reports.
    if m.station = invalid and m.tg = invalid
        bar = playerBarClock(m.startMs, at, duration, m.item)
        at = bar.at
        duration = bar.duration
    end if
    if m.scrub <> invalid then at = m.scrub
    m.clock.text = formatClock(at)
    i = playerChapterAt(m.info.chapters, at * 1000)
    m.chapterLine.text = ""
    if i >= 0 then m.chapterLine.text = playerChapterName(m.info.chapters, i)
    m.left.text = "-" + formatClock(duration - at)
    x = 0
    if duration > 0 then x = Int(m.barWidth * at / duration)
    if x > m.barWidth then x = m.barWidth
    m.fill.width = x
    if m.knob <> invalid then m.knob.translation = [x, 0]
    if duration > 0 then m.mark.translation = [Int(m.barWidth * m.video.position / duration) - 2, -10]
end sub

' Gaps in the bar where each chapter after the first starts, once the
' duration they are placed by is known.
sub drawGaps()
    uiClear(m.gaps)
    duration = m.video.duration
    if m.station <> invalid then duration = m.info.durationMs / 1000
    if duration <= 0 or m.info.chapters.Count() < 2 then return
    for each c in m.info.chapters
        x = Int(m.barWidth * c.startMs / 1000 / duration)
        if c.startMs > 0 and x < m.barWidth then uiRect(m.gaps, x - 3, -1, 6, 10, "0x0B0F14FF")
    end for
end sub

sub onDuration()
    if m.gaps <> invalid then drawGaps()
end sub

sub onPosition()
    if playerStarted(m.video.state, m.video.position) then m.startMs = invalid
    if m.overlay.visible then tick()
    atSegment()
end sub

' The Skip control while the playhead is in a segment, or auto's skip. The
' position is the stream's own only once it plays, a pending scrub's is none
' yet, and until a seek plays the node may still report where it was.
sub atSegment()
    if m.skips = invalid or m.gone or m.stream = invalid or m.upNext <> invalid or m.startMs <> invalid or m.scrub <> invalid then return
    if not m.played and m.video.state <> "paused" then return
    now = segmentsStep(m.skips, nowMs(), streamMs(), m.skipProfile, m.tg <> invalid)
    showSkip(now.show)
    if now.skip <> invalid then skipSegment(now.skip)
end sub

' A seek like the viewer's, which a Watch together's members follow;
' credits at the end seek to the end, which ends playback.
sub skipSegment(s as object)
    ms = segmentsSkipTo(s, streamMs(), m.tg <> invalid)
    seekTo(ms / 1000)
    syncLocal(not playerPaused(m.video.state, m.hold), ms)
    showSkip(invalid)
end sub

' The stream's length in ms, 0 until the node knows it.
function streamMs() as integer
    if m.video.duration > 0 then return Int(m.video.duration * 1000)
    return 0
end function

' The Skip control for s, Skip Intro or Skip Credits, or none.
sub showSkip(s as dynamic)
    if s = invalid and m.skipShown = invalid then return
    if s <> invalid and m.skipShown <> invalid and s.id = m.skipShown.id then return
    m.skipShown = s
    had = m.skipButton <> invalid and m.skipButton.hasFocus()
    if m.skipButton <> invalid then m.top.removeChild(m.skipButton)
    m.skipButton = invalid
    m.controls.Delete("skip")
    if s <> invalid
        m.skipButton = uiButton(m.top, "skip", segmentsLabel(s.kind), "p", 0, 740)
        m.skipButton.translation = [1824 - m.skipButton.GetChild(0).width, 740]
        m.controls.skip = m.skipButton
    end if
    drawSkip(had)
end sub

' The Skip control stands aside while a scrub, the chapter strip, a menu or
' Up next has the screen. Over the hidden overlay it holds focus, so OK
' skips; with the overlay up it heads the layout over the bar and takes focus
' only by Up. Gone with focus, it leaves focus on the bar. had is whether
' a control just replaced had focus.
sub drawSkip(had = false as boolean)
    if m.skipButton <> invalid and m.skipButton.hasFocus() then had = true
    shown = m.skipShown <> invalid and m.scrub = invalid and m.strip < 0 and m.menu = invalid and m.upNext = invalid
    if m.skipButton <> invalid then m.skipButton.visible = shown
    if m.layout <> invalid and m.layout.Count() > 0 and m.layout[0][0] = "skip" then m.layout.Shift()
    if shown and m.layout <> invalid then m.layout.Unshift(["skip"])
    if not shown and m.current = "skip" then m.current = "seek"
    if shown and not m.overlay.visible and (had or m.top.isInFocusChain())
        m.skipButton.setFocus(true)
    else if had and m.overlay.visible
        uiFocus(m.current)
    else if had
        m.top.setFocus(true)
    end if
end sub

function skipVisible() as boolean
    return m.skipButton <> invalid and m.skipButton.visible
end function

' The overlay drawn again once its quality pill is out of date: at once
' while it shows, else as it next shows.
sub redrawPill()
    if m.stream = invalid or m.menu <> invalid then return
    if FormatJson(qualityPill(m.stream, rungInUse())) <> m.pillShown then drawOverlay()
end sub

sub show()
    redrawPill()
    m.overlay.visible = true
    if m.menu = invalid then uiFocus(m.current)
    m.hide.control = "stop"
    m.hide.control = "start"
end sub

sub onHide()
    if m.menu = invalid and m.scrub = invalid and m.strip < 0 and m.video.state = "playing"
        m.overlay.visible = false
        m.top.setFocus(true)
        drawSkip()
    end if
end sub

sub onState()
    state = m.video.state
    m.loading.visible = state = "buffering" and m.waitCard = invalid
    markPaused()
    if state = "paused" and m.pausedAt = invalid then m.pausedAt = Uptime(0)
    if state = "playing"
        m.pausedAt = invalid
        m.played = true
        if m.overlay.visible
            m.hide.control = "stop"
            m.hide.control = "start"
        end if
        if m.hold
            m.hold = false
            m.video.control = "pause"
        end if
    else if state = "buffering" and m.played
        m.stalls = m.stalls + 1
        onReport()
    else if state = "error"
        clientFailure(m.video.errorMsg + " (" + m.video.errorCode.ToStr() + ")")
    else if state = "finished"
        showSkip(invalid)
        atEnd = playerAtEnd(m.station <> invalid, m.tg <> invalid)
        if atEnd = "program" then onProgramEnd()
        if atEnd = "leave" then leave("back")
        if atEnd = "upNext" then askUpNext()
    end if
    syncLanded()
    syncReport()
end sub

' The server moves down the plan, or answers 409 when none is left.
sub clientFailure(reason as string)
    netCall("reportPlaybackEvent", { sessionId: m.stream.sessionId }, {}, { kind: "client_failure", positionMs: nowMs(), reason: Left(reason, 500) }, "onFailed")
end sub

sub askUpNext()
    if m.upNext <> invalid or m.gone then return
    ask = playerUpNextCall(m.top.params, m.global.profileId, m.shuffle)
    if ask = invalid
        offerUpNext(libraryQueueNext(m.queue))
        return
    end if
    netCall("getUpNext", ask.params, ask.query, invalid, "onUpNext")
end sub

sub onUpNext(event as object)
    if m.gone then return
    r = event.getData()
    n = invalid
    if r.ok and r.data <> invalid
        n = playerUpNext(r.data, m.queue, m.top.params.index)
        n.title = r.data.title
        n.line = controlsUpNextLine(n, m.top.params.containerName, m.containerCount, m.collectionIds)
    end if
    offerUpNext(n)
end sub

' The Up next card for n, { item, title, ... } as leave plays it, or with
' nothing next the player closes.
sub offerUpNext(n as dynamic)
    if n = invalid
        leave("back")
        return
    end if
    m.upNext = n
    m.autoplay = profileAutoplay(profileActive(m.global.me, m.global.profileId))
    m.overlay.visible = false
    m.hide.control = "stop"
    m.countdown = uiTimer(1, true, "onCountdown")
    m.secondsLeft = 10
    if m.autoplay then m.countdown.control = "start"
    showSkip(invalid)
    drawUpNext()
    uiFocus("upPlay")
end sub

' The card: its title, Play now, Cancel and the Autoplay checkbox, with the
' seconds left while Autoplay is on. Its buttons set its width.
sub drawUpNext()
    if m.card = invalid then m.card = m.top.CreateChild("Group")
    uiClear(m.card)
    shape = uiShape(m.card, 16, 0, 0, 0, 240, uiColor("raised"))
    title = uiLabel(m.card, "Up next: " + m.upNext.title, 30, true, "text", 32, 28)
    left = ""
    if m.autoplay and m.secondsLeft <> invalid then left = "Plays in " + m.secondsLeft.ToStr() + "s"
    uiLabel(m.card, left, 24, false, "sub", 32, 76)
    line = uiLabel(m.card, "", 24, false, "dim", 32, 104)
    if m.upNext.line <> invalid then line.text = m.upNext.line
    play = uiButton(m.card, "upPlay", "Play now", "p", 0, 0)
    cancel = uiButton(m.card, "upCancel", "Cancel", "s", 0, 0)
    auto = uiButton(m.card, "upAuto", "Autoplay", "s", 0, 0, false, uiPick(m.autoplay, "lucide-square-check-filled.png", "lucide-square.png"))
    uiRow([play, cancel, auto], 32, 140, 20)
    w = Int(auto.translation[0] + auto.GetChild(0).width) + 32
    shape.width = w
    title.width = w - 64
    line.width = w - 64
    m.card.translation = [uiScreenWidth() - uiMargin() - w, 760]
    m.controls.upPlay = play
    m.controls.upCancel = cancel
    m.controls.upAuto = auto
    m.layout = [["upPlay", "upCancel", "upAuto"]]
    if m.current = "upPlay" or m.current = "upCancel" or m.current = "upAuto" then uiFocus(m.current)
end sub

sub onCountdown()
    m.secondsLeft = m.secondsLeft - 1
    if m.secondsLeft <= 0
        m.countdown.control = "stop"
        leave("next")
        return
    end if
    drawUpNext()
end sub

' The checkbox saves Autoplay for the profile, as Preferences would, and
' starts or stops the countdown.
sub flipAutoplay()
    m.autoplay = not m.autoplay
    m.secondsLeft = 10
    if m.autoplay then m.countdown.control = "start" else m.countdown.control = "stop"
    body = {}
    body.AddReplace("autoplay", m.autoplay)
    netCall("setProfilePreferences", { profileId: m.global.profileId }, {}, body, "onAutoplaySaved")
    drawUpNext()
end sub

sub onAutoplaySaved(event as object)
    r = event.getData()
    if not r.ok then return
    who = m.global.me
    body = {}
    body.AddReplace("autoplay", m.autoplay)
    profileSaved(who.profiles, m.global.profileId, body)
    m.global.me = who
end sub

function nowMs() as integer
    return playerPositionMs(m.startMs, m.video.position)
end function

' In Auto the pill follows the rung the player moved to.
sub onSegment(event as object)
    segment = event.getData()
    ' segType is an integer; 1 is an audio-only segment.
    if segment = invalid or segment.segType = 1 then return
    moved = m.segment = invalid or m.segment.segBitrateBps <> segment.segBitrateBps
    m.segment = segment
    if moved and m.overlay.visible then redrawPill()
end sub

' Position and throughput every 10 seconds while it plays, and on every
' stall.
sub onReport()
    if m.stream = invalid or not playerReports(m.video.state, m.hold) then return
    path = { sessionId: m.stream.sessionId }
    measured = 0
    info = m.video.streamInfo
    if info <> invalid and info.measuredBitrate <> invalid then measured = info.measuredBitrate
    ' shortcut: the Video node reports no buffer level, so bufferMs is 0; read downloadedSegment if the server ever weighs it.
    sample = telemetrySample(measured, 0, m.stalls, telemetryRung(m.segment, m.stream.rungs), nowMs())
    ' Its own handler: sharing onUpdate would drop the answer to a pending update.
    netCall("reportPlaybackThroughput", path, {}, sample, "onThroughput")
end sub

sub onThroughput(event as object)
    r = event.getData()
    if r <> invalid and r.status = 404 and m.stream <> invalid
        askReaped()
    else
        onUpdate(event)
    end if
end sub

' A 404 for the session: the server ends one after 30 minutes without a
' report, as a long pause leaves it.
sub askReaped()
    netCall("getPlaybackSession", { sessionId: m.stream.sessionId }, {}, invalid, "onReapAsked")
end sub

sub onReapAsked(event as object)
    if m.gone or m.stream = invalid then return
    if playerReaped(event.getData())
        restartSession()
    else if m.resuming <> invalid
        ' Ended some other way: it plays on, for the stream's own failure to show.
        m.resuming = invalid
        m.video.control = "resume"
    else if m.video.state = "error"
        fail("This won't play on this TV.")
    end if
end sub

' A new session from where the viewer was, or was resuming from.
sub restartSession()
    at = nowMs()
    if m.resuming <> invalid then at = m.resuming
    m.resuming = invalid
    m.stream = invalid
    m.video.control = "stop"
    m.loading.visible = true
    if m.station <> invalid
        tune()
        return
    end if
    p = {}
    p.Append(m.top.params)
    p.positionMs = at
    p.Delete("together")
    begin(p)
end sub

sub onReported()
end sub

' A changed group, a quality pick or a subtitle pick: the server answers
' continue or a new stream at the same position.
sub update(updates as object)
    netLoad("update", { sessionId: m.stream.sessionId, positionMs: nowMs(), paused: playerPaused(m.video.state, m.hold), updates: updates }, "onUpdate")
end sub

sub onChanged(event as object)
    changed = event.getData()
    updates = []
    if changed.display <> invalid then updates.Push({ op: "updatePlaybackDisplay", body: changed.display })
    if changed.audioRoute <> invalid then updates.Push({ op: "updatePlaybackAudioRoute", body: changed.audioRoute })
    if changed.network <> invalid then updates.Push({ op: "updatePlaybackNetwork", body: capabilityNetwork(deviceAtHome(), m.quality) })
    if updates.Count() > 0 and m.stream <> invalid then update(updates)
    if changed.captionMode <> invalid and not m.picked then followCaptionMode()
end sub

sub onUpdate(event as object)
    r = event.getData()
    ' An answer for a station program that has since ended plays nothing.
    if r = invalid or not r.ok or m.stream = invalid then return
    if r.data.action = "restart" or FormatJson(r.data.stream.sidecars) <> m.sidecars
        ' New sidecars mean new subtitle tracks, which only a new content node carries.
        if r.data.action <> "restart" then r.data.stream.positionMs = nowMs()
        load(r.data.stream, playerPaused(m.video.state, m.hold))
    else
        m.stream = r.data.stream
        captions()
        if m.overlay.visible then redrawPill()
    end if
end sub

' A client failure marks the entry bad; the server moves down the plan or
' answers 409 when none is left.
sub onFailed(event as object)
    if m.gone then return
    r = event.getData()
    if r.ok
        load(r.data.stream, m.hold)
    else if r.status = 404 and m.stream <> invalid
        askReaped()
    else
        fail("This won't play on this TV. " + r.message)
    end if
end sub

sub fail(message as string)
    d = CreateObject("roSGNode", "StandardMessageDialog")
    d.title = "Can't play this"
    d.message = [message]
    d.buttons = ["OK"]
    d.observeFieldScoped("buttonSelected", "onFailClosed")
    ' Back on the dialog is OK.
    d.observeFieldScoped("wasClosed", "onFailClosed")
    m.top.getScene().dialog = d
end sub

sub onFailClosed(event as object)
    event.getRoSGNode().close = true
    leave("back")
end sub

sub onBif(event as object)
    r = event.getData()
    ' Frames cut after close are dropped as close drops them.
    if m.gone and r.ok then netLoad("dropBif", { sessionId: m.bifSession }, "onReported")
    if r.ok then m.bif = r.data
end sub

' Stops the player and answers what the router ends for it, { endSession,
' endPositionMs, leaveTogether }, or invalid once stopped. The router asks
' every view it drops, so a deep link closes a player as Back does.
function close() as dynamic
    if m.gone then return invalid
    m.gone = true
    m.global.unobserveFieldScoped("live")
    m.global.unobserveFieldScoped("server")
    at = nowMs()
    if m.video.state = "finished" then at = Int(m.video.duration * 1000)
    ' Every timer of the player and its sync is a child made by uiTimer.
    for each child in m.top.getChildren(-1, 0)
        if child.subtype() = "Timer" then child.control = "stop"
    end for
    m.watch.active = false
    m.video.control = "stop"
    ' A closed player leaves no BIF or frame in RAM-backed tmp:.
    if m.bifSession <> invalid then netLoad("dropBif", { sessionId: m.bifSession }, "onReported")
    return playerHeld(at, m.stream, m.tg)
end function

' The router ends the session after recording where the viewer stopped,
' and leaves a Watch together for this TV, or with scope everyone ends it
' for all.
sub leave(target as string, scope = "self" as string)
    n = close()
    if n = invalid then return
    m.top.navigate = playerLeave(n, target, scope, { info: m.info, shuffle: m.shuffle, queue: m.queue, upNext: m.upNext, params: m.top.params, containerCount: m.containerCount, collectionIds: m.collectionIds })
end sub

' While a scrub is pending: the frame nearest its position, which the BIF
' load cut, under its badges, and the hint line in place of the buttons.
' It is made once an overlay; a step moves it and changes its frame and text.
sub drawPreview()
    seeking = m.scrub <> invalid
    drawSkip()
    m.hint.visible = seeking
    m.mark.visible = seeking
    for each id in ["pill", "subtitles", "next"]
        if m.controls[id] <> invalid then m.controls[id].visible = not seeking
    end for
    m.preview.visible = seeking
    if not seeking then return
    if m.previewParts = invalid then makePreview()
    p = m.previewParts
    m.hint.text = uiPick(m.scanStage > 0, "Release to stop", "OK to play from here · Back to return")
    x = m.fill.width - 200
    p.frame.visible = m.bif <> invalid
    if m.bif = invalid
        scrubBadges(x, -140)
        return
    end if
    scrubBadges(x, -373)
    p.frame.translation = [x, -311]
    path = bifFrameFile(m.bifSession, bifFrameAt(m.bif.index, m.scrub))
    if p.image.uri <> path then p.image.uri = path
    p.clock.text = formatClock(m.scrub)
    i = playerChapterAt(m.info.chapters, m.scrub * 1000)
    p.chapter.text = ""
    if i >= 0 then p.chapter.text = playerChapterName(m.info.chapters, i)
end sub

sub makePreview()
    frame = m.preview.CreateChild("Group")
    uiShape(frame, 16, 0, 0, 400, 275, uiColor("ground"))
    image = frame.CreateChild("Poster")
    image.width = 400
    image.height = 225
    image.loadDisplayMode = "scaleToFit"
    clock = uiLabel(frame, "", 26, true, "text", 16, 231)
    chapter = uiLabel(frame, "", 26, false, "sub", 16, 231)
    chapter.width = 368
    chapter.horizAlign = "right"
    badges = m.preview.CreateChild("Group")
    ' At most two show: a scan's speed and how far, or how far and the next press's move.
    m.previewParts = { frame: frame, image: image, clock: clock, chapter: chapter, badges: badges, slots: [scrubSlot(badges), scrubSlot(badges)] }
end sub

' How far the scrub has moved, after the scan's speed while one runs, or
' amber before the next quick press's move while presses grow.
sub scrubBadges(x as integer, y as integer)
    slots = m.previewParts.slots
    n = 0
    w = 0
    growing = m.quick and m.scanStage = 0
    if m.scanStage > 0
        w = scrubBadge(slots[n], w, playerScanSpeed(m.scanStage), true, m.scanStage)
        n = n + 1
    end if
    w = scrubBadge(slots[n], w, playerMoved(m.scrub - m.scrubFrom), growing, 0)
    n = n + 1
    if growing
        coming = playerPressSteps(m.pressSteps, 0, true, 1) * skipFor(m.pressWay)
        w = scrubBadge(slots[n], w, "next press " + coming.ToStr() + " s", false, 0)
        n = n + 1
    end if
    if n < 2 then slots[1].visible = false
    ' Kept inside the screen's margins, 96 either side of the 232 the bar starts at.
    if x > m.barWidth + 136 - w then x = m.barWidth + 136 - w
    if x < -136 then x = -136
    m.previewParts.badges.translation = [x, y]
end sub

' A badge's group: its shape, its label, then a scan's four dots.
function scrubSlot(g as object) as object
    b = g.CreateChild("Group")
    uiShape(b, 16, 0, 0, 0, 48, uiColor("tag"))
    l = uiLabel(b, "", 26, true, "text", 20, 0)
    l.height = 48
    l.vertAlign = "center"
    for i = 1 to 4
        uiImage(b, "disc.png", 0, 17, 14, 14)
    end for
    return b
end function

' Badge b at x, with stage's four dots after an amber scan speed; answers
' where the next one starts.
function scrubBadge(b as object, x as integer, text as string, amber as boolean, stage as integer) as integer
    b.visible = true
    b.translation = [x, 0]
    l = b.GetChild(1)
    l.text = text
    l.color = uiColor(uiPick(amber, "ground", "text"))
    right = 20 + Int(l.boundingRect().width)
    for i = 1 to 4
        dot = b.GetChild(1 + i)
        dot.visible = stage > 0
        if stage > 0
            dot.translation = [right + 10, 17]
            dot.blendColor = uiPick(i <= stage, uiColor("ground"), Left(uiColor("ground"), 8) + "4D")
            right = right + 24
        end if
    end for
    shape = b.GetChild(0)
    shape.blendColor = uiColor(uiPick(amber, "accent", "tag"))
    shape.width = right + 20
    return x + right + 20 + 12
end function

' A press reads the profile kept at the start, not Me.
function skipFor(way as integer) as integer
    if m.skipProfile = invalid then m.skipProfile = profileActive(m.global.me, m.global.profileId)
    if way < 0 then return playerSkipBack(m.skipProfile)
    return playerSkipForward(m.skipProfile)
end function

' A press of an arrow, Rewind or Fast forward moves the scrub at once by
' its steps; its key held past half a second scans until released.
sub scrubPress(key as string)
    way = 1
    if key = "left" or key = "rewind" then way = -1
    least = 1
    if key = "rewind" or key = "fastforward" then least = 3
    steps = playerPressSteps(m.pressSteps, m.pressAt.TotalMilliseconds(), way = m.pressWay, least)
    m.quick = steps > least
    m.pressSteps = steps
    m.pressWay = way
    m.pressAt.Mark()
    m.scanKey = key
    m.scan.control = "start"
    m.quickGone.control = "stop"
    m.quickGone.control = "start"
    scrubBy(way * steps * skipFor(way))
end sub

sub onScan()
    if m.gone or m.scrub = invalid
        stopScan()
        return
    end if
    least = 1
    if m.scanKey = "rewind" or m.scanKey = "fastforward" then least = 2
    stage = playerScanStage(m.pressAt.TotalMilliseconds(), least)
    if stage = 0 then return
    m.scanStage = stage
    scrubBy(m.pressWay * playerScanMove(stage))
    if m.scrub <= 0 or (m.video.duration > 0 and m.scrub >= m.video.duration) then stopScan()
end sub

sub stopScan()
    m.scan.control = "stop"
    m.scanKey = ""
    if m.scanStage = 0 then return
    m.scanStage = 0
    drawPreview()
end sub

' The window for a quick press has passed; the badges stop saying it grows.
sub onQuickGone()
    if not m.quick then return
    m.quick = false
    drawPreview()
end sub

sub scrubBy(seconds as integer)
    if m.scrub = invalid
        m.scrub = m.video.position
        m.scrubFrom = m.scrub
    end if
    m.scrub = m.scrub + seconds
    if m.scrub < 0 then m.scrub = 0
    if m.video.duration > 0 and m.scrub > m.video.duration then m.scrub = m.video.duration
    tick()
    drawPreview()
end sub

sub endScrub(commit as boolean, resume = false as boolean)
    if commit
        viewerSeek(m.scrub)
        if resume
            m.hold = false
            resumeAt(Int(m.scrub * 1000))
        end if
        syncLocal(resume or not playerPaused(m.video.state, m.hold), Int(m.scrub * 1000))
    end if
    m.scrub = invalid
    m.pressSteps = 0
    m.quick = false
    drawPreview()
    tick()
end sub

sub openMenu(kind as string)
    m.menuKind = kind
    m.menu = m.overlay.CreateChild("OptionMenu")
    if kind = "quality"
        m.options = qualityOptions(m.stream, m.quality, m.info.source, rungInUse())
        if m.stream.away = true then m.menu.heading = "Away from home"
        m.menu.options = m.options
        h = m.menu.boundingRect().height
        m.menu.translation = [(uiScreenWidth() - 660) \ 2, 928 - h]
    else if kind = "subtitles"
        m.options = [{ key: "off", label: "Off", checked: m.subtitle = "off", disabled: false }]
        m.options.Push({ key: "forced", label: "Only for non-English", detail: "Shows the forced track when another language is spoken", checked: m.subtitle = "forced", disabled: false })
        for each t in m.info.subtitles
            detail = ""
            if Instr(1, formatSubtitle(t), "SDH") > 0 then detail = "Includes sound cues"
            m.options.Push({ key: t.id.ToStr(), label: formatSubtitle(t), detail: detail, checked: m.subtitle = t.id.ToStr(), disabled: false })
        end for
        m.menu.menuWidth = 640
        m.menu.options = m.options
        h = m.menu.boundingRect().height
        m.menu.translation = [1824 - 640, 928 - h]
    else
        ' Back is Keep watching too.
        d = togetherLeaveMenu(m.tg, m.global.profileId)
        m.options = d.options
        m.menu.title = d.title
        m.menu.message = d.message
        m.menu.menuWidth = 760
        m.menu.options = m.options
        h = m.menu.boundingRect().height
        m.menu.translation = [(uiScreenWidth() - 760) \ 2, (uiScreenHeight() - h) \ 2]
        m.overlay.visible = true
    end if
    m.menu.observeFieldScoped("chosen", "onChosen")
    m.menu.observeFieldScoped("cancelled", "closeMenu")
    m.menu.setFocus(true)
    m.hide.control = "stop"
    drawSkip()
end sub

sub closeMenu()
    if m.menu = invalid then return
    m.overlay.removeChild(m.menu)
    m.menu = invalid
    drawSkip()
    show()
end sub

sub onChosen(event as object)
    o = m.options[event.getData()]
    kind = m.menuKind
    closeMenu()
    if kind = "leave"
        scope = togetherLeaveScope(o.key)
        if scope <> invalid then leave("back", scope)
        return
    end if
    if kind = "quality"
        m.quality = o.network
        update([{ op: "updatePlaybackNetwork", body: capabilityNetwork(deviceAtHome(), m.quality) }])
        return
    end if
    m.subtitle = o.key
    m.picked = true
    update([{ op: "selectPlaybackTracks", body: apiTrackBody(m.top.params.audioTrackId, o.key) }])
end sub

' The buffering a seek causes is not a stall.
sub seekTo(seconds as dynamic)
    m.played = false
    m.video.seek = seconds
end sub

' A seek of the viewer's: a segment it lands in shows its Skip control, and
' auto leaves it. The control follows at once, not when the node reports the
' new position; the seek marked any segment there, so this never skips.
sub viewerSeek(seconds as dynamic)
    if m.skips <> invalid
        ms = Int(seconds * 1000)
        segmentsSeeked(m.skips, ms)
        showSkip(segmentsStep(m.skips, ms, streamMs(), m.skipProfile, m.tg <> invalid).show)
    end if
    seekTo(seconds)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    ' The firmware sends a key once as it goes down and once as it comes up,
    ' nothing while held; any press also ends a scan whose release was lost.
    if not press and key = m.scanKey then stopScan()
    if not press or key = "options" then return false
    stopScan()
    if key = "back"
        if m.strip >= 0
            closeStrip()
            show()
        else if m.scrub <> invalid
            endScrub(false)
        else if togetherAsksToLeave(m.stream <> invalid, m.tg, m.global.profileId)
            openMenu("leave")
        else
            leave("back")
        end if
        return true
    end if
    ' Nothing to control or draw until the stream starts.
    if m.stream = invalid then return true
    if m.upNext <> invalid
        key = uiPlayKey(key)
        if key = "OK" and m.current = "upPlay" then leave("next")
        if key = "OK" and m.current = "upCancel" then leave("back")
        if key = "OK" and m.current = "upAuto" then flipAutoplay()
        if key = "left" or key = "right" then uiArrow(key)
        return true
    end if
    if m.station <> invalid and key = "play"
        show()
        return true
    end if
    if m.station <> invalid and stationIgnores(key) then return true
    if m.station <> invalid and not m.overlay.visible
        show()
        return true
    end if
    if m.strip >= 0 and stripKey(key)
        show()
        return true
    end if
    if key = "play" and m.scrub <> invalid
        endScrub(true, true)
    else if key = "play"
        toggle(playerPaused(m.video.state, m.hold))
    else if key = "replay"
        at = m.video.position - skipFor(-1)
        if at < 0 then at = 0
        viewerSeek(at)
        syncLocal(not playerPaused(m.video.state, m.hold), Int(at * 1000))
    else if key = "rewind" or key = "fastforward"
        scrubPress(key)
        m.current = "seek"
    else if not m.overlay.visible
        if key = "left" or key = "right"
            scrubPress(key)
            m.current = "seek"
        else if key = "OK" and skipVisible()
            ' The Skip control holds focus over the hidden overlay; the
            ' overlay stays hidden.
            skipSegment(m.skipShown)
            return true
        else if key = "OK"
            toggle(false)
        end if
    else if m.current = "seek" and (key = "left" or key = "right")
        scrubPress(key)
    else if key = "OK"
        if m.current = "seek" and m.scrub <> invalid
            endScrub(true)
        else if m.current = "seek"
            toggle(playerPaused(m.video.state, m.hold))
        else if m.current = "pill"
            openMenu("quality")
            return true
        else if m.current = "subtitles"
            openMenu("subtitles")
            return true
        else if m.current = "next"
            leave("next")
            return true
        else if m.current = "skip"
            skipSegment(m.skipShown)
        end if
    else if key = "up" and m.current = "seek" and m.info.chapters.Count() >= 2 and not skipVisible()
        if m.scrub <> invalid then endScrub(false)
        openStrip()
    else if key = "up" and m.current = "skip" and m.info.chapters.Count() >= 2
        ' The strip lies above the Skip control, and opens from the bar.
        uiFocus("seek")
        openStrip()
    else
        if m.scrub <> invalid then endScrub(false)
        uiArrow(key)
    end if
    show()
    return true
end function

' Play or pause from the remote; in a Watch together it applies to both.
sub toggle(play as boolean)
    ' Play or Pause in a hold cancels the start, for everyone.
    cancel = togetherCancel(m.tg)
    if cancel <> invalid
        syncAsk("setWatchTogetherState", cancel)
        return
    end if
    ' In sync, a play waits for the instant every member starts at.
    if play and m.tg <> invalid
        syncLocal(true, nowMs())
        return
    end if
    if m.hold
        ' Nothing plays yet: Play only lets the held stream run.
        m.hold = not play
    else if play
        resumeAt(nowMs())
    else
        m.resuming = invalid
        m.video.control = "pause"
    end if
    syncLocal(play, nowMs())
    ' A pause tells the server where it stopped at once, not at the next report.
    if not play and m.stream <> invalid then netCall("reportPlaybackPosition", { sessionId: m.stream.sessionId }, {}, { positionMs: nowMs(), paused: true }, "onReported")
end sub

' Plays on from atMs. After a long pause the server may have ended the
' session: where it is goes first, and a 404 for that starts a new session there.
sub resumeAt(atMs as integer)
    if m.resuming <> invalid then return
    if m.stream = invalid or not playerAsksFirst(m.pausedAt, Uptime(0))
        m.video.control = "resume"
        return
    end if
    m.resuming = atMs
    netCall("reportPlaybackPosition", { sessionId: m.stream.sessionId }, {}, { positionMs: atMs, paused: true }, "onResumeAsked")
end sub

' Any answer but a 404, none included, plays on.
sub onResumeAsked(event as object)
    if m.gone or m.stream = invalid or m.resuming = invalid then return
    if event.getData().status = 404
        askReaped()
    else
        m.resuming = invalid
        m.video.control = "resume"
    end if
end sub
