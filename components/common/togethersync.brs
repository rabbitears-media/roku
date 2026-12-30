' The player's side of a Watch Together: polls and reports keep it on the
' shared state, a hold shows who is not ready, and an end closes the
' player. PlayerView starts it with syncStart and defines the video, the
' overlay and the controls these drive.

sub syncStart(w as object)
    m.tg = w
    m.tgSince = CreateObject("roTimespan")
    m.tgSent = CreateObject("roTimespan")
    m.tgSettle = CreateObject("roTimespan")
    ' Half the quickest round trip of a quick poll, taken as an answer's time to arrive.
    m.tgOneWay = 0
    m.tgBest = -1
    ' The latest quick round trip, which the server leads by; negative until one.
    m.tgTrip = -1
    m.tgSamples = 0
    ' The hold id and status last reported, so each change is sent once.
    m.tgReported = ""
    ' The shared position of the last seek into a paused state, where the
    ' player stays; the seeks a playing player has made to catch up; and
    ' whether a seek is yet to land.
    m.tgSought = -1
    m.tgTries = 0
    m.tgLanding = false
    m.syncWait = false
    m.tgRetryMs = 0
    m.tgDue = uiTimer(1, false, "onSyncDue")
    m.sync = uiTimer(1, true, "onSyncTick")
    m.sync.control = "start"
    m.noticeTimer = uiTimer(4, false, "onNoticeGone")
    m.waitTimer = uiTimer(1, false, "onWaitShow")
    syncHold()
    ' A report is a check-in, so one stands in for the first poll.
    if w.hold <> invalid then syncReport() else syncPoll()
end sub

' Once a second: a poll that answered with no change goes again, one that
' failed once its wait has passed, and a playing player that drifted seeks
' back, left 3 seconds to buffer after each seek.
sub onSyncTick()
    if m.tg = invalid then return
    if m.syncWait and not m.syncBusy and m.tgSent.TotalMilliseconds() >= m.tgRetryMs then syncPoll()
    if m.video.state = "playing" and m.tgSettle.TotalMilliseconds() > 3000 then syncFollow()
end sub

' A few quick polls sample the round trip; then each poll is held by the
' server until the next change.
sub syncPoll()
    m.syncWait = false
    if m.tgSamples < 3
        m.tgSamples = m.tgSamples + 1
        syncAsk("getWatchTogether", invalid, {})
    else
        syncAsk("getWatchTogether", invalid, { "afterVersion": m.tg.version })
    end if
end sub

' One request at a time: sending replaces a poll in flight, whose answer
' is then never read.
sub syncAsk(op as string, body as dynamic, query = {} as object)
    m.syncBusy = true
    m.syncQuick = not query.DoesExist("afterVersion")
    m.tgSent.Mark()
    netCall(op, { watchTogetherId: m.tg.id }, togetherAskQuery(op, query, m.tgTrip), body, "onSync")
end sub

' The viewer played, paused or seeked; following the shared state sends
' nothing.
sub syncLocal(playing as boolean, atMs as integer)
    if m.tg = invalid then return
    if not togetherLocal(m.tg, m.tgSince.TotalMilliseconds(), m.tgOneWay, not playing, atMs, togetherAllowance(m.stream, m.tg.hold <> invalid)) then return
    syncAsk("setWatchTogetherState", { "playing": playing, "positionMs": atMs })
end sub

sub onSync(event as object)
    m.syncBusy = false
    r = event.getData()
    ' An answer that arrives after the viewer left moves nothing.
    if m.tg = invalid or m.gone then return
    trip = m.tgSent.TotalMilliseconds()
    if r.ok and m.syncQuick
        m.tgTrip = trip
        if m.tgBest < 0 or trip < m.tgBest
            m.tgBest = trip
            m.tgOneWay = trip \ 2
        end if
    end if
    version = m.tg.version
    m.tgRetryMs = togetherRetryMs(m.tgRetryMs, r.ok)
    if r.ok
        syncTake(r.data)
    else if r.status = 404
        syncEnd("")
    end if
    ' A report that never arrived is sent again with the next answer.
    if not r.ok then m.tgReported = ""
    if m.tg = invalid or m.syncBusy then return
    ' A change, or a hold that ran out, asks again at once; anything else waits for the next tick.
    if togetherAsksAgain(r.ok, m.tg.version <> version, m.syncQuick, trip) then syncPoll() else m.syncWait = true
end sub

' The shared state's change reaches its instant.
sub onSyncDue()
    if m.tg <> invalid then syncFollow()
end sub

' Brings the player to the shared state: a change still ahead, or a player
' ahead of it, waits; a held stream runs on Play. Nothing moves while a
' seek lands, which 10 seconds is taken to be enough for.
sub syncFollow()
    state = m.video.state
    if m.scrub <> invalid then return
    if m.tgLanding and m.tgSettle.TotalMilliseconds() < 10000 then return
    m.tgLanding = false
    f = togetherFollow(m.tg, m.tgSince.TotalMilliseconds(), m.tgOneWay, playerPaused(state, m.hold), nowMs(), togetherAllowance(m.stream, m.tg.hold <> invalid), m.tgSought, m.tgTries)
    if f.pause then m.video.control = "pause"
    if f.waitMs > 0
        m.tgDue.control = "stop"
        m.tgDue.duration = f.waitMs / 1000
        m.tgDue.control = "start"
        return
    end if
    if f.play
        ' A held stream yet to play starts by itself; a paused one resumes.
        if not m.hold or state = "paused" then m.video.control = "resume"
        m.hold = false
    end if
    if f.hold then m.hold = true
    if f.seekMs < 0
        m.tgTries = f.tries
    else if state = "playing" or state = "paused"
        netCall("reportPlaybackEvent", { sessionId: m.stream.sessionId }, {}, togetherJump(f.seekMs, nowMs(), f.aimMs), "onJumped")
        m.tgTries = f.tries
        m.tgSought = -1
        if not m.tg.playing then m.tgSought = f.aimMs
        m.tgLanding = true
        seekTo(f.seekMs / 1000)
        m.tgSettle.Mark()
    end if
end sub

' The Video node paused and is no longer held to: on a seek that landed,
' or a stream that started held, the player follows from there.
sub syncLanded()
    if m.tg = invalid or m.stream = invalid or m.hold or m.video.state <> "paused" then return
    m.tgLanding = false
    syncFollow()
end sub

sub onJumped()
end sub

' Tells the server this TV's status in the hold, once on first seeing it
' and on every change.
sub syncReport()
    if m.gone or m.tg = invalid or m.tg.hold = invalid then return
    r = togetherReadiness(m.tg, m.tgReported, m.stream <> invalid, m.video.state, m.hold, nowMs(), m.tgSought)
    if r = invalid then return
    m.tgReported = r.key
    syncAsk("reportWatchTogetherReadiness", r.body)
end sub

' The hold the shared state is in, if any: its card shows once it has
' lasted a second. Everyone ready, which the server answers as a start,
' ticks and fades the card; a cancel removes it at once.
sub syncHold()
    hold = m.tg.hold
    if hold = invalid
        m.waitTimer.control = "stop"
        if m.waitCard <> invalid
            if togetherWaitEnd(m.tg) = "finish"
                m.waitCard.rows = togetherWaitRows(m.waitHold, true)
                m.waitCard.finish = true
                m.waitFading = m.waitCard
            else
                m.top.removeChild(m.waitCard)
            end if
            m.waitCard = invalid
            m.loading.visible = m.video.state = "buffering"
        end if
        m.waitHold = invalid
        return
    end if
    if m.waitHold = invalid and m.waitCard = invalid
        if m.waitFading <> invalid then m.top.removeChild(m.waitFading)
        m.waitFading = invalid
        m.waitTimer.control = "start"
    end if
    m.waitHold = hold
    if m.waitCard <> invalid then m.waitCard.rows = togetherWaitRows(hold, false)
end sub

' Between the video and its overlay, so the Leave menu is over it.
sub onWaitShow()
    if m.tg = invalid or m.tg.hold = invalid or m.waitCard <> invalid then return
    m.waitCard = CreateObject("roSGNode", "WaitCard")
    m.waitCard.rows = togetherWaitRows(m.tg.hold, false)
    m.top.insertChild(m.waitCard, 2)
    m.loading.visible = false
end sub

sub syncTake(w as object)
    if togetherStale(m.tg, w) then return
    heard = togetherOutcome(m.tg, w, m.global.profileId)
    if heard.close
        syncEnd(heard.notice)
        return
    end if
    if w.version <> m.tg.version then m.tgTries = 0
    m.tg = w
    m.tgSince.Mark()
    syncHold()
    if m.stream <> invalid then syncFollow()
    syncReport()
    if heard.notice <> ""
        m.notice = heard.notice
        m.noticeTimer.control = "start"
        m.syncKey = ""
    end if
    paused = togetherPausedBy(w, m.global.profileId)
    key = togetherSync(w, m.global.profileId) + uiPick(w.playing, " playing ", " paused ") + paused
    if key = m.syncKey then return
    m.syncKey = key
    if m.stream <> invalid and m.menu = invalid then drawOverlay()
    if (paused <> "" or heard.notice <> "") and m.stream <> invalid then show()
end sub

' Someone else ended it, or this TV may no longer see it: the player
' closes, then said shows. Nothing is left to leave.
sub syncEnd(said as string)
    m.tg = invalid
    m.sync.control = "stop"
    n = close()
    if n = invalid then return
    n.to = "back"
    if said <> "" then n.notice = said
    m.top.navigate = n
end sub

sub onNoticeGone()
    m.notice = ""
    if m.stream <> invalid and m.menu = invalid then drawOverlay()
end sub

' In sync with Helga at the top right, and who paused in the middle.
sub togetherOverlay()
    if m.notice <> "" then notice(m.notice, "")
    if m.tg = invalid then return
    me = m.global.profileId
    chip = uiChip(m.overlay, togetherSync(m.tg, me), "ok", "lucide-users.png", 64, 28)
    chip.translation = [1824 - Int(chip.boundingRect().width), 72]
    if m.tg.playing then return
    paused = togetherPausedBy(m.tg, me)
    if paused <> "" then notice(paused, "lucide-pause-filled.png")
end sub

sub notice(text as string, icon as string)
    g = m.overlay.CreateChild("Group")
    shape = uiShape(g, 16, 0, 0, 0, 88, uiColor("ground"))
    x = 40
    if icon <> ""
        uiImage(g, icon, x, 31, 26, 26, uiColor("text"))
        x = x + 46
    end if
    l = uiLabel(g, text, 36, true, "text", x, 0)
    l.height = 88
    l.vertAlign = "center"
    w = x + Int(l.boundingRect().width) + 40
    shape.width = w
    g.translation = [(uiScreenWidth() - w) \ 2, 486]
end sub
