' Stations as a TV shows them: the server decides what is on and when;
' these only word its answer and say when to ask again. Instants are UTC
' and read in the device's local time.

' Seconds since 1970 of a UTC instant, its fraction dropped.
function stationSeconds(iso as string) as integer
    d = CreateObject("roDateTime")
    d.FromISO8601String(Left(iso, 19) + "Z")
    return d.AsSeconds()
end function

function stationLocal(iso as string) as object
    d = CreateObject("roDateTime")
    d.FromSeconds(stationSeconds(iso))
    d.ToLocalTime()
    return d
end function

' 4:00 PM.
function stationClock(iso as string) as string
    d = stationLocal(iso)
    h = d.GetHours()
    half = "AM"
    if h >= 12 then half = "PM"
    h = h mod 12
    if h = 0 then h = 12
    return h.ToStr() + ":" + formatTwo(d.GetMinutes()) + " " + half
end function

' A tile's caption and the player's lines: On now and Next on air, Up next
' at its time between programs, Back off schedule, today or a weekday as
' nowSeconds, by default the device's clock, falls, and Off the air with
' nothing to come. A music station's Next has no time.
function stationLines(kind as string, onAir as object, nowSeconds = -1 as integer) as object
    lines = []
    upcoming = onAir["next"]
    if onAir.status = enumOnAir().onAir and onAir.now <> invalid then lines.Push("On now: " + stationProgramTitle(onAir.now))
    if upcoming = invalid
        if onAir.status <> enumOnAir().onAir then lines.Push("Off the air")
        return lines
    end if
    if onAir.status = enumOnAir().offSchedule
        back = stationLocal(upcoming.startsAt)
        now = CreateObject("roDateTime")
        if nowSeconds >= 0 then now.FromSeconds(nowSeconds)
        now.ToLocalTime()
        day = back.GetWeekday()
        if Left(back.ToISOString(), 10) = Left(now.ToISOString(), 10) then day = "today"
        lines.Push("Back " + day + " at " + stationClock(upcoming.startsAt))
    else if onAir.status = enumOnAir().betweenPrograms
        lines.Push("Up next at " + stationClock(upcoming.startsAt) + ": " + stationProgramTitle(upcoming))
    else if kind = enumLibraries().music
        lines.Push("Next: " + stationProgramTitle(upcoming))
    else
        lines.Push("Next: " + stationProgramTitle(upcoming) + " at " + stationClock(upcoming.startsAt))
    end if
    return lines
end function

'' A song by its title and artist, an episode by its show and code, anything
' else as a playlist entry.
function stationProgramTitle(p as object) as string
    if p.song <> invalid then return p.song.title + " · " + p.song.artistName
    if p.show <> invalid and p.item <> invalid then return itemTitle(p.show) + " · " + formatEpisodeCode(p.item)
    return playlistEntryTitle(p)
end function

' The artwork a tile shows, of what is on else what is next, as { id,
' path }, id coloring its placeholder; invalid when neither or it has no
' art, for the plain named tile.
function stationArt(onAir as object) as dynamic
    p = onAir.now
    if p = invalid then p = onAir["next"]
    if p = invalid then return invalid
    art = { id: p.itemId, path: "" }
    if p.song <> invalid
        art = { id: p.song.albumId, path: apiArtPath(p.song, "posterUrl") }
    else if p.kind = enumKinds().movie
        art.path = apiArtPath(p.item, "backdropUrl")
    else
        art.path = apiArtPath(p.item, "posterUrl")
    end if
    if art.path = "" then return invalid
    return art
end function

' What a tune-in answer, { stream, onAir, resumesAt }, means at nowSeconds:
' play until the program ends, or wait between programs or off schedule
' for resumesAt. askIn is when to ask again, at least a second away so a
' slow device clock never asks in a loop, or -1 when nothing is scheduled.
function stationNext(kind as string, d as object, nowSeconds as integer) as object
    mode = d.onAir.status
    at = d.resumesAt
    if d.stream <> invalid
        mode = enumOnAir().onAir
        at = d.onAir.now.endsAt
    else if mode <> enumOnAir().offSchedule
        mode = enumOnAir().betweenPrograms
    end if
    askIn = -1
    if at <> invalid
        askIn = stationSeconds(at) - nowSeconds
        if askIn < 1 then askIn = 1
    end if
    ' Worded by mode: onAir read after a 409 may already show the next program on.
    shown = { status: mode, now: d.onAir.now }
    shown["next"] = d.onAir["next"]
    return { mode: mode, askIn: askIn, lines: stationLines(kind, shown, nowSeconds) }
end function

' Seconds until a failed tune-in, r, is asked again after retries in a row:
' 5 when the server failed or could not be reached, twice as long each
' retry up to a minute; -1 for a refusal, which stands.
function stationRetryIn(r as object, retries = 0 as integer) as integer
    if r.status > 0 and r.status < 500 then return -1
    wait = 5
    for i = 1 to retries
        wait = wait * 2
        if wait >= 60 then return 60
    end for
    return wait
end function

' What a player does with a tune-in result, r, at nowSeconds: its
' stationNext plan, or mode retry, shown with askIn when the failure is
' asked again after retries in a row, or failed, which stands; lines word
' either failure.
function stationTuneStep(kind as string, r as object, nowSeconds as integer, retries = 0 as integer) as object
    if r.ok then return stationNext(kind, r.data, nowSeconds)
    retryIn = stationRetryIn(r, retries)
    if retryIn > 0 then return { mode: "retry", askIn: retryIn, lines: [r.message] }
    return { mode: "failed", askIn: -1, lines: [r.message] }
end function

' A music station's read-only Up next: the songs of upNext, in the order
' they play.
function stationUpNext(onAir as object) as object
    songs = []
    for each p in onAir.upNext
        if p.song <> invalid then songs.Push(p.song)
    end for
    return songs
end function

' Nobody pauses, seeks or skips a station.
function stationIgnores(key as string) as boolean
    return key = "play" or key = "rewind" or key = "fastforward" or key = "replay"
end function

' Home's On now tile names a station with its kind, Movies: Marvel, or by
' name alone for a kind this build does not know.
function stationOnNowName(s as object) as string
    kind = formatLibraryKind(s.kind)
    if kind = "" then return s.name
    return kind + ": " + s.name
end function

' How far through the program on, 0 to 1, as the server answered; invalid
' with none on or no length.
function stationOnNowProgress(onAir as object) as dynamic
    if onAir.now = invalid or onAir.positionMs = invalid then return invalid
    length = onAir.now.durationMs
    if length = invalid or length <= 0 then return invalid
    done = onAir.positionMs / length
    if done > 1 then done = 1.0
    return done
end function
