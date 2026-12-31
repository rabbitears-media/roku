' Fixtures follow the EventPage and PlaybackSession schemas; this TV is
' device 4, its player's session 7.
function answer(cursor as string, events as object, resync = false as boolean) as object
    return { ok: true, status: 200, data: { cursor: cursor, resync: resync, events: events } }
end function

function failure(status as integer, code = "" as string) as object
    return { ok: false, status: status, data: invalid, code: code }
end function

function session(id as integer, thisDevice as boolean, positionMs as integer) as object
    return { id: id, itemId: 20, deviceId: 9, deviceName: "Kitchen iPad", platform: "ios", thisDevice: thisDevice, positionMs: positionMs }
end function

sub testAnAnswerMovesTheCursorAndTellsItsEvents()
    took = liveStep({ cursor: "", waitMs: 4000 }, answer("3.0", []))
    assertEqual(took.state, { cursor: "3.0", waitMs: 1000 })
    assertEqual(took.events, invalid, "a first answer or a hold run out tells nothing")
    assertEqual(took.waitMs, 0)
    assertTrue(not took.done)
    took = liveStep(took.state, answer("3.2", [{ kind: "watch_state", itemId: 20 }, { kind: "station", stationId: 4 }]))
    assertEqual(took.state.cursor, "3.2")
    assertEqual(took.events.Count(), 2)
    took = liveStep(took.state, answer("5.0", [], true))
    assertEqual(took.events, [], "a resync tells an empty batch: everything loads again")
end sub

sub testAFailureWaitsLongerEachTimeFromTheSameCursor()
    state = { cursor: "3.2", waitMs: 1000 }
    waits = []
    for i = 1 to 7
        took = liveStep(state, failure(503))
        waits.Push(took.waitMs)
        state = took.state
    end for
    assertEqual(waits, [1000, 2000, 4000, 8000, 16000, 30000, 30000])
    assertEqual(state.cursor, "3.2")
    assertEqual(liveStep(state, failure(-28)).waitMs, 30000, "the server not reached is tried again")
    assertTrue(not liveStep(state, failure(0)).done)
end sub

sub testOnlySignedOutOrLockedStops()
    assertTrue(liveStep({ cursor: "3.2", waitMs: 1000 }, failure(401, "unauthorized")).done, "signed out")
    assertTrue(liveStep({ cursor: "3.2", waitMs: 1000 }, failure(403, "device_locked")).done, "locked")
    assertTrue(not liveStep({ cursor: "3.2", waitMs: 1000 }, failure(401)).done, "a proxy's 401 is tried again")
    for each status in [400, 403, 404, 409, 429]
        took = liveStep({ cursor: "3.2", waitMs: 2000 }, failure(status, "bad_request"))
        assertTrue(not took.done, status.ToStr())
        assertEqual(took.waitMs, 2000, "waits as for any failure")
        assertEqual(took.state, { cursor: "3.2", waitMs: 4000 })
    end for
end sub

sub testAPollAlsoAsksForFinishedScansHouseholdChangesAndContainerProgress()
    assertEqual(liveQuery(""), { kinds: ["library", "household", "progress"] })
    assertEqual(liveQuery("3.2"), { kinds: ["library", "household", "progress"], after: "3.2" })
    assertEqual(apiRequest("listEvents", {}, liveQuery("3.2")).path, "/api/v2/events?after=3.2&kinds=library&kinds=household&kinds=progress")
    assertTrue(not liveMoves([{ kind: "library", libraryId: 2 }]), "a scan reaches the views by libraryVersion")
end sub

sub testABatchReloadsEveryViewOnlyOnAResync()
    assertTrue(liveMoves([]), "a resync")
    assertTrue(not liveMoves([{ kind: "station", stationId: 2 }]), "a station reaches the views by stationVersion")
    assertTrue(not liveMoves([{ kind: "playlist", playlistId: 2 }]), "a playlist reaches the views by playlistVersion")
    assertTrue(not liveMoves([{ kind: "watch_state", itemId: 20 }]), "a watch state reaches the views by its item")
    assertTrue(not liveMoves([{ kind: "progress", playlistId: 5 }]), "a move of a playlist's place reaches the views by its id")
    assertTrue(not liveMoves([{ kind: "playback", change: "ended", sessionId: 8, deviceId: 9, itemId: 20 }]), "another device stopped")
    assertTrue(not liveMoves([{ kind: "playback", change: "started", sessionId: 8, deviceId: 9 }]), "a start moves no watch state")
    assertTrue(not liveMoves([{ kind: "watch_together", change: "opened", watchTogetherId: 5 }]), "details asks for those itself")
    assertTrue(not liveMoves([{ kind: "watch_state", itemId: 20 }, { kind: "station", stationId: 2 }, { kind: "library", libraryId: 2 }]), "each kind reaches the views by its own")
end sub

sub testAWatchChangeNamesTheItemsAndContainersThatMoved()
    assertEqual(liveWatched([]), invalid, "a resync reloads whole")
    assertEqual(liveWatched([{ kind: "station", stationId: 2 }]), invalid)
    assertEqual(liveWatched([{ kind: "watch_state", itemId: uid(20) }, { kind: "watch_state", itemId: uid(21) }]).ids, { "019ac3e0-5b2a-7c3d-8e4f-000000000020": true, "019ac3e0-5b2a-7c3d-8e4f-000000000021": true })
    assertEqual(liveWatched([{ kind: "progress", playlistId: uid(5) }, { kind: "progress", collectionId: uid(6) }]).ids, { "019ac3e0-5b2a-7c3d-8e4f-000000000005": true, "019ac3e0-5b2a-7c3d-8e4f-000000000006": true })
    assertEqual(liveWatched([{ kind: "playback", change: "ended", sessionId: uid(8), deviceId: uid(9), itemId: uid(20) }]).ids, { "019ac3e0-5b2a-7c3d-8e4f-000000000020": true }, "another device stopped")
    assertEqual(liveWatched([{ kind: "playback", change: "moved", sessionId: uid(8), deviceId: uid(9), itemId: uid(20) }]).ids.Count(), 1, "another device moved it")
    assertEqual(liveWatched([{ kind: "playback", change: "started", sessionId: uid(8), deviceId: uid(9), itemId: uid(20) }]), invalid, "a start moves no watch state")
    assertEqual(liveWatched([{ kind: "playback", change: "ended", sessionId: uid(7), deviceId: uid(4), itemId: uid(20) }]).ids, { "019ac3e0-5b2a-7c3d-8e4f-000000000020": true }, "this device's own playback reaches the views behind the player")
    assertEqual(liveWatched([{ kind: "playback", change: "ended", sessionId: uid(8), deviceId: uid(9) }]), invalid, "a stop naming no item has nothing to match")
end sub

sub testBatchesHeldUnderThePlayerKeepEveryWatchChangeAndOneOfEachOtherKind()
    a = [{ kind: "watch_state", itemId: "20" }, { kind: "station", stationId: "2" }]
    b = [{ kind: "playback", change: "ended", itemId: "21" }, { kind: "station", stationId: "3" }, { kind: "household" }]
    held = liveHeld(liveHeld(invalid, a), b)
    assertEqual(liveWatched(held).ids, { "20": true, "21": true }, "each watch change is told at the close")
    assertTrue(liveNames(held, "station") and liveNames(held, "household"), "each other kind once")
    assertTrue(not liveNames(held, "library"), "nothing of a kind no batch named")
    assertTrue(not liveMoves(held), "held changes are no resync")
    assertEqual(held.Count(), 4)
    assertEqual(liveHeld(liveHeld(invalid, a), []), [], "a resync held stays one")
    assertEqual(liveHeld(liveHeld(invalid, []), b), [], "whatever follows it")
end sub

sub testAWriteOfThisDeviceNamesWhatItMoved()
    mark = { op: "putWatchState", params: { profileId: "p", itemId: "20" }, query: {}, body: {} }
    assertEqual(liveWrote(mark, invalid), { kind: "watch", ids: { "20": true } })
    assertEqual(liveWrote({ op: "dismissWatchState", params: { profileId: "p", itemId: "21" } }, invalid).ids, { "21": true })
    assertEqual(liveWrote({ load: "markAll", args: { profileId: "p", itemIds: ["3", "4"], watched: true } }, {}), { kind: "watch", ids: { "3": true, "4": true } }, "a show, season, collection or playlist")
    assertEqual(liveWrote({ op: "putYouTubeChannelWatchState", params: { profileId: "p", channelId: "c" } }, invalid).ids, { c: true })
    assertEqual(liveWrote({ op: "putPlaylistProgress", params: { profileId: "p", playlistId: "5" } }, {}), { kind: "watch", ids: { "5": true } }, "a playlist's place is its watch state")
    assertEqual(liveWrote({ op: "deleteCollectionProgress", params: { profileId: "p", collectionId: "6" } }, invalid), { kind: "watch", ids: { "6": true } })
    assertEqual(liveWrote({ op: "addPlaylistEntry", params: { profileId: "p", playlistId: "7" } }, {}), { kind: "playlist", ids: { "7": true } })
    assertEqual(liveWrote({ op: "addPlaylistEntries", params: { profileId: "p", playlistId: "7" } }, {}), { kind: "playlist", ids: { "7": true } }, "a batch of titles")
    assertEqual(liveWrote({ op: "createPlaylist", params: { profileId: "p" } }, { id: "8" }), { kind: "playlist", ids: { "8": true } })
    assertEqual(liveWrote({ op: "putFavorite", params: { profileId: "p" } }, invalid), { kind: "state", ids: {} }, "a star, or an audience, may show anywhere")
    assertEqual(liveWrote({ load: "update", args: {} }, {}), { kind: "state", ids: {} })
end sub

sub testTheEchoOfAWriteOfThisDeviceIsNotToldAgain()
    wrote = { "20": 100.0, "5": 100.0, "7": 100.0, "9": 60.0 }
    echo = [{ kind: "watch_state", itemId: "20" }, { kind: "progress", playlistId: "5" }, { kind: "playlist", playlistId: "7" }]
    assertEqual(liveUnechoed(echo, wrote, 105.0), invalid, "nothing left is no resync")
    assertEqual(liveUnechoed(echo, wrote, 100.0 + limitSeconds("echo") + 1), echo, "too late to be its echo")
    other = [{ kind: "watch_state", itemId: "21" }, { kind: "watch_state", itemId: "20" }, { kind: "station", stationId: "20" }, { kind: "playback", change: "ended", itemId: "20" }]
    assertEqual(liveUnechoed(other, wrote, 105.0), [other[0], other[2], other[3]], "another title, another kind, and playback stay")
    assertEqual(liveUnechoed([{ kind: "watch_state", itemId: "9" }], wrote, 105.0).Count(), 1, "a write long gone")
    assertEqual(liveUnechoed([], wrote, 105.0), [], "a resync stays one")
end sub

sub testAScreenIsTouchedOnlyByAnItemItShows()
    change = liveWatched([{ kind: "watch_state", itemId: uid(20) }])
    shown = liveIds([{ id: uid(1), item: { id: uid(20), parentId: uid(2) } }, [{ id: uid(3), itemId: uid(4) }]])
    assertTrue(liveTouches(change, shown))
    assertTrue(not liveTouches(change, liveIds([{ id: uid(1) }, [{ id: uid(3), itemId: uid(4), showId: uid(9) }]])), "an item it does not show")
    assertTrue(liveTouches(change, liveIds([{ itemId: uid(20) }])), "an entry names its item")
    assertTrue(liveTouches(change, liveIds([[[{ showId: uid(20) }]]])), "a show's progress")
    assertTrue(not liveTouches(change, liveIds([{ parentId: uid(20), name: uid(20) }])), "a parent or a name is not a title shown")
    assertTrue(not liveTouches(change, liveIds([])), "nothing shown")
    assertTrue(not liveTouches(change, liveIds([invalid, "x", 4])), "scalars are no ids")
end sub

sub testAListReadsAtMostOnceAMinuteAndOnceWhenShownAfterAMissedChange()
    state = liveReadNew()
    got = liveReadStep(state, true, 100.0, false)
    assertTrue(not got.read, "nothing changed")
    state = liveReadNote(state)
    got = liveReadStep(state, true, 100.0, false)
    assertTrue(got.read, "a change reads at once the first time")
    state = got.state
    got = liveReadStep(state, true, 101.0, false)
    assertTrue(not got.read, "nothing changed since")
    state = liveReadNote(state)
    got = liveReadStep(state, true, 130.0, false)
    assertTrue(not got.read, "a change within the minute waits")
    assertEqual(got.wait, 30)
    assertEqual(got.state, state)
    got = liveReadStep(got.state, true, 159.0, false)
    assertTrue(not got.read)
    assertEqual(got.wait, 1)
    got = liveReadStep(got.state, true, 160.0, false)
    assertTrue(got.read, "the wait ends with the minute")
    assertEqual(got.state, { dirty: false, last: 160.0 })
end sub

sub testAHiddenListReadsOnceWhenItIsShown()
    state = liveReadNote(liveReadNote({ dirty: false, last: 100.0 }))
    got = liveReadStep(state, false, 110.0, false)
    assertTrue(not got.read, "hidden")
    assertEqual(got.wait, 0, "a hidden list sets no timer")
    got = liveReadStep(got.state, true, 110.0, true)
    assertTrue(got.read, "shown after a missed change, inside the minute")
    assertTrue(not liveReadStep(got.state, true, 111.0, true).read, "shown again with nothing missed")
end sub

sub testAHouseholdChangeDoesNotReloadTheViews()
    assertTrue(not liveMoves([{ kind: "household" }]), "the app reads /me and acts on a moved flag")
    assertTrue(liveNames([{ kind: "household" }], "household"))
    assertTrue(liveNames([], "household"), "a resync reads /me again")
end sub

sub testOnlyAMovedHideFlagOfTheActiveProfileRebuildsTheTabs()
    bea = { id: "1", kind: "adult", hideKidsContent: false }
    jason = { id: "2", kind: "kid" }
    was = { activeProfileId: "1", profiles: [bea, jason] }
    hid = { activeProfileId: "1", profiles: [{ id: "1", kind: "adult", hideKidsContent: true }, jason] }
    assertTrue(liveHideMoved(was, hid), "hidden elsewhere")
    assertTrue(liveHideMoved(hid, was), "shown elsewhere")
    assertTrue(not liveHideMoved(was, { activeProfileId: "1", profiles: [bea, { id: "2", kind: "kid", name: "Jackson" }] }), "another change in the household")
    other = { activeProfileId: "2", profiles: [{ id: "1", kind: "adult", hideKidsContent: true }, jason] }
    assertTrue(not liveHideMoved(was, other), "another active profile boots, not rebuilds")
    elsewhere = { activeProfileId: "1", profiles: [bea, { id: "3", kind: "adult", hideKidsContent: true }] }
    assertTrue(not liveHideMoved(was, elsewhere), "another adult's flag")
end sub

sub testNamesAKind()
    assertTrue(liveNames([{ kind: "station" }, { kind: "watch_together", change: "opened" }], "watch_together"))
    assertTrue(not liveNames([{ kind: "station" }], "watch_together"))
    assertTrue(liveNames([], "watch_together"), "a resync names every kind")
end sub

sub testThePlayerHearsOnlyOfItsOwnSession()
    moved = { kind: "playback", change: "moved", sessionId: 7, deviceId: 4, itemId: 20 }
    ended = { kind: "playback", change: "ended", sessionId: 7, deviceId: 4, itemId: 20 }
    opened = { kind: "watch_together", change: "opened", watchTogetherId: 5, sessionId: 7 }
    assertTrue(liveMoved([ended, moved], 7))
    assertTrue(not liveMoved([moved], 8))
    assertTrue(not liveMoved([ended, opened, { kind: "station" }], 7))
    assertEqual(liveAsked([moved, opened], 7), 5)
    assertEqual(liveAsked([opened], 8), invalid)
    assertEqual(liveAsked([{ kind: "watch_together", change: "joined", watchTogetherId: 5, sessionId: 7 }], 7), invalid)
end sub

sub testATitlePlayingOnAnotherDeviceIsAskedAbout()
    there = liveElsewhere([session(3, true, 1000), session(9, false, 2472000)])
    assertEqual(there.id, 9)
    assertEqual(liveTitle(there), "Playing on Kitchen iPad at 41:12")
    assertEqual(liveElsewhere([session(3, true, 1000)]), invalid, "this TV's own session is not asked about")
    assertEqual(liveElsewhere([]), invalid)
end sub

sub testMoveHereComesFirstAndEveryProfileIsOfferedWatchTogether()
    assertEqual(liveChoices(), ["Move here", "Watch Together", "Cancel"])
end sub

sub testAListFollowsWatchChangesWhereItsTilesShowWatchState()
    for each view in ["library", "videos", "channels", "playlists", "collections"]
        assertTrue(liveListFollows(view, "title"), view)
    end for
    assertTrue(liveListFollows("songs", "popular"), "plays order Popular")
    assertTrue(not liveListFollows("songs", "title"))
    for each view in ["stations", "albums", "artists"]
        assertTrue(not liveListFollows(view, invalid), view)
    end for
end sub

' A map of each of keys to its value in values, true when none is given.
function keyed(keys as object, values = invalid as dynamic) as object
    out = {}
    for i = 0 to keys.Count() - 1
        out[keys[i]] = true
        if values <> invalid then out[keys[i]] = values[i]
    end for
    return out
end function

sub testAListAddsTheIdsOfTheRowsItAppends()
    shown = liveIds([[{ id: uid(1) }]])
    liveCollect([{ id: uid(2), showId: uid(9) }], shown)
    assertTrue(liveTouches({ ids: keyed([uid(2)]) }, shown), "a row appended")
    assertTrue(liveTouches({ ids: keyed([uid(9)]) }, shown), "its show")
    assertTrue(liveTouches({ ids: keyed([uid(1)]) }, shown), "a row loaded first")
end sub

sub testAChangeToAnUnshownTitleMayBeAnEpisodeOfAShownShow()
    titles = [{ id: uid(1), kind: "movie" }, { id: uid(2), kind: "show" }, { id: uid(3), kind: "show" }]
    shown = liveIds([titles])
    assertEqual(liveDecorTouched({ ids: keyed([uid(1)]) }, shown, titles), keyed([uid(1)]), "a title shown names itself alone")
    assertEqual(liveDecorTouched({ ids: keyed([uid(9)]) }, shown, titles), keyed([uid(2), uid(3)]), "an id not shown names the shows")
    assertEqual(liveDecorTouched({ ids: keyed([uid(1), uid(9)]) }, shown, titles), keyed([uid(1), uid(2), uid(3)]), "a title and an id not shown")
    assertEqual(liveDecorTouched({ ids: keyed([uid(9)]) }, liveIds([[titles[0]]]), [titles[0]]), invalid, "no show, nothing to read")
    assertEqual(liveDecorTouched(invalid, shown, titles), invalid, "no change")
end sub

sub testAWatchChangeReadsAShowOfAnEpisodeItTouched()
    titles = [{ id: uid(2), kind: "show" }, { id: uid(3), kind: "episode", showId: uid(2) }]
    assertEqual(liveDecorAsk(titles, keyed([uid(3)])), { items: [uid(3)], shows: [uid(2)] }, "an episode and its show, both listed")
end sub

sub testAWatchChangeReadsOnlyTheTitlesItTouched()
    titles = [{ id: uid(1), kind: "movie" }, { id: uid(2), kind: "show" }, { id: uid(3), kind: "episode", showId: uid(2) }, { id: uid(4), kind: "episode", showId: uid(8) }]
    assertEqual(liveDecorAsk(titles, keyed([uid(1), uid(7)])), { items: [uid(1)], shows: [] }, "a movie's state; what it does not show, nothing")
    assertEqual(liveDecorAsk(titles, keyed([uid(2)])), { items: [uid(3)], shows: [uid(2)] }, "a show's progress and the state of its episode")
    assertEqual(liveDecorAsk(titles, keyed([uid(8)])), { items: [uid(4)], shows: [] }, "an episode by its show alone")
    many = []
    touched = {}
    for i = 1 to 11
        many.Push({ id: uid(i), kind: "movie" })
        touched[uid(i)] = true
    end for
    assertEqual(liveDecorAsk(many, touched), invalid, "past ten, every state")
    many.Pop()
    assertEqual(liveDecorAsk(many, touched).items.Count(), 10)
end sub

sub testASomeTitlesReadNamesTheRowsToPatch()
    titles = [{ id: uid(1), kind: "movie" }, { id: uid(2), kind: "show" }, { id: uid(3), kind: "episode", showId: uid(2) }, { id: uid(4), kind: "movie" }]
    assertEqual(liveDecorAt(titles, [uid(4), uid(1)], []), [0, 3], "by the titles' order, not the read's")
    assertEqual(liveDecorAt(titles, [uid(3)], [uid(2)]), [1, 2], "a show's progress and its episode's state")
    assertEqual(liveDecorAt(titles, [uid(9)], []), [], "a title not shown")
    assertEqual(liveDecorAt(titles, invalid, invalid), invalid, "a read of every state patches no rows")
end sub

sub testAReadOfSomeStatesReplacesOnlyThose()
    held = keyed([uid(1), uid(2), uid(3)], [{ watched: true }, { watched: false }, { watched: false }])
    merged = liveMerged(held, keyed([uid(2)], [{ watched: true }]), [uid(2), uid(3)])
    assertEqual(merged, keyed([uid(1), uid(2)], [{ watched: true }, { watched: true }]), "one read, one with none now")
    every = keyed([uid(5)], [{ watched: true }])
    assertEqual(liveMerged(merged, every, invalid), every, "a read of every state is all there is")
end sub
