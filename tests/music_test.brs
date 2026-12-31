sub testDetailsOfALosslessDirectPlay()
    groups = musicDetails({
        source: { codec: "flac", lossless: true, bitrate: 2115600, sampleRateHz: 96000, bitDepth: 24, channels: 2, sizeBytes: 67400000 }
        delivered: { verdict: "direct_play", codec: "flac", bitrate: 2115600, lossless: true }
    })
    assertEqual(groups, [
        {
            title: "Source", rows: [
                { label: "Format", value: "FLAC", tone: "text", tag: "Lossless" }
                { label: "Bitrate", value: "2,116 kb/s", tone: "text", tag: "" }
                { label: "Sample rate", value: "96 kHz", tone: "text", tag: "" }
                { label: "Bit depth", value: "24-bit", tone: "text", tag: "" }
                { label: "Channels", value: "Stereo", tone: "text", tag: "" }
                { label: "Size", value: "67.4 MB", tone: "text", tag: "" }
            ]
        }
        {
            title: "Delivered", rows: [
                { label: "Playback", value: "Direct play", tone: "ok", tag: "" }
                { label: "Codec", value: "FLAC", tone: "text", tag: "" }
                { label: "Bitrate", value: "2,116 kb/s", tone: "text", tag: "" }
            ]
        }
    ])
end sub

sub testDetailsOfAConvertedSongLeaveOutWhatIsAbsent()
    groups = musicDetails({
        source: { codec: "opus", lossless: false, sampleRateHz: 44100, channels: 6 }
        delivered: { verdict: "audio_transcode", codec: "aac", bitrate: 256000, lossless: false }
    })
    assertEqual(groups[0].rows, [
        { label: "Format", value: "Opus", tone: "text", tag: "" }
        { label: "Sample rate", value: "44.1 kHz", tone: "text", tag: "" }
        { label: "Channels", value: "6 channels", tone: "text", tag: "" }
    ])
    assertEqual(groups[1].rows, [
        { label: "Playback", value: "Audio transcode", tone: "accent", tag: "" }
        { label: "Codec", value: "AAC", tone: "text", tag: "" }
        { label: "Bitrate", value: "256 kb/s", tone: "text", tag: "" }
    ])
end sub

sub testDetailsNameMonoAndRemux()
    groups = musicDetails({ source: { channels: 1, sampleRateHz: 22050 }, delivered: { verdict: "remux", codec: "mp3", bitrate: 1005000 } })
    assertEqual(groups[0].rows, [
        { label: "Sample rate", value: "22.05 kHz", tone: "text", tag: "" }
        { label: "Channels", value: "Mono", tone: "text", tag: "" }
    ])
    assertEqual(groups[1].rows[0], { label: "Playback", value: "Remux", tone: "ok", tag: "" })
    assertEqual(groups[1].rows[2], { label: "Bitrate", value: "1,005 kb/s", tone: "text", tag: "" })
end sub

sub testDetailsOfNoAudioIsNothing()
    assertEqual(musicDetails(invalid), [])
end sub

sub testStreamFormatFollowsWhatIsDelivered()
    assertEqual(musicStreamFormat({ streamKind: "hls", negotiated: { audioCodec: "aac" } }), "hls")
    assertEqual(musicStreamFormat({ streamKind: "file", negotiated: { audioCodec: "flac" } }), "flac")
    assertEqual(musicStreamFormat({ streamKind: "file", negotiated: { audioCodec: "mp3" } }), "mp3")
    assertEqual(musicStreamFormat({ streamKind: "file", negotiated: { audioCodec: "alac" } }), "mp4")
    assertEqual(musicStreamFormat({ streamKind: "file", negotiated: {} }), "mp4")
end sub

sub testAdvanceStopsAtTheEndUnlessRepeating()
    assertEqual(musicAdvance(0, 3, "off", 1), 1)
    assertEqual(musicAdvance(2, 3, "off", 1), -1)
    assertEqual(musicAdvance(2, 3, "all", 1), 0)
    assertEqual(musicAdvance(1, 3, "off", -1), 0)
    assertEqual(musicAdvance(0, 3, "off", -1), 0, "previous on the first restarts it")
    assertEqual(musicAdvance(0, 3, "all", -1), 2)
    assertEqual(musicAdvance(0, 0, "all", 1), -1, "an empty queue")
end sub

sub testRepeatOneHoldsOnlyASongThatEndsOnItsOwn()
    assertEqual(musicAdvance(1, 3, "one", 1, true), 1, "ended")
    assertEqual(musicAdvance(1, 3, "one", 1), 2, "Next moves on")
    assertEqual(musicAdvance(2, 3, "one", 1), 0, "and wraps, as Repeat does")
    assertEqual(musicAdvance(0, 3, "one", -1), 2)
    assertEqual(musicAdvance(2, 3, "all", 1, true), 0)
    assertEqual(musicAdvance(2, 3, "off", 1, true), -1)
end sub

sub testRepeatCyclesOffAllOne()
    assertEqual([musicRepeatAfter("off"), musicRepeatAfter("all"), musicRepeatAfter("one")], ["all", "one", "off"])
    assertEqual([musicRepeatIcon("off"), musicRepeatIcon("all"), musicRepeatIcon("one")], ["lucide-repeat.png", "lucide-repeat.png", "lucide-repeat-1.png"])
end sub

sub testNowPlayingHintsSayWhatTheFocusedControlDoes()
    assertEqual(musicHints("seek", false, true), ["* shows the file details."], "no hint to change track")
    assertEqual(musicHints("seek", true, true), ["* shows the album art."])
    assertEqual(musicHints("shuffle", false, true), ["* shows the file details."], "left and right move between the buttons")
    assertEqual(musicHints("stop", false, false), [], "no file details to show")
    assertEqual(musicHints("u2", false, true), ["* removes the song from Next up."])
    assertEqual(musicHints("clear", false, true), ["* shows the file details."])
end sub

' A draw that always takes the first of the songs left: a deal moves the
' first to the end.
function takeFirst(n as integer) as integer
    return 0
end function

function songIds(songs as object) as object
    out = []
    for each s in songs
        out.Push(s.id)
    end for
    return out
end function

sub testShuffleKeepsTheCurrentSongFirst()
    songs = [{ id: 1 }, { id: 2 }, { id: 3 }, { id: 4 }, { id: 5 }]
    out = musicShuffle(songs, 2, takeFirst)
    assertEqual(songIds(out), [3, 2, 4, 5, 1], "the rest dealt")
    assertEqual(songIds(songs), [1, 2, 3, 4, 5], "the queue it was dealt from is left as it was")
end sub

sub testTheQueueGrowsWhenPlaybackNearsItsEnd()
    more = { op: "listMusicSongs", params: {}, query: {}, offset: 2000 }
    assertTrue(musicMoreDue(1980, 2000, more, false), "near the end")
    assertTrue(musicMoreDue(1999, 2000, more, false), "on the last song")
    assertTrue(not musicMoreDue(0, 2000, more, false), "far from the end")
    assertTrue(not musicMoreDue(1999, 2000, more, true), "a batch in flight")
    assertTrue(not musicMoreDue(1999, 2000, invalid, false), "the list is exhausted")
end sub

' Play in a list that pages hands the queue every song before the one played,
' for Previous and Repeat all, and up to 200 after it, and the list goes on
' from the last of them.
sub testAQueueFromAPagedListTakesTheSongsUpToTheOnePlayedAndSomeAfter()
    songs = []
    for i = 0 to 999
        songs.Push({ id: i })
    end for
    more = { op: "listMusicSongs", params: {}, query: { sort: "title" }, offset: 1000 }
    w = musicWindow(songs, 500, more)
    assertEqual(w.songs.Count(), 700)
    assertEqual(w.songs[w.index].id, 500, "the song played")
    assertEqual(w.songs[0].id, 0, "every song before it, for Previous and Repeat all")
    assertEqual(w.more, { op: "listMusicSongs", params: {}, query: { sort: "title" }, offset: 700 }, "on right after the last handed")
    assertEqual(more.offset, 1000, "the caller's args are left as they were")
    w = musicWindow(songs, 10, more)
    assertEqual([w.songs[0].id, w.songs.Count(), w.index, w.more.offset], [0, 210, 10, 210])
    w = musicWindow(songs, 990, more)
    assertEqual([w.songs[0].id, w.songs.Count(), w.index, w.more.offset], [0, 1000, 990, 1000], "near the end of what is loaded")
    w = musicWindow([{ id: 1 }, { id: 2 }], 1, invalid)
    assertEqual([songIds(w.songs), w.index, w.more], [[1, 2], 1, invalid], "a list that cannot page goes whole")
end sub

' A list whose every row is queued, or whose rows are all before the end of the
' window, has none left to page in.
sub testAWindowThatReachesTheListsLastRowPagesNothingMore()
    songs = []
    for i = 0 to 299
        songs.Push({ id: i })
    end for
    whole = { op: "listMusicSongs", params: {}, query: {}, offset: 300, total: 300 }
    w = musicWindow(songs, 250, whole)
    assertEqual([w.songs.Count(), w.index, w.more], [300, 250, invalid], "the window takes the last row")
    w = musicWindow(songs, 50, whole)
    assertEqual([w.songs.Count(), w.more.offset], [250, 250], "rows past the window remain")
    unknown = { op: "listMusicSongs", params: {}, query: {}, offset: 300 }
    w = musicWindow(songs, 250, unknown)
    assertEqual(w.more.offset, 300, "a list of unknown size is asked once more")
end sub

sub testAGrownQueueKeepsItsOrderWithoutShuffle()
    q = [{ id: 1 }, { id: 2 }]
    musicGrow(q, q, false, [{ id: 3 }, { id: 4 }], takeFirst)
    assertEqual(q.Count(), 4)
    assertEqual(q[3].id, 4)
end sub

sub testAGrownShuffledQueueDealsTheBatchAfterWhatIsQueued()
    ordered = [{ id: 1 }, { id: 2 }, { id: 3 }]
    queue = [{ id: 2 }, { id: 3 }, { id: 1 }]
    batch = []
    for i = 4 to 40
        batch.Push({ id: i })
    end for
    musicGrow(queue, ordered, true, batch, takeFirst)
    assertEqual(ordered.Count(), 40)
    assertEqual(ordered[39].id, 40, "the original order is kept for shuffle off")
    assertEqual(queue.Count(), 40)
    assertEqual([queue[0].id, queue[1].id, queue[2].id], [2, 3, 1], "what is queued does not move")
    assertEqual([queue[3].id, queue[38].id, queue[39].id], [5, 40, 4], "the batch is dealt")
end sub

sub testAlbumFactsAsTheBoardPrintsThem()
    album = { year: 2007, songCount: 10, durationMs: 42 * 60000 + 29000, lossless: true }
    assertEqual(musicAlbumFacts(album), ["2007", "10 songs", "42m"])
    assertEqual(musicAlbumFacts({ songCount: 1, durationMs: 75 * 60000 }), ["1 song", "1h 15m"])
end sub

sub testArtistFactsNameTheFirstGenre()
    artist = { albumCount: 9, songCount: 112, genres: [{ id: 1, name: "Alternative rock" }, { id: 2, name: "Art rock" }] }
    assertEqual(musicArtistFacts(artist), ["9 albums", "112 songs", "Alternative rock"])
    assertEqual(musicArtistFacts({ albumCount: 1, songCount: 1, genres: [] }), ["1 album", "1 song"])
end sub

sub testAFailureWithTheServerOutOfReachStopsOnTheSongWithoutSkipping()
    unreachable = apiResult(-28, "")
    assertEqual(musicAfterFailure(unreachable, 1, 1), "hold", "out of reach")
    refused = apiResult(409, "{""code"": ""no_playable_entry"", ""message"": ""no""}")
    assertEqual(musicAfterFailure(refused, 1, 1), "skip", "the server refused the song")
    assertEqual(musicAfterFailure(refused, 3, 1), "stop", "three in a row")
    assertEqual(musicAfterFailure(refused, 1, -1), "stop", "the last song")
end sub

sub testSongNumbersAreTrackNumbersOrPositions()
    assertEqual(musicSongNumber({ trackNumber: 4 }, 0), "4")
    assertEqual(musicSongNumber({}, 2), "3")
end sub

function entryIds(songs as object) as object
    out = []
    for each s in songs
        out.Push(s.entry)
    end for
    return out
end function

sub testEntriesAreNumberedSoTheSameSongQueuedTwiceIsTwo()
    songs = [{ id: 1 }, { id: 2 }, { id: 1 }]
    assertEqual(musicNumber(songs, 5), 8, "the number after the last")
    assertEqual(entryIds(songs), [5, 6, 7])
    assertEqual(musicEntryAt(songs, 7), 2)
    assertEqual(musicEntryAt(songs, 9), -1, "gone")
end sub

sub testRemovingTakesOnlyAnUpNextEntryOutOfBothOrders()
    ordered = [{ id: 1 }, { id: 2 }, { id: 1 }, { id: 3 }]
    musicNumber(ordered, 0)
    queue = [ordered[1], ordered[2], ordered[0], ordered[3]]
    assertTrue(musicRemove(queue, ordered, 0, 0), "the first song 1, queued after the playing one")
    assertEqual(entryIds(queue), [1, 2, 3])
    assertEqual(entryIds(ordered), [1, 2, 3], "shuffle off finds it gone too, not the other song 1")
    assertTrue(not musicRemove(queue, ordered, 0, 1), "the playing entry stays")
    assertTrue(not musicRemove(queue, ordered, 1, 1), "nor history")
    assertTrue(not musicRemove(queue, ordered, 0, 9), "nor one already gone")
    assertEqual(entryIds(queue), [1, 2, 3])
end sub

sub testRemovingFromAnUnshuffledQueueRemovesItOnce()
    q = [{ id: 1 }, { id: 2 }, { id: 3 }]
    musicNumber(q, 0)
    assertTrue(musicRemove(q, q, 0, 2))
    assertEqual(entryIds(q), [0, 1])
end sub

sub testClearingEmptiesUpNextAndKeepsTheRest()
    ordered = [{ id: 1 }, { id: 2 }, { id: 3 }, { id: 4 }]
    musicNumber(ordered, 0)
    queue = [ordered[3], ordered[1], ordered[0], ordered[2]]
    musicClearUpNext(queue, ordered, 1)
    assertEqual(entryIds(queue), [3, 1], "history and the playing song")
    assertEqual(entryIds(ordered), [1, 3], "shuffle off has only those")
    q = [{ id: 1 }, { id: 2 }, { id: 3 }]
    musicNumber(q, 0)
    musicClearUpNext(q, q, 0)
    assertEqual(entryIds(q), [0], "unshuffled")
    musicClearUpNext(q, q, 0)
    assertEqual(entryIds(q), [0], "already empty")
end sub

sub testPreviousAndNextAreButtonsAndNoArrowChangesTrackOrSeeks()
    assertEqual([musicKeyOp("OK", "previous"), musicKeyOp("OK", "next")], ["previous", "next"])
    for each key in ["left", "right"]
        for each current in ["seek", "previous", "next", "shuffle", "repeat", "stop"]
            assertEqual(musicKeyOp(key, current), invalid, key + " on " + current + " only moves focus")
        end for
    end for
    assertEqual([musicKeyOp("OK", "seek"), musicKeyOp("OK", "shuffle"), musicKeyOp("OK", "repeat")], ["toggle", "shuffle", "repeat"])
    assertEqual([musicKeyOp("play", "stop"), musicKeyOp("rewind", "repeat"), musicKeyOp("fastforward", "seek")], ["toggle", "previous", "next"], "the transport keys anywhere")
    assertEqual([musicKeyOp("left", "shuffle"), musicKeyOp("up", "seek"), musicKeyOp("OK", "stop")], [invalid, invalid, invalid], "a key that sends none")
    for each key in ["left", "right", "OK", "play", "rewind", "fastforward", "up", "down"]
        for each current in ["seek", "previous", "next", "shuffle", "repeat", "stop"]
            assertTrue(musicKeyOp(key, current) <> "seek", key + " on " + current)
        end for
    end for
end sub

sub testNowPlayingRedrawsOnlyForWhatItShows()
    was = { song: { id: 1 }, from: "Low Tide", upNext: [{ id: 2 }], playing: true, shuffle: false, repeat: "off", audio: { source: { codec: "flac" } } }
    assertEqual(musicNowMoved(invalid, was), "all", "the first")
    paused = {}
    paused.Append(was)
    paused.playing = false
    assertEqual(musicNowMoved(was, paused), "", "a pause it does not show")
    stream = {}
    stream.Append(paused)
    stream.audio = { source: { codec: "flac" }, delivered: { verdict: "direct" } }
    assertEqual(musicNowMoved(paused, stream), "audio", "the stream's details")
    for each field in ["song", "upNext", "shuffle", "repeat", "station", "lines"]
        moved = {}
        moved.Append(stream)
        moved[field] = "other"
        assertEqual(musicNowMoved(stream, moved), "all", field)
    end for
    assertEqual(musicNowMoved(was, {}), "all", "nothing playing")
end sub

' An artist's Play and Shuffle read the first 400 songs, in release order, and
' the player pages the rest as the queue plays.
sub testAnArtistsSongsLoadAWindowAndPageTheRest()
    assertEqual(musicArtistLoad("a1"), { op: "listMusicSongs", params: {}, query: { artistId: "a1", sort: "released" }, offset: 0, max: 400 })
    rest = { op: "listMusicSongs", params: {}, query: { artistId: "a1", sort: "released" }, offset: 400 }
    assertEqual(musicArtistMore({ ok: true, data: [], rest: rest, total: 900 }), { op: "listMusicSongs", params: {}, query: { artistId: "a1", sort: "released" }, offset: 400, total: 900 })
    assertEqual(rest.DoesExist("total"), false, "the load's own args are left as they were")
    assertEqual(musicArtistMore({ ok: true, data: [], rest: invalid, total: 3 }), invalid, "an artist loaded whole goes whole")
end sub
