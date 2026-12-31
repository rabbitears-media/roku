' Instants are UTC; the runner sets the local zone to New York.

function stationMovie(title as string, startsAt as string, endsAt as string) as object
    return { itemId: 41, editionId: 9, kind: "movie", startsAt: startsAt, endsAt: endsAt, durationMs: 6000000, item: { id: 41, parsedTitle: LCase(title), metadata: { title: title }, backdropUrl: "/api/v2/artwork/w1280/m.jpg" } }
end function

function stationSong(title as string, startsAt as string) as object
    return { itemId: 77, editionId: 77, kind: "song", startsAt: startsAt, endsAt: startsAt, durationMs: 215000, song: { id: 77, albumId: 12, title: title, artistName: "The Tides", posterUrl: "/api/v2/artwork/caa/a.jpg" } }
end function

sub testOnAirSaysWhatIsOnAndWhatIsNextInLocalTime()
    onAir = { status: "on_air", positionMs: 4328000, now: stationMovie("The Lantern Keeper", "2026-11-13T19:00:00Z", "2026-11-13T20:52:00Z"), next: stationMovie("Salt and Ember", "2026-11-13T21:00:00Z", "2026-11-13T22:40:00Z") }
    assertEqual(stationLines("movies", onAir), ["On now: The Lantern Keeper", "Next: Salt and Ember at 4:00 PM"])
    onAir.Delete("next")
    assertEqual(stationLines("movies", onAir), ["On now: The Lantern Keeper"], "nothing more scheduled")
end sub

sub testBetweenProgramsSaysWhatIsNext()
    onAir = { status: "between_programs", next: stationMovie("Moon Pie", "2026-11-13T21:00:00Z", "2026-11-13T22:30:00Z") }
    assertEqual(stationLines("tv", onAir), ["Up next at 4:00 PM: Moon Pie"])
    assertEqual(stationLines("tv", { status: "between_programs" }), ["Off the air"], "nothing scheduled")
end sub

sub testOffScheduleSaysWhenItIsBack()
    onAir = { status: "off_schedule", next: stationMovie("Moon Pie", "2026-11-21T03:00:00Z", "2026-11-21T04:30:00Z") }
    assertEqual(stationLines("movies", onAir), ["Back Friday at 10:00 PM"])
    assertEqual(stationLines("music", onAir), ["Back Friday at 10:00 PM"], "music keeps the time")
    assertEqual(stationLines("movies", onAir, stationSeconds("2026-11-20T14:00:00Z")), ["Back today at 10:00 PM"], "9 AM the same day in New York")
    assertEqual(stationLines("movies", onAir, stationSeconds("2026-11-21T02:00:00Z")), ["Back today at 10:00 PM"], "9 PM, the next UTC day, still Friday here")
    assertEqual(stationLines("movies", onAir, stationSeconds("2026-11-20T04:00:00Z")), ["Back Friday at 10:00 PM"], "Thursday night")
    assertEqual(stationLines("movies", { status: "off_schedule" }), ["Off the air"])
end sub

sub testMusicNextHasNoTime()
    onAir = { status: "on_air", now: stationSong("Paper Lanterns", "2026-11-13T21:00:00Z"), next: stationSong("Slow Tide", "2026-11-13T21:03:38Z") }
    assertEqual(stationLines("music", onAir), ["On now: Paper Lanterns · The Tides", "Next: Slow Tide · The Tides"], "a song by its artist")
end sub

sub testAnEpisodeIsNamedByItsShowAndCode()
    episode = { itemId: 52, editionId: 52, kind: "episode", startsAt: "2026-11-13T21:00:00Z", endsAt: "2026-11-13T21:30:00Z", durationMs: 1800000, item: { id: 52, parsedTitle: "pilot", metadata: { title: "Pilot" }, seasonNumber: 1, episodeNumber: 2 }, show: { id: 50, parsedTitle: "moon pie", metadata: { title: "Moon Pie" } } }
    onAir = { status: "on_air", now: episode, next: stationMovie("Salt and Ember", "2026-11-13T21:30:00Z", "2026-11-13T23:10:00Z") }
    onAir.next.editionName = "Director's Cut"
    assertEqual(stationLines("tv", onAir), ["On now: Moon Pie · S1 E2", "Next: Salt and Ember · Director's Cut at 4:30 PM"], "a movie by its title and edition")
    assertEqual(stationLines("tv", { status: "between_programs", next: episode }), ["Up next at 4:00 PM: Moon Pie · S1 E2"])
end sub

sub testClockIsTheDevicesLocalTimeOfThatInstant()
    assertEqual(stationClock("2026-07-03T20:00:00Z"), "4:00 PM", "daylight time")
    assertEqual(stationClock("2026-11-14T05:00:00Z"), "12:00 AM")
    assertEqual(stationClock("2026-11-14T17:05:00Z"), "12:05 PM")
    assertEqual(stationClock("2026-11-14T15:30:00.000Z"), "10:30 AM", "fractional seconds")
end sub

sub testProgramTitleIsThePlaylistRowsTitle()
    movie = stationMovie("Glass Orchard", "2026-11-13T19:00:00Z", "2026-11-13T21:00:00Z")
    movie.editionName = "Extended"
    assertEqual(stationLines("movies", { status: "on_air", now: movie }), ["On now: Glass Orchard · Extended"])
end sub

sub testArtIsWhatIsOnElseWhatIsNextElseNone()
    now = stationMovie("The Lantern Keeper", "2026-11-13T19:00:00Z", "2026-11-13T20:52:00Z")
    upcoming = { itemId: 52, editionId: 52, kind: "episode", startsAt: "2026-11-13T21:00:00Z", endsAt: "2026-11-13T21:30:00Z", durationMs: 1500000, item: { id: 52, parsedTitle: "Pilot", posterUrl: "/api/v2/artwork/w500/e.jpg" } }
    assertEqual(stationArt({ status: "on_air", now: now, next: upcoming }), { id: 41, path: "/api/v2/artwork/w1280/m.jpg" })
    assertEqual(stationArt({ status: "between_programs", next: upcoming }), { id: 52, path: "/api/v2/artwork/w500/e.jpg" })
    assertEqual(stationArt({ status: "on_air", now: stationSong("Paper Lanterns", "2026-11-13T21:00:00Z") }), { id: 12, path: "/api/v2/artwork/caa/a.jpg" }, "a song's album")
    assertEqual(stationArt({ status: "off_schedule" }), invalid)
end sub

sub testProgramWithoutArtIsThePlainTile()
    now = stationMovie("The Lantern Keeper", "2026-11-13T19:00:00Z", "2026-11-13T20:52:00Z")
    now.item.Delete("backdropUrl")
    assertEqual(stationArt({ status: "on_air", now: now }), invalid)
    song = stationSong("Paper Lanterns", "2026-11-13T21:00:00Z")
    song.song.Delete("posterUrl")
    assertEqual(stationArt({ status: "on_air", now: song }), invalid, "a song's album")
end sub

sub testTunedInPlaysUntilTheProgramEnds()
    now = stationSeconds("2026-11-13T20:00:00Z")
    onAir = { status: "on_air", positionMs: 3600000, now: stationMovie("The Lantern Keeper", "2026-11-13T19:00:00Z", "2026-11-13T20:52:00Z"), next: stationMovie("Salt and Ember", "2026-11-13T21:00:00Z", "2026-11-13T22:40:00Z") }
    p = stationNext("movies", { stream: { sessionId: 3, positionMs: 3600000 }, onAir: onAir }, now)
    assertEqual(p, { mode: "on_air", askIn: 52 * 60, lines: ["On now: The Lantern Keeper", "Next: Salt and Ember at 4:00 PM"] })
end sub

sub testBetweenProgramsAsksAgainAtResumesAt()
    now = stationSeconds("2026-11-13T20:52:00Z")
    onAir = { status: "between_programs", next: stationMovie("Salt and Ember", "2026-11-13T21:00:00Z", "2026-11-13T22:40:00Z") }
    p = stationNext("movies", { onAir: onAir, resumesAt: "2026-11-13T21:00:00Z" }, now)
    assertEqual(p, { mode: "between_programs", askIn: 8 * 60, lines: ["Up next at 4:00 PM: Salt and Ember"] })
end sub

sub testOffScheduleAsksAgainAtResumesAt()
    now = stationSeconds("2026-11-15T17:00:00Z")
    onAir = { status: "off_schedule", next: stationMovie("Moon Pie", "2026-11-21T03:00:00Z", "2026-11-21T04:30:00Z") }
    p = stationNext("movies", { onAir: onAir, resumesAt: "2026-11-21T03:00:00Z" }, now)
    assertEqual(p, { mode: "off_schedule", askIn: stationSeconds("2026-11-21T03:00:00Z") - now, lines: ["Back Friday at 10:00 PM"] })
end sub

sub testNothingScheduledNeverAsksAgain()
    p = stationNext("tv", { onAir: { status: "between_programs" } }, stationSeconds("2026-11-15T17:00:00Z"))
    assertEqual(p, { mode: "between_programs", askIn: -1, lines: ["Off the air"] })
end sub

sub testAPassedInstantAsksAgainInASecond()
    now = stationSeconds("2026-11-13T21:00:05Z")
    onAir = { status: "between_programs", next: stationMovie("Salt and Ember", "2026-11-13T21:00:00Z", "2026-11-13T22:40:00Z") }
    assertEqual(stationNext("movies", { onAir: onAir, resumesAt: "2026-11-13T21:00:00Z" }, now).askIn, 1, "a slow device clock never asks in a loop")
    onAir = { status: "on_air", now: stationMovie("The Lantern Keeper", "2026-11-13T19:00:00Z", "2026-11-13T20:52:00Z") }
    assertEqual(stationNext("movies", { stream: {}, onAir: onAir }, now).askIn, 1)
end sub

sub testATuneInTheServerCouldNotAnswerIsAskedAgainSoon()
    assertEqual(stationRetryIn(apiResult(502, "<html>502 Bad Gateway</html>")), 5, "a failing server")
    assertEqual(stationRetryIn(apiResult(-28, "")), 5, "out of reach")
    assertEqual(stationRetryIn(apiResult(404, "{""code"": ""not_found"", ""message"": ""no""}")), -1, "a station gone")
    assertEqual(stationRetryIn(apiResult(403, "{""code"": ""forbidden"", ""message"": ""no""}")), -1, "refused")
end sub

sub testEachRetryInARowWaitsTwiceAsLongUpToAMinute()
    r = apiResult(-28, "")
    waits = []
    for retries = 0 to 5
        waits.Push(stationRetryIn(r, retries))
    end for
    assertEqual(waits, [5, 10, 20, 40, 60, 60])
    assertEqual(stationRetryIn(apiResult(404, "{""code"": ""not_found"", ""message"": ""no""}"), 3), -1, "a refusal stands")
    assertEqual(stationTuneStep("movies", r, 0, 2).askIn, 20, "the step waits as long")
end sub

sub testATuneInStepPlaysWaitsRetriesOrFails()
    now = stationSeconds("2026-11-13T20:52:00Z")
    onAir = { status: "between_programs", next: stationMovie("Salt and Ember", "2026-11-13T21:00:00Z", "2026-11-13T22:40:00Z") }
    r = apiResult(200, FormatJson({ onAir: onAir, resumesAt: "2026-11-13T21:00:00Z" }))
    assertEqual(stationTuneStep("movies", r, now), stationNext("movies", r.data, now), "an answer is its plan")
    assertEqual(stationTuneStep("movies", apiResult(-28, ""), now), { mode: "retry", askIn: 5, lines: ["Can't reach the server."] }, "out of reach")
    assertEqual(stationTuneStep("movies", apiResult(404, "{""code"": ""not_found"", ""message"": ""no""}"), now), { mode: "failed", askIn: -1, lines: ["no"] }, "a refusal stands")
end sub

sub testTransportKeysDoNothingOnAStation()
    for each key in ["play", "rewind", "fastforward", "replay"]
        assertTrue(stationIgnores(key), key)
    end for
    for each key in ["OK", "back", "left", "right", "up", "down", "options"]
        assertTrue(not stationIgnores(key), key)
    end for
end sub

sub testMusicUpNextIsEveryProgramAfterNowInOrder()
    first = stationSong("Slow Tide", "2026-11-13T21:03:38Z")
    second = stationSong("Tin Roof Weather", "2026-11-13T21:07:19Z")
    second.song.id = 78
    onAir = { status: "on_air", now: stationSong("Paper Lanterns", "2026-11-13T21:00:00Z"), next: first, upNext: [first, second] }
    assertEqual(stationUpNext(onAir), [first.song, second.song])
    assertEqual(stationUpNext({ status: "off_schedule", upNext: [] }), [], "nothing scheduled")
end sub

sub testHomesOnNowTileNamesTheStationWithItsKind()
    assertEqual(stationOnNowName({ kind: "movies", name: "Marvel" }), "Movies: Marvel")
    assertEqual(stationOnNowName({ kind: "tv", name: "Cartoons" }), "TV: Cartoons")
    assertEqual(stationOnNowName({ kind: "music", name: "Kitchen Radio" }), "Music: Kitchen Radio")
end sub

sub testHomesOnNowBarIsTheLivePositionOverTheProgramsLength()
    now = stationMovie("The Lantern Keeper", "2026-11-13T19:00:00Z", "2026-11-13T20:52:00Z")
    now.durationMs = 6000000
    assertEqual(stationOnNowProgress({ status: "on_air", positionMs: 1500000, now: now }), 0.25)
    assertEqual(stationOnNowProgress({ status: "on_air", positionMs: 9000000, now: now }), 1.0, "never past the end")
    assertEqual(stationOnNowProgress({ status: "on_air", now: now }), invalid, "no position")
    assertEqual(stationOnNowProgress({ status: "between_programs", next: now }), invalid, "no program on")
    now.durationMs = 0
    assertEqual(stationOnNowProgress({ status: "on_air", positionMs: 0, now: now }), invalid, "no length")
end sub

sub testOnNowNamesAYouTubeStationAndAnUnknownKindByNameAlone()
    assertEqual(stationOnNowName({ kind: "youtube", name: "Woodworking" }), "YouTube: Woodworking")
    assertEqual(stationOnNowName({ kind: "podcasts", name: "Talk" }), "Talk", "a kind a later server adds")
end sub
