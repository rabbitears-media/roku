' The player's rules that need no Video node.

' Paused as the viewer left it: the Video node is paused, or a re-decided
' stream is held to pause once it plays.
function playerPaused(state as string, hold as boolean) as boolean
    return state = "paused" or hold
end function

' Whether the Video node's position is the loaded stream's own: it reads 0,
' or the stream before, until this one plays.
function playerStarted(state as string, seconds as double) as boolean
    return (state = "playing" or state = "paused") and seconds > 0
end function

' Where the bar stands and how long it runs, in seconds. Until the player
' has the stream (startMs set) it reads 0, or the stream before; the bar then
' stands at the stream's start. Until it reports a length, the item's own.
function playerBarClock(startMs as dynamic, seconds as double, duration as double, item as object) as object
    at = seconds
    if startMs <> invalid then at = startMs / 1000
    if duration <= 0
        if item.durationMs <> invalid
            duration = item.durationMs / 1000
        else if item.metadata <> invalid and item.metadata.runtimeMinutes <> invalid
            duration = item.metadata.runtimeMinutes * 60
        end if
    end if
    return { at: at, duration: duration }
end function

' Where the viewer is, in ms: startMs, the stream's positionMs, until
' playerStarted, when the caller passes invalid.
function playerPositionMs(startMs as dynamic, seconds as double) as integer
    if startMs <> invalid then return startMs
    return Int(seconds * 1000)
end function

' What the router plays from a getUpNext answer: { item, editionId, queue,
' index, collectionId }. From a playlist, index is the answered row, and
' queue holds the rows after the one at index when the answered row is among
' them, so that the answered row is taken from it with the rows after;
' otherwise the answered item, or the video, whose channelId plays it as one.
' collectionId is the collection the answer came from.
function playerUpNext(answer as object, queue as object, index as dynamic) as object
    n = { item: answer.item, editionId: answer.editionId, queue: [], index: invalid, collectionId: answer.collectionId }
    if answer.video <> invalid then n.item = answer.video
    if n.item = invalid then n.item = { id: answer.itemId }
    if answer.index = invalid then return n
    n.index = answer.index
    if index = invalid then return n
    skip = answer.index - index
    if skip < 1 or skip > queue.Count() then return n
    n.item = queue[skip - 1]
    for i = skip to queue.Count() - 1
        n.queue.Push(queue[i])
    end for
    return n
end function

' The getUpNext call, { params, query }, at the end of what p, the
' player's params, plays; invalid for a Shuffle, whose queue has no
' playlist, so the server's Up next knows nothing of it, and for a title
' played alone, as from Search, which has no Up next.
function playerUpNextCall(p as object, profileId as string, shuffled as boolean) as dynamic
    if shuffled or p.alone = true then return invalid
    query = {}
    if p.playlistId <> invalid then query.playlistId = p.playlistId
    if p.playlistId <> invalid and p.index <> invalid then query.index = p.index
    if p.collectionId <> invalid then query.collectionId = p.collectionId
    return { params: { profileId: profileId, itemId: p.item.id }, query: query }
end function

' The next title Next plays, from the server's nextId: together, or played
' alone, it stops at the end; a playlist, a collection or Shuffle goes on to
' its queue's next row and stops after its last, never on to the show's next
' episode.
function playerNextId(nextId as dynamic, p as object, together as boolean, shuffled as boolean, queue as object) as dynamic
    if together or p.playlistId <> invalid or p.collectionId <> invalid or shuffled or p.alone = true then nextId = invalid
    if queue.Count() > 0 then nextId = queue[0].id
    return nextId
end function

' What the end of the video does: a station's "program" asks for the next,
' a Watch Together's "leave" leaves it for this TV alone, and anything else
' offers "upNext".
function playerAtEnd(station as boolean, together as boolean) as string
    if station then return "program"
    if together then return "leave"
    return "upNext"
end function

' What a closed player leaves the router to end, from atMs: { endSession,
' endPositionMs, leaveTogether, leaveScope }; a Watch Together w is left
' for this TV alone.
function playerHeld(atMs as integer, stream as dynamic, w as dynamic) as object
    n = { endPositionMs: atMs }
    if stream <> invalid then n.endSession = stream.sessionId
    if w <> invalid
        n.leaveTogether = w.id
        n.leaveScope = "self"
    end if
    return n
end function

' The router's navigate from a player that closed with held, playerHeld's,
' to target, leaving its Watch Together with scope. Next plays the next of
' s, { info, shuffle, queue, upNext, params, containerCount, collectionIds }:
' a Shuffle's next row from its start, the Up next card's title, a
' playlist's next row, else info's nextId.
function playerLeave(held as object, target as string, scope as string, s as object) as object
    n = held
    n.to = target
    n.leaveScope = scope
    if target = "next" then n.item = { id: s.info.nextId }
    if target = "next" and s.shuffle
        n.Append(libraryQueueNext(s.queue))
    else if target = "next" and s.upNext <> invalid
        n.item = s.upNext.item
        n.editionId = s.upNext.editionId
        n.queue = s.upNext.queue
        n.index = s.upNext.index
        n.playlistId = invalid
        if n.index <> invalid then n.playlistId = s.params.playlistId
        n.collectionId = s.upNext.collectionId
        n.containerName = s.params.containerName
        n.containerCount = s.containerCount
        if n.collectionId <> invalid and s.collectionIds <> invalid then n.index = controlsIndexOf(s.collectionIds, n.item.id)
    else if target = "next" and s.queue.Count() > 0
        n.item = s.queue[0]
        n.editionId = s.queue[0].editionId
        n.queue = []
        for i = 1 to s.queue.Count() - 1
            n.queue.Push(s.queue[i])
        end for
        n.playlistId = s.params.playlistId
        n.containerName = s.params.containerName
        n.containerCount = s.containerCount
        if s.params.index <> invalid then n.index = s.params.index + 1
    end if
    return n
end function

' The seconds one press of Left moves back: the profile's own, or 10 when
' there is no profile, or the account stands in for one.
function playerSkipBack(profile as dynamic) as integer
    if profile = invalid or profile.skipBackSeconds = invalid then return 10
    return profile.skipBackSeconds
end function

' The seconds one press of Right moves forward, as playerSkipBack.
function playerSkipForward(profile as dynamic) as integer
    if profile = invalid or profile.skipForwardSeconds = invalid then return 10
    return profile.skipForwardSeconds
end function

' Steps a press moves: one more than the press before when it comes the
' same way within 0.6 s of it, up to six, and never fewer than least, 1
' for an arrow and 3 for Rewind or Fast forward. last is 0 for none.
function playerPressSteps(last as integer, sinceMs as integer, sameWay as boolean, least as integer) as integer
    steps = least
    if sameWay and sinceMs <= 600 and last + 1 > steps then steps = last + 1
    if steps > 6 then steps = 6
    return steps
end function

' The stage, 1 to 4, of a scan by how long its key has been held, or 0
' before it scans; least is 1 for an arrow and 2 for Rewind or Fast forward.
function playerScanStage(heldMs as integer, least as integer) as integer
    if heldMs < 500 then return 0
    stage = 1
    if heldMs >= 2000 then stage = 2
    if heldMs >= 4000 then stage = 3
    if heldMs >= 8000 then stage = 4
    if stage < least then stage = least
    return stage
end function

' The seconds each of a scan's four moves a second covers, by stage; the
' same for everyone, whatever the skip amounts.
function playerScanMove(stage as integer) as integer
    return [0, 10, 30, 60, 150][stage]
end function

function playerScanSpeed(stage as integer) as string
    seconds = playerScanMove(stage) * 4
    if seconds < 60 then return seconds.ToStr() + " s a second"
    return (seconds \ 60).ToStr() + " min a second"
end function

' How far a scrub has moved from where it began, as +13:10.
function playerMoved(seconds as dynamic) as string
    if seconds < 0 then return "-" + formatClock(-seconds)
    return "+" + formatClock(seconds)
end function

' The index of the chapter playing at ms, the last in the file's order to
' start at or before it, or -1 before the first; a title with fewer than
' two chapters has none.
function playerChapterAt(chapters as object, ms as dynamic) as integer
    at = -1
    if chapters.Count() < 2 then return at
    for i = 0 to chapters.Count() - 1
        if chapters[i].startMs <= ms then at = i
    end for
    return at
end function

' Chapter i as the player names it, 3 · Lighthouse Keeper, or Chapter 3
' without a title.
function playerChapterName(chapters as object, i as integer) as string
    n = (i + 1).ToStr()
    title = chapters[i].title
    if title = invalid or title = "" then return "Chapter " + n
    return n + " · " + title
end function

' The first of the five chapter cards the strip shows, which keep the
' focused one in the middle where they can.
function playerStripFirst(focus as integer, count as integer) as integer
    first = focus - 2
    if first > count - 5 then first = count - 5
    if first < 0 then first = 0
    return first
end function

' The subtitle a title starts with while the viewer has picked none, by
' the Roku's captions mode, system: Off, only the forced track; any other
' mode a full track in the preferred caption language, else the first full
' track, else the forced one. tracks is the item's subtitle Tracks.
function playerSubtitleDefault(system as string, tracks as object, language as string) as string
    if system = "Off" then return "forced"
    first = invalid
    for each t in tracks
        if not libraryTrackForced(t)
            if t.language = language then return t.id
            if first = invalid then first = t.id
        end if
    end for
    if first = invalid then return "forced"
    return first
end function

' The audio track a title plays while the viewer picked none, as the
' server picks it: the first in the profile's language, compared ignoring
' case, else the file's default, else the first; invalid with no tracks.
function playerAudioDefault(tracks as object, language as string) as dynamic
    if language <> ""
        for each t in tracks
            if t.language <> invalid and LCase(t.language) = LCase(language) then return t
        end for
    end if
    for each t in tracks
        if t.isDefault = true then return t
    end for
    if tracks.Count() > 0 then return tracks[0]
    return invalid
end function

' The audio track playing: the one audioTrackId names, invalid when the
' file lacks it, else playerAudioDefault.
function playerAudioPlaying(tracks as object, audioTrackId as dynamic, language as string) as dynamic
    if audioTrackId = invalid then return playerAudioDefault(tracks, language)
    for each t in tracks
        if t.id = audioTrackId then return t
    end for
    return invalid
end function

' The subtitle a title starts with by the profile's subtitle language, for
' the audio playing, which is invalid or without a language when unknown:
' audio in another language, the first full track in it; audio in it, or
' of no known language, the forced track in it when forced, the stream's
' sidecars, has one; else "off". subtitles are the item's full text tracks.
function playerSubtitleByLanguage(language as string, audio as dynamic, subtitles as object, forced as object) as string
    want = LCase(language)
    spoken = ""
    if audio <> invalid and audio.language <> invalid then spoken = LCase(audio.language)
    if spoken <> "" and spoken <> "und" and spoken <> want
        for each t in subtitles
            if not libraryTrackForced(t) and t.language <> invalid and LCase(t.language) = want then return t.id
        end for
        return "off"
    end if
    for each s in forced
        if s.language <> invalid and LCase(s.language) = want then return "forced"
    end for
    return "off"
end function

' The subtitle a title starts with while the viewer has picked none: by the
' profile's subtitle language when it has one, else by the Roku's captions
' mode and preferred language. info holds the file's audio and subtitles.
function playerSubtitleStart(profile as object, audioTrackId as dynamic, info as object, sidecars as object, system as string, preferred as string) as string
    language = profileLanguage(profile.subtitleLanguage)
    if language = "" then return playerSubtitleDefault(system, info.subtitles, preferred)
    audio = playerAudioPlaying(info.audio, audioTrackId, profileLanguage(profile.audioLanguage))
    return playerSubtitleByLanguage(language, audio, info.subtitles, sidecars)
end function

' { url, mode }: the sidecar to load for subtitle, "off", "forced" or a
' track id, and the captions mode to set. A pick in the player, picked,
' sets On or Off as Roku's own captions menu does; without one mode is
' invalid and the Roku's own mode decides whether the track shows.
function playerCaptions(subtitle as string, picked as boolean, sidecars as object) as object
    url = invalid
    for each s in sidecars
        if subtitle <> "off" and ((subtitle = "forced" and s.forced) or s.trackId = subtitle) then url = s.url
    end for
    mode = invalid
    if picked and url = invalid then mode = "Off"
    if picked and url <> invalid then mode = "On"
    return { url: url, mode: mode }
end function
