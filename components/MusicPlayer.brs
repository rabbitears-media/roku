' One audio-only session per song: started when the song starts, its
' position reported every 10 seconds while it plays, ended when it stops.
' The queue lives here, not on the server. A station sets the queue aside as it was and
' plays what the server has on, one session per song, ignoring every
' command but Stop; Stop brings the queue back held at its song, which
' play resumes where it was. A queue that starts from part of a list grows
' as it plays: the next batch loads when playback nears the end of what is
' queued, one at a time, and the queue lives on when the view that started
' it closes.
sub init()
    m.queue = []
    m.ordered = []
    m.entries = 0
    m.index = -1
    m.from = ""
    m.playlistId = invalid
    m.shuffle = false
    m.repeat = "off"
    m.stream = invalid
    m.failures = 0
    m.station = invalid
    m.saved = invalid
    m.heldMs = invalid
    m.startMs = 0
    ' The uptime second the song paused, invalid while it plays, and whether
    ' a resume waits on the server.
    m.pausedAt = invalid
    m.resuming = false
    m.more = invalid
    m.loadingMore = false
    m.tuning = false
    ' Failed tune-ins asked again in a row.
    m.retries = 0
    m.onAir = invalid
    m.audio = m.top.CreateChild("Audio")
    m.audio.setHttpAgent(homeStreamAgent())
    m.audio.observeFieldScoped("state", "onState")
    m.global.observeFieldScoped("server", "onServerMoved")
    m.audio.observeFieldScoped("position", "onPosition")
    m.audio.observeFieldScoped("duration", "onPosition")
    m.report = uiTimer(limitSeconds("report"), true, "onReport")
    m.ends = uiTimer(1, false, "onStationEnd")
    ' The JSON of the now last set.
    m.published = invalid
    publish()
end sub

sub onCommand(event as object)
    c = event.getData()
    if c.op = "station"
        tuneIn(c.station)
        return
    end if
    if c.op = "stopStation"
        stopStation()
        return
    end if
    if c.op = "stop"
        stopAll()
        return
    end if
    ' A video is starting: the song stops where it is and the queue stays
    ' for play to go on with; a station, which cannot pause, stops.
    if c.op = "hold"
        if m.station <> invalid
            stopStation()
        else if m.index >= 0 and m.heldMs = invalid
            holdSong()
        end if
        return
    end if
    if m.station <> invalid and c.op <> "play" then return
    if c.op = "play"
        dropStation()
        m.heldMs = invalid
        m.ordered = c.songs
        m.queue = c.songs
        m.entries = musicNumber(c.songs, m.entries)
        m.index = c.index
        m.from = c.from
        m.playlistId = c.playlistId
        netDrop("onMore")
        m.more = c.more
        m.loadingMore = false
        m.shuffle = c.shuffle = true
        if m.shuffle
            m.queue = musicShuffle(m.ordered, m.index, libraryDraw)
            m.index = 0
        end if
        m.failures = 0
        startSong()
    else if m.index < 0
        return
    else if c.op = "toggle" and m.heldMs <> invalid
        m.failures = 0
        startSong()
    else if c.op = "toggle" and m.audio.state = "paused"
        resumeSong()
    else if c.op = "toggle"
        m.resuming = false
        m.audio.control = "pause"
    else if c.op = "next" or c.op = "previous"
        m.heldMs = invalid
        stepBy = 1
        if c.op = "previous" then stepBy = -1
        ' Previous a few seconds in restarts the song, as players do; a held
        ' song has no stream to seek.
        if stepBy = -1 and m.audio.position > 3 and m.stream <> invalid
            m.audio.seek = 0
            return
        end if
        m.failures = 0
        jump(musicAdvance(m.index, m.queue.Count(), m.repeat, stepBy))
    else if c.op = "shuffle"
        reorder(not m.shuffle)
    else if c.op = "repeat"
        m.repeat = musicRepeatAfter(m.repeat)
        publish()
    else if c.op = "jumpTo"
        ' Up next rows name their entry, as the queue may have moved on since they were drawn.
        at = musicEntryAt(m.queue, c.entry)
        if at > m.index
            m.heldMs = invalid
            m.failures = 0
            jump(at)
        end if
    else if c.op = "remove"
        if musicRemove(m.queue, m.ordered, m.index, c.entry) then publish()
    else if c.op = "clearUpNext"
        ' Nothing more joins a cleared queue.
        netDrop("onMore")
        m.more = invalid
        m.loadingMore = false
        musicClearUpNext(m.queue, m.ordered, m.index)
        publish()
    end if
end sub

' Shuffle on deals the rest of the queue at random after the playing
' song; off goes back to the original order from the playing song.
sub reorder(shuffle as boolean)
    song = m.queue[m.index]
    m.shuffle = shuffle
    if shuffle
        m.queue = musicShuffle(m.queue, m.index, libraryDraw)
        m.index = 0
    else
        m.queue = m.ordered
        for i = 0 to m.ordered.Count() - 1
            if m.ordered[i].entry = song.entry then m.index = i
        end for
    end if
    publish()
end sub

sub jump(index as integer)
    if index < 0
        stopAll()
        return
    end if
    m.index = index
    startSong()
end sub

sub startSong()
    growQueue()
    endSession()
    m.audio.control = "stop"
    publish()
    args = { songId: m.queue[m.index].id, profileId: m.global.profileId }
    if m.playlistId <> invalid then args.playlistId = m.playlistId
    if m.heldMs <> invalid then args.positionMs = m.heldMs
    m.startMs = 0
    if m.heldMs <> invalid then m.startMs = m.heldMs
    m.heldMs = invalid
    netLoad("song", args, "onSong")
end sub

' A failed batch leaves the queue as it is; the next song started near the
' end asks again.
sub growQueue()
    if not musicMoreDue(m.index, m.queue.Count(), m.more, m.loadingMore) then return
    m.loadingMore = true
    netLoad("list", m.more, "onMore")
end sub

sub onMore(event as object)
    m.loadingMore = false
    r = event.getData()
    if not r.ok then return
    m.more = r.rest
    m.entries = musicNumber(r.data, m.entries)
    musicGrow(m.queue, m.ordered, m.shuffle, r.data, libraryDraw)
    publish()
end sub

sub onSong(event as object)
    r = event.getData()
    if m.index < 0 or m.station <> invalid or m.heldMs <> invalid
        ' Stopped, held or tuned away while it started: the session the server opened is closed.
        if r.ok then netCall("endPlayback", { sessionId: r.data.sessionId }, {}, invalid, "onReported")
        return
    end if
    if r.ok
        play(r.data, m.queue[m.index].title)
    else
        failed(r, r.message)
    end if
end sub

' The song playing, from where it is, at the server's new address: the
' session and its key go on. A paused one, which would resume at the old
' address, is held for play to start it there again.
sub onServerMoved()
    if m.stream <> invalid and m.audio.state = "paused" then holdSong()
    if m.stream = invalid or (m.audio.state <> "playing" and m.audio.state <> "buffering") then return
    stream = m.stream
    stream.positionMs = Int(m.audio.position * 1000)
    play(stream, m.audio.content.title)
end sub

' From the stream's positionMs: a held song's, or a station's live one.
sub play(stream as object, title as string)
    m.stream = stream
    c = CreateObject("roSGNode", "ContentNode")
    c.url = apiJoin(homeStreamBase(m.global.server, m.global.home, m.global.trust), stream.streamUrl)
    if c.url = ""
        m.audio.control = "stop"
        clientFailure("The stream's address is not on the server.")
        return
    end if
    c.streamFormat = musicStreamFormat(stream)
    c.title = title
    c.playStart = stream.positionMs / 1000
    m.audio.content = c
    m.audio.control = "play"
    m.report.control = "start"
    publish()
end sub

' A song that will not play is skipped, its session ended; three in a row,
' until a song ends or one is picked, stop the queue with one dialog. A
' server out of reach holds the queue on the song.
sub failed(r as object, message as string)
    nextIndex = musicAdvance(m.index, m.queue.Count(), m.repeat, 1)
    after = musicAfterFailure(r, m.failures + 1, nextIndex)
    if after = "hold"
        holdSong()
        return
    end if
    m.failures = m.failures + 1
    if after = "skip"
        jump(nextIndex)
        return
    end if
    stopAll()
    alert(message)
end sub

' Where the song is, or where it was to start when no stream played.
function songMs() as integer
    if m.stream <> invalid then return nowMs()
    return m.startMs
end function

' Stops the song where it was, and ends its session; play starts it there
' again.
sub holdSong()
    heldMs = songMs()
    endSession()
    m.audio.control = "stop"
    m.heldMs = heldMs
    publish()
end sub

sub alert(message as string)
    d = CreateObject("roSGNode", "StandardMessageDialog")
    d.title = "Can't play this"
    d.message = [message]
    d.buttons = ["OK"]
    d.observeFieldScoped("buttonSelected", "onDialogClosed")
    m.top.getScene().dialog = d
end sub

sub onDialogClosed()
    m.top.getScene().dialog.close = true
end sub

sub onState()
    state = m.audio.state
    if state = "finished" and m.station <> invalid
        onStationEnd()
    else if state = "finished"
        m.failures = 0
        jump(musicAdvance(m.index, m.queue.Count(), m.repeat, 1, true))
    else if state = "error" and m.stream <> invalid
        clientFailure(m.audio.errorMsg + " (" + m.audio.errorCode.ToStr() + ")")
    else if state = "playing" or state = "paused"
        ' A pause tells the server where it stopped; no report follows until it plays.
        if state = "playing" and m.pausedAt <> invalid then m.report.control = "start"
        if state = "playing" then m.pausedAt = invalid
        if state = "paused" then m.report.control = "stop"
        if state = "paused" and m.pausedAt = invalid then m.pausedAt = Uptime(0)
        if state = "paused" and m.stream <> invalid then netCall("reportPlaybackPosition", { sessionId: m.stream.sessionId }, {}, { positionMs: nowMs(), paused: true }, "onReported")
        publish()
    end if
end sub

' The server moves down the plan, or answers 409 when none is left.
sub clientFailure(reason as string)
    netCall("reportPlaybackEvent", { sessionId: m.stream.sessionId }, {}, { kind: "client_failure", positionMs: nowMs(), reason: Left(reason, 500) }, "onFailover")
end sub

sub onFailover(event as object)
    r = event.getData()
    message = "This song won't play on this TV. " + r.message
    if r.ok and m.station <> invalid
        play(r.data.stream, m.onAir.song.title)
    else if r.ok
        play(r.data.stream, m.queue[m.index].title)
    else if r.status = 404 and m.stream <> invalid
        askReaped()
    else if m.station <> invalid
        stopStation()
        alert(message)
    else
        failed(r, message)
    end if
end sub

sub onPosition()
    m.top.position = m.audio.position
    m.top.duration = m.audio.duration
end sub

function nowMs() as integer
    return Int(m.audio.position * 1000)
end function

sub onReport()
    if m.stream = invalid or not playerReports(m.audio.state, false) then return
    netCall("reportPlaybackPosition", { sessionId: m.stream.sessionId }, {}, { positionMs: nowMs() }, "onPositionReported")
end sub

sub onPositionReported(event as object)
    if event.getData().status = 404 and m.stream <> invalid then askReaped()
end sub

' A 404 for the session: the server ends one after 30 minutes without a
' report, as a long pause leaves it.
sub askReaped()
    netCall("getPlaybackSession", { sessionId: m.stream.sessionId }, {}, invalid, "onReapAsked")
end sub

' A reaped song starts again from where it was; a station tunes in again.
' Any other end of the session is a failure.
sub onReapAsked(event as object)
    r = event.getData()
    if m.stream = invalid then return
    if not playerReaped(r)
        ' Ended some other way: a resume plays on, for the stream's own failure to show.
        if m.resuming then m.audio.control = "resume"
        m.resuming = false
        if m.audio.state = "error" then failed(r, "This song won't play on this TV.")
        return
    end if
    if m.station <> invalid
        endSession()
        m.audio.control = "stop"
        askStation()
    else
        m.heldMs = nowMs()
        startSong()
    end if
end sub

sub onReported()
end sub

' Plays on. After a long pause the server may have ended the session: where
' it is goes first, and a 404 for that starts a new session there.
sub resumeSong()
    if m.resuming then return
    if m.stream = invalid or not playerAsksFirst(m.pausedAt, Uptime(0))
        m.audio.control = "resume"
        return
    end if
    m.resuming = true
    netCall("reportPlaybackPosition", { sessionId: m.stream.sessionId }, {}, { positionMs: nowMs(), paused: true }, "onResumeAsked")
end sub

' Any answer but a 404, none included, plays on.
sub onResumeAsked(event as object)
    if not m.resuming or m.stream = invalid then return
    if event.getData().status = 404
        askReaped()
    else
        m.resuming = false
        m.audio.control = "resume"
    end if
end sub

sub endSession()
    m.resuming = false
    m.report.control = "stop"
    ' A failure answer for the session that ends here is moot, and would play into the next state.
    netDrop("onFailover")
    if m.stream = invalid then return
    netCall("endPlayback", { sessionId: m.stream.sessionId }, { positionMs: nowMs() }, invalid, "onReported")
    m.stream = invalid
end sub

sub stopAll()
    netDrop("onMore")
    m.more = invalid
    m.loadingMore = false
    dropStation()
    m.heldMs = invalid
    endSession()
    m.audio.control = "stop"
    m.index = -1
    m.queue = []
    m.ordered = []
    publish()
end sub

' Sets the queue aside as it was and asks the station what is on; Now
' playing shows the station while it answers.
sub tuneIn(station as object)
    if m.station = invalid
        m.saved = { queue: m.queue, ordered: m.ordered, index: m.index, from: m.from, playlistId: m.playlistId, shuffle: m.shuffle, heldMs: m.heldMs }
        if m.heldMs = invalid and m.index >= 0 then m.saved.heldMs = songMs()
    end if
    endSession()
    m.ends.control = "stop"
    m.audio.control = "stop"
    m.station = station
    m.retries = 0
    m.onAir = { song: invalid, lines: [], upNext: [] }
    publish()
    askStation()
end sub

sub askStation()
    m.tuning = true
    netLoad("station", { stationId: m.station.id, quality: {} }, "onStation")
end sub

' Plays the song on until it ends, or shows when the station is back;
' m.ends asks again when the server said.
sub onStation(event as object)
    m.tuning = false
    r = event.getData()
    if m.station = invalid
        ' Stopped while it tuned in: the session the server opened is closed.
        if r.ok and r.data.stream <> invalid then netCall("endPlayback", { sessionId: r.data.stream.sessionId }, {}, invalid, "onReported")
        return
    end if
    plan = stationTuneStep(enumLibraries().music, r, CreateObject("roDateTime").AsSeconds(), m.retries)
    if plan.mode = "retry"
        m.retries = m.retries + 1
    else
        m.retries = 0
    end if
    if plan.mode = "failed"
        stopStation()
        alert(r.message)
        return
    end if
    ' Now playing shows a retried failure too, while m.ends asks again.
    if plan.askIn > 0
        m.ends.duration = plan.askIn
        m.ends.control = "start"
    end if
    m.onAir = { song: invalid, lines: plan.lines, upNext: [] }
    if r.ok then m.onAir.upNext = stationUpNext(r.data.onAir)
    if plan.mode = enumOnAir().onAir
        m.onAir.song = r.data.onAir.now.song
        play(r.data.stream, m.onAir.song.title)
    else
        publish()
    end if
end sub

' The song ended, by its stream or its endsAt: its session ends and the
' station is asked again.
sub onStationEnd()
    if m.station = invalid or m.tuning then return
    m.ends.control = "stop"
    endSession()
    m.audio.control = "stop"
    askStation()
end sub

sub dropStation()
    if m.station = invalid then return
    m.ends.control = "stop"
    m.station = invalid
    m.saved = invalid
end sub

' Ends the station and brings back the queue it set aside, held.
sub stopStation()
    if m.station = invalid then return
    s = m.saved
    dropStation()
    endSession()
    m.audio.control = "stop"
    if s <> invalid and s.index >= 0
        m.queue = s.queue
        m.ordered = s.ordered
        m.index = s.index
        m.from = s.from
        m.playlistId = s.playlistId
        m.shuffle = s.shuffle
        m.heldMs = s.heldMs
    end if
    publish()
end sub

' What the chip, the track lists and Now playing draw; station is the
' station's name while one is tuned in, and song is absent while it is off
' air. Set only when it changes, as each set redraws what observes it.
sub publish()
    audio = invalid
    if m.stream <> invalid then audio = m.stream.audio
    now = {}
    if m.station <> invalid
        now = { song: m.onAir.song, station: m.station.name, imageUrl: m.station.imageUrl, lines: m.onAir.lines, from: "", upNext: m.onAir.upNext, playing: true, shuffle: false, repeat: "off", audio: audio }
    else if m.index >= 0
        upNext = []
        last = m.index + 8
        if last > m.queue.Count() - 1 then last = m.queue.Count() - 1
        for i = m.index + 1 to last
            upNext.Push(m.queue[i])
        end for
        now = { song: m.queue[m.index], from: m.from, upNext: upNext, playing: m.heldMs = invalid and m.audio.state <> "paused", shuffle: m.shuffle, repeat: m.repeat, audio: audio }
    end if
    json = FormatJson(now)
    if json = m.published then return
    m.published = json
    m.top.now = now
end sub
