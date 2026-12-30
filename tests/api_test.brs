sub testOperationsNameMethodAndPath()
    ops = apiOperations()
    for each name in ops
        op = ops[name]
        assertEqual(op.Count(), 2, name)
        assertTrue(Left(op[1], 1) = "/", name + " path")
    end for
end sub

sub testServerBaseAddsSchemeAndDefaultPort()
    assertEqual(apiServerBase("192.168.1.20"), "http://192.168.1.20:8477")
    assertEqual(apiServerBase(" 192.168.1.20:9000 "), "http://192.168.1.20:9000")
    assertEqual(apiServerBase("https://rabbit.example.com/"), "https://rabbit.example.com")
    assertEqual(apiServerBase("http://rabbit.example.com:8080"), "http://rabbit.example.com:8080")
    assertEqual(apiServerBase("  "), "")
end sub

sub testOnlyReadingLoadsMayBeCancelled()
    assertTrue(apiLoadReads("details"), "details")
    assertTrue(not apiLoadReads("markAll"), "markAll writes")
    assertTrue(not apiLoadReads("update"), "update writes")
    assertTrue(not apiLoadReads("play"), "play starts a session")
    assertTrue(not apiLoadReads("bif"), "bif writes its file")
    assertTrue(not apiLoadReads("dropBif"), "dropBif deletes the frames, which a drop must not cut short")
    assertTrue(not apiLoadReads("checked"), "checked may sign in")
    assertTrue(not apiLoadReads("cacheClear"), "cacheClear deletes the kept files, past the view that asked")
end sub

sub testASupersededReadLoadOrHeldPollStops()
    assertTrue(apiStopsDropped({ load: "details", args: {} }), "a read load")
    assertTrue(not apiStopsDropped({ load: "markAll", args: {} }), "a write runs to its end")
    assertTrue(apiStopsDropped({ op: "getWatchTogether", params: {}, query: { afterVersion: 3 } }), "a held poll would wait out its hold")
    assertTrue(not apiStopsDropped({ op: "setWatchTogetherState", params: {}, query: {} }), "a write call runs to its end")
    assertTrue(not apiStopsDropped({ op: "getItem", params: {}, query: {} }), "another call finishes and is let go")
end sub

sub testOnlyAReadLoadOrAGetReads()
    assertTrue(apiReads({ load: "details", args: {} }))
    assertTrue(apiReads({ op: "getItem", params: {}, query: {} }))
    assertTrue(not apiReads({ load: "markAll", args: {} }), "a load that writes")
    assertTrue(not apiReads({ load: "station", args: {} }), "a load that starts a session")
    assertTrue(not apiReads({ op: "setProfilePreferences", params: {}, query: {} }), "a write")
    assertTrue(not apiReads({ op: "noSuchOperation", params: {}, query: {} }))
end sub

sub testOnlyAReadAViewDrawsAnswersAgain()
    assertTrue(apiAnswersAgain({ load: "grid", args: {}, again: true }), "a read load drawn")
    assertTrue(apiAnswersAgain({ op: "listPlaylists", params: {}, query: {}, again: true }), "a GET drawn")
    assertTrue(not apiAnswersAgain({ load: "grid", args: {} }), "a read whose handler acts")
    assertTrue(not apiAnswersAgain({ op: "listPlaylists", params: {}, query: {} }))
    assertTrue(not apiAnswersAgain({ load: "markAll", args: {}, again: true }), "a load that writes")
    assertTrue(not apiAnswersAgain({ load: "play", args: {}, again: true }), "a load that starts a session")
    assertTrue(not apiAnswersAgain({ op: "putWatchState", params: {}, query: {}, again: true }), "a write")
    assertTrue(not apiAnswersAgain({ op: "noSuchOperation", params: {}, query: {}, again: true }))
end sub

sub testOnlyPlaybackLoadsStartASession()
    for each name in ["play", "song", "station"]
        assertTrue(apiLoadStartsSession(name), name)
    end for
    for each name in ["markAll", "update", "bif", "details"]
        assertTrue(not apiLoadStartsSession(name), name)
    end for
end sub

sub testADroppedLoadNamesTheSessionItOpened()
    ok = { ok: true, data: { sessionId: "s1" } }
    assertEqual(apiStartedSession("song", ok), "s1", "a song's stream")
    assertEqual(apiStartedSession("play", { ok: true, data: { stream: { sessionId: "s2" } } }), "s2", "play")
    assertEqual(apiStartedSession("station", { ok: true, data: { stream: { sessionId: "s3" }, onAir: {} } }), "s3", "on air")
    assertEqual(apiStartedSession("station", { ok: true, data: { onAir: {}, resumesAt: "x" } }), invalid, "off air")
    assertEqual(apiStartedSession("song", { ok: false, data: invalid }), invalid, "failed")
    assertEqual(apiStartedSession("details", ok), invalid, "a read")
end sub

sub testPlainHttpOnlyReachesTheLocalNetwork()
    assertTrue(apiSecure("https://media.example.com"), "https anywhere")
    assertTrue(apiSecure("http://192.168.1.20:8477"), "private")
    assertTrue(apiSecure("http://10.0.0.1:8477"), "private 10/8")
    assertTrue(apiSecure("http://172.31.0.5:8477"), "private 172.16/12")
    assertTrue(apiSecure("http://169.254.3.4:8477"), "link-local")
    assertTrue(apiSecure("http://127.0.0.1:8477"), "loopback")
    assertTrue(apiSecure("http://localhost:8477"), "localhost")
    assertTrue(apiSecure("http://Den-Mac.local:8477"), "mDNS")
    assertTrue(apiSecure("http://[::1]:8477"), "IPv6 loopback")
    assertTrue(apiSecure("http://[fd12:3456::1]:8477"), "IPv6 unique local")
    assertTrue(apiSecure("http://[fe80::1]:8477"), "IPv6 link-local")
    assertTrue(not apiSecure("http://media.example.com:8477"), "public name")
    assertTrue(not apiSecure("http://8.8.8.8:8477"), "public address")
    assertTrue(not apiSecure("http://172.32.0.5:8477"), "outside 172.16/12")
    assertTrue(not apiSecure("http://10.0.0.1.example.com:8477"), "a name that starts like an address")
    assertTrue(not apiSecure("http://192.168.1.300:8477"), "not an address")
    assertTrue(not apiSecure("http://media.example.com/x.local"), "a path is not the host")
    assertTrue(not apiSecure("http://192.168.1.20@media.example.com"), "user info is not the host")
    assertTrue(not apiSecure("http://[2001:db8::1]:8477"), "public IPv6")
    assertTrue(not apiSecure("http://[fd12::1"), "unclosed IPv6")
    assertTrue(not apiSecure(""), "no server")
end sub

sub testALocalAddressIsLocalOverEitherScheme()
    assertTrue(apiLocal("https://192.168.1.20:8477"), "https at home")
    assertTrue(apiLocal("http://Den-Mac.local:8477"), "mDNS")
    assertTrue(not apiLocal("https://media.example.com"), "a public name")
end sub

sub testClientHeadersNameTheAppVersionTheModelAndTheClient()
    app = {
        GetVersion: function() as string
            return "1.4.312"
        end function
    }
    device = {
        GetModelDisplayName: function() as string
            return "Roku Ultra"
        end function
    }
    h = apiClientHeaders(app, device)
    assertEqual([h.Keys().Count(), h["X-Client-Version"], h["X-Device-Model"], h["X-Client-Name"], h["X-Client-Api-Version"]], [4, "1.4.312", "Roku Ultra", "roku", queueApiVersion()])
end sub

sub testRequestSubstitutesPathParams()
    r = apiRequest("getWatchState", { profileId: 3, itemId: 41 })
    assertEqual(r.method, "GET")
    assertEqual(r.path, "/api/v2/profiles/3/watch-state/41")
    assertEqual(r.body, "")
end sub

sub testRequestQueryIsSortedAndEncoded()
    r = apiRequest("listItems", {}, { q: "Dune: Part Two", limit: 50, kind: "movie" })
    assertEqual(r.path, "/api/v2/items?kind=movie&limit=50&q=Dune%3A%20Part%20Two")
end sub

sub testAnArrayQueryValueIsARepeatedParameter()
    r = apiRequest("listEvents", {}, { kinds: ["library", "household"], after: "3.2" })
    assertEqual(r.path, "/api/v2/events?after=3.2&kinds=library&kinds=household")
end sub

sub testHideKidsContentSavesOnTheProfilePreferences()
    r = apiRequest("setProfilePreferences", { profileId: 3 }, {}, { hideKidsContent: true })
    assertEqual(r.method, "PUT")
    assertEqual(r.path, "/api/v2/profiles/3/preferences")
    assertEqual(r.body, "{" + Chr(34) + "hideKidsContent" + Chr(34) + ":true}", "spelled as the spec spells it")
end sub

sub testUseGravatarAndColorSaveOnTheProfilePreferences()
    r = apiRequest("setProfilePreferences", { profileId: 3 }, {}, { useGravatar: false, color: "#2E6B5B" })
    assertEqual(r.path, "/api/v2/profiles/3/preferences")
    assertEqual(r.body, "{" + Chr(34) + "color" + Chr(34) + ":" + Chr(34) + "#2E6B5B" + Chr(34) + "," + Chr(34) + "useGravatar" + Chr(34) + ":false}", "spelled as the spec spells it")
end sub

sub testTrackLanguagesAreAGet()
    r = apiRequest("listTrackLanguages")
    assertEqual([r.method, r.path], ["GET", "/api/v2/track-languages"])
end sub

sub testListItemsAsksForKidsContentByTheSpecsName()
    r = apiRequest("listItems", {}, { kind: "movie", kidsContent: true })
    assertEqual(r.path, "/api/v2/items?kidsContent=true&kind=movie")
end sub

sub testRequestPollTokenInQuery()
    r = apiRequest("pollDeviceLink", { linkId: 7 }, { token: "a/b+c" })
    assertEqual(r.path, "/api/v2/device-links/7?token=a%2Fb%2Bc")
end sub

sub testRequestBodyIsJson()
    r = apiRequest("signIn", {}, {}, { email: "a@example.com", password: "pw", deviceName: "Living room", platform: "roku" })
    assertEqual(r.method, "POST")
    assertEqual(r.path, "/api/v2/auth/sign-in")
    assertEqual(ParseJson(r.body), { deviceName: "Living room", email: "a@example.com", password: "pw", platform: "roku" })
end sub

sub testRequestRefusesUnknownOperationAndMissingParam()
    assertEqual(apiRequest("nope"), invalid, "unknown")
    assertEqual(apiRequest("getItem", {}), invalid, "missing itemId")
end sub

sub testResultParsesSuccess()
    r = apiResult(200, "{""id"": 5, ""kind"": ""movie""}")
    assertTrue(r.ok)
    assertEqual(r.data.kind, "movie")
end sub

sub testResultNoContent()
    r = apiResult(204, "")
    assertTrue(r.ok)
    assertEqual(r.data, invalid)
end sub

sub testResultUnreadableSuccessBodyIsAFailure()
    r = apiResult(200, "<html>sign in to this network</html>")
    assertEqual([r.ok, r.status, r.data, r.code, r.message], [false, 200, invalid, "http", "The server's answer could not be read."])
end sub

sub testResultCarriesErrorCode()
    r = apiResult(403, "{""code"": ""pin_locked"", ""message"": ""too many wrong PINs; try again later""}")
    assertTrue(not r.ok)
    assertEqual(r.status, 403)
    assertEqual(r.code, "pin_locked")
end sub

sub testResultUnreadableErrorBody()
    r = apiResult(502, "<html>bad gateway</html>")
    assertTrue(not r.ok)
    assertEqual(r.code, "http")
end sub

sub testResultNetworkFailure()
    r = apiResult(-28, "")
    assertTrue(not r.ok)
    assertEqual(r.code, "network")
end sub

sub testTooManyAttemptsSaysWhenToTryAgain()
    body = "{""code"": ""rate_limited"", ""message"": ""slow down""}"
    r = apiResult(429, body, "125")
    assertEqual([r.ok, r.code, r.message], [false, "rate_limited", "Too many attempts. Try again in 3 minutes."])
    assertEqual(apiResult(429, body, "30").message, "Too many attempts. Try again in 1 minute.")
    assertEqual(apiResult(429, "", "").message, "Too many attempts. Try again in a few minutes.")
end sub

sub testMusicAndYouTubeRequests()
    assertEqual(apiRequest("listPlaylistEntries", { profileId: 3, playlistId: 9 }).path, "/api/v2/profiles/3/playlists/9/entries")
    assertEqual(apiRequest("listPlaylistPlayOrder", { profileId: 3, playlistId: 9 }).path, "/api/v2/profiles/3/playlists/9/play-order")
    assertEqual(apiRequest("listCollections", {}, { limit: 200, offset: 0 }).path, "/api/v2/collections?limit=200&offset=0")
    assertEqual(apiRequest("listCollectionMovies", { collectionId: 4 }).path, "/api/v2/collections/4/movies")
    assertEqual(apiRequest("listYouTubeVideos", {}, { sort: "newest", unwatched: true, limit: 20 }).path, "/api/v2/youtube/videos?limit=20&sort=newest&unwatched=true")
    r = apiRequest("putYouTubeChannelWatchState", { profileId: 3, channelId: 41 }, {}, { watched: true })
    assertEqual([r.method, r.path, r.body], ["PUT", "/api/v2/profiles/3/youtube/channels/41/watch-state", "{""watched"":true}"])
end sub

sub testArtIsTheAddressTheDataCarries()
    item = { id: uid(4), posterUrl: "/api/v2/artwork/w500/abc.jpg", backdropUrl: "/api/v2/artwork/w1280/def.jpg" }
    assertEqual(apiArtPath(item, "backdropUrl"), "/api/v2/artwork/w1280/def.jpg")
    assertEqual(apiArtPath({ personId: uid(9), headshotUrl: "/api/v2/artwork/w185/p.jpg" }, "headshotUrl"), "/api/v2/artwork/w185/p.jpg")
end sub

' Something with no image lacks the field, and its tile keeps the placeholder.
sub testArtWithoutTheFieldIsNone()
    assertEqual(apiArtPath({ id: uid(4) }, "posterUrl"), "")
    assertEqual(apiArtPath(invalid, "posterUrl"), "", "no object at all")
end sub

sub testWatchTogetherStateIsAPutWithItsPosition()
    r = apiRequest("setWatchTogetherState", { watchTogetherId: 7 }, {}, { playing: false, positionMs: 4360000 })
    assertEqual(r.method, "PUT")
    assertEqual(r.path, "/api/v2/watch-together/7/state?waits=true")
    assertEqual(ParseJson(r.body), { playing: false, positionMs: 4360000 })
end sub

sub testPlaybackBodyNamesTheEditionOnlyWhenChosen()
    snap = { decoder: {} }
    plain = apiPlaybackBody({ profileId: 3, itemId: 41 }, snap)
    assertEqual(plain, { itemId: 41, profileId: 3, snapshot: snap }, "no edition, position, track or playlist")
    cut = apiPlaybackBody({ profileId: 3, itemId: 41, editionId: 9, positionMs: 0, audioTrackId: 5, playlistId: 2 }, snap)
    assertEqual(cut, { audioTrackId: 5, editionId: 9, itemId: 41, playlistId: 2, positionMs: 0, profileId: 3, snapshot: snap })
    assertEqual(cut.mediaFileId, invalid, "the server picks the file")
    inList = apiPlaybackBody({ profileId: 3, itemId: 41, playlistId: 2, index: 0 }, snap)
    assertEqual([inList.playlistId, inList.index], [2, 0], "a row of a playlist's play order, 0 included")
    assertEqual(apiPlaybackBody({ profileId: 3, itemId: 41, collectionId: 6 }, snap).collectionId, 6, "a collection's movie")
    assertTrue(Instr(1, FormatJson(cut), """editionId""") > 0, "camel case on the wire")
end sub

sub testTrackBodyKeepsTheAudioTrackTheViewerChose()
    assertEqual(apiTrackBody(uid(5), uid(812)), { audioTrackId: uid(5), subtitleTrackId: uid(812) })
    assertEqual(apiTrackBody(uid(5), "off"), { audioTrackId: uid(5) }, "off names no subtitle track")
    assertEqual(apiTrackBody(invalid, "forced"), {}, "the server's audio track, forced subtitles only")
    assertTrue(Instr(1, FormatJson(apiTrackBody(uid(5), uid(812))), """audioTrackId"":""" + uid(5) + """,""subtitleTrackId"":""" + uid(812) + """") > 0, "camel case on the wire")
end sub

sub testStationRequests()
    assertEqual(apiRequest("listStations", {}, { kind: "movies", limit: 200, offset: 0 }).path, "/api/v2/stations?kind=movies&limit=200&offset=0")
    assertEqual(apiRequest("getStation", { stationId: 4 }).path, "/api/v2/stations/4")
    r = apiRequest("startStationPlayback", { stationId: 4 }, {}, apiStationBody({}, { decoder: {} }))
    assertEqual([r.method, r.path], ["POST", "/api/v2/stations/4/playback"])
end sub

sub testStationBodyIsTheSnapshotAndChosenTracksOnly()
    snap = { decoder: {} }
    assertEqual(apiStationBody({ stationId: 4, profileId: 3, quality: { auto: true } }, snap), { snapshot: snap }, "the server picks the program and position")
    picked = apiStationBody({ stationId: 4, itemId: 41, positionMs: 5, audioTrackId: 7, subtitleTrackId: 8 }, snap)
    assertEqual(picked, { audioTrackId: 7, snapshot: snap, subtitleTrackId: 8 })
end sub

sub testOffAirCarriesWhenTheStationResumes()
    r = apiResult(409, "{""code"": ""off_air"", ""message"": ""nothing is on"", ""resumesAt"": ""2026-11-13T21:00:00Z""}")
    assertEqual([r.ok, r.code, r.data.resumesAt], [false, "off_air", "2026-11-13T21:00:00Z"])
end sub

sub testNextBatchKeepsTheListsQueryFromWhereTheLastStopped()
    q = { genreId: 4, sort: "title" }
    assertEqual(apiNextBatch("listMusicSongs", {}, q, 2000), { offset: 2000, op: "listMusicSongs", params: {}, query: { genreId: 4, sort: "title" } })
    assertEqual(apiNextBatch("listMusicSongs", {}, q, invalid), invalid, "no rows remain")
end sub

sub testBatchIsDueOnlyNearTheEndWithRowsLeftAndNoneLoading()
    rest = apiNextBatch("listYouTubeVideos", {}, {}, 2000)
    assertTrue(apiBatchDue(1850, 2000, rest, false), "within reach of the end")
    assertTrue(not apiBatchDue(1000, 2000, rest, false), "far from the end")
    assertTrue(not apiBatchDue(1999, 2000, rest, true), "a batch in flight")
    assertTrue(not apiBatchDue(1999, 2000, invalid, false), "every row loaded")
end sub

sub testOnlyADeviceLockedReplyGoesToThePicker()
    locked = apiResult(403, "{""code"": ""device_locked"", ""message"": ""pick a profile""}")
    assertTrue(apiLocked(locked), "device_locked")
    assertTrue(not apiLocked(apiResult(403, "{""code"": ""forbidden"", ""message"": ""no""}")), "another 403")
    assertTrue(not apiLocked(apiResult(-28, "")), "the server never reached")
    assertTrue(not apiLocked(apiResult(204, "")), "a success")
    assertEqual(apiRequest("lockDevice"), { body: "", method: "POST", path: "/api/v2/me/lock" })
end sub

sub testTheHandoffCheckWaitsThreeSecondsAndAHeldPollItsHold()
    assertEqual(apiWaitMs("listPlaybackSessions", { itemId: 20 }), 3000, "a late answer plays the title unasked")
    assertEqual(apiWaitMs("listEvents", { after: "c1" }), 35000, "the server holds a poll 25 seconds")
    assertEqual(apiWaitMs("getWatchTogether", { afterVersion: 4 }), 35000, "a Watch together poll is held too")
    assertEqual(apiWaitMs("getItem", {}), 20000)
end sub

' A proxy or auth layer in front of the server may answer 401 with a body of its own.
sub testOnlyTheServersOwnRefusalSignsTheDeviceOut()
    assertTrue(apiSignedOut(apiResult(401, "{""code"": ""unauthorized"", ""message"": ""unknown device""}")), "the server's")
    assertTrue(not apiSignedOut(apiResult(401, "<html>401 Authorization Required</html>")), "a proxy's")
    assertTrue(not apiSignedOut(apiResult(401, "")), "no body")
    assertTrue(not apiSignedOut(apiResult(-28, "")), "the server never reached")
end sub

' A Roku stores a literal's unquoted keys in lower case, as these are written.
sub testRequestSpellsNamesAsTheSpec()
    r = apiRequest("getWatchState", { "profileid": 3, "itemid": 9 })
    assertEqual(r.path, "/api/v2/profiles/3/watch-state/9")
    r = apiRequest("listYouTubeVideos", {}, { "inprogress": true })
    assertEqual(r.path, "/api/v2/youtube/videos?inProgress=true")
    r = apiRequest("startPlayback", {}, {}, { "positionms": 5, snapshot: { decoder: { "videocodecs": [] } }, tracks: [{ "audiotrackid": 1 }] })
    assertTrue(Instr(1, r.body, """positionMs"":5") > 0, r.body)
    assertTrue(Instr(1, r.body, """videoCodecs""") > 0, r.body)
    assertTrue(Instr(1, r.body, """audioTrackId"":1") > 0, r.body)
end sub

sub testDismissDeletesThePositionAndSendsNothingElse()
    r = apiRequest("dismissWatchState", { profileId: uid(1), itemId: uid(2) })
    assertEqual([r.method, r.path, r.body], ["DELETE", "/api/v2/profiles/" + uid(1) + "/watch-state/" + uid(2) + "/position", ""])
end sub

sub testDismissedTitleIsNotInProgressButKeepsItsHistory()
    state = { watched: true, positionMs: 90000, playCount: 2, lastPlayedAt: "2026-11-01T00:00:00Z" }
    assertTrue(libraryInProgress(state), "in progress while there is a position")
    assertTrue(libraryResumes(state, invalid))
    state.positionMs = 0
    assertTrue(not libraryInProgress(state), "dismissed")
    assertTrue(not libraryResumes(state, invalid), "Play, not Resume")
    assertTrue(not libraryInProgress(invalid), "no state")
end sub

sub testSetAudienceIsAPutToTheItemsAudience()
    r = apiRequest("setAudience", { itemId: uid(2) }, {}, { audience: "kids" })
    assertEqual([r.method, r.path], ["PUT", "/api/v2/items/" + uid(2) + "/audience"])
end sub

' What a load answers when asked for what this build cannot do: a load it
' lacks, or a kind a later server added.
sub testAnUnsupportedAskIsAFailureNamingNoServerCode()
    r = apiUnsupported()
    assertEqual([r.ok, r.status, r.data, r.code], [false, 0, invalid, "unsupported"])
    assertTrue(r.message <> "", "says why")
end sub

' Absent is "", so a lookup by an absent field finds nothing on any device.
sub testTextOfAValueIsItsTextAndOfNothingIsEmpty()
    assertEqual(apiText("aac"), "aac")
    assertEqual(apiText(6), "6")
    assertEqual(apiText(invalid), "")
end sub

sub testAnUnreadableAnswerKeepsItsStatus()
    assertEqual(apiUnreadable(200), { ok: false, status: 200, data: invalid, code: "http", message: "The server's answer could not be read." })
    assertEqual(apiResult(201, "<html/>"), apiUnreadable(201))
end sub

sub testJoinPutsAServerPathOnTheBase()
    assertEqual(apiJoin("https://tv.local:8477", "/api/v2/artwork/w342/abc.jpg?v=2"), "https://tv.local:8477/api/v2/artwork/w342/abc.jpg?v=2")
    assertEqual(apiJoin("http://192.168.1.4:8477", "/api/v2/streams/s1/index.m3u8"), "http://192.168.1.4:8477/api/v2/streams/s1/index.m3u8")
end sub

sub testJoinRefusesAnyPathThatCouldNameAnotherHost()
    base = "https://tv.local:8477"
    cases = {
        "none": "",
        "user info": "@evil.com/x",
        "user info later": "/x@evil.com",
        "absolute": "https://evil.com/x",
        "scheme relative": "//evil.com/x",
        "backslash": "/\evil.com/x",
        "no leading slash": "api/v2/artwork/a.jpg",
        "newline": "/api/v2/a.jpg" + Chr(10) + "Host: evil.com",
        "tab": "/api/v2/" + Chr(9) + "a.jpg",
        "delete": "/api/v2/a" + Chr(127) + ".jpg",
        "start of heading": "/api/v2/a" + Chr(1) + ".jpg",
        "unit separator": "/api/v2/a" + Chr(31) + ".jpg",
        "carriage return": "/api/v2/a.jpg" + Chr(13),
        "user info and backslash late": "/api/v2/a.jpg?u=x@y\z",
    }
    for each name in cases
        assertEqual(apiJoin(base, cases[name]), "", name)
    end for
    for each path in ["/api/v2/a b.jpg", "/api/v2/~a.jpg", "/api/v2/" + Chr(233) + ".jpg", "/api/v2/a" + Chr(128) + ".jpg"]
        assertEqual(apiJoin(base, path), base + path, "kept: " + path)
    end for
end sub

sub testOnServerIsTheServerPlusAPathItWouldJoin()
    server = "https://tv.local:8477"
    assertTrue(apiOnServer(server, server + "/api/v2/artwork/w342/abc.jpg"), "its artwork")
    assertTrue(not apiOnServer(server, "https://evil.com/api/v2/artwork/w342/abc.jpg"), "another host")
    assertTrue(not apiOnServer(server, server + "@evil.com/x"), "user info")
    assertTrue(not apiOnServer(server, server + ".evil.com/x"), "a longer host")
    assertTrue(not apiOnServer(server, server), "no path")
    assertTrue(not apiOnServer("", "/x"), "no server")
end sub
