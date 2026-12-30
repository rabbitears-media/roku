function entry(op as string, params as object, query as object, body as dynamic, seq as integer) as object
    return queueEntry({ op: op, params: params, query: query, body: body, acting: uid(1) }, uid(100 + seq), seq, "2026-12-01T12:00:0" + seq.ToStr() + "Z")
end function

sub testTheWritesTvOSQueuesAreTheOnesQueued()
    for each op in ["putFavorite", "deleteFavorite", "putWatchState", "dismissWatchState", "putWatchStates", "putYouTubeChannelWatchState", "setProfilePreferences"]
        assertTrue(queueOps().DoesExist(op), op)
    end for
    for each op in ["signOut", "endPlayback", "reportPlaybackPosition", "reportClientErrors", "replaySyncActions", "listFavorites"]
        assertTrue(not queueOps().DoesExist(op), op)
    end for
end sub

sub testAnActionReplaysTheCallAtTheInstantItWasMade()
    a = queueSyncAction(entry("putFavorite", { profileId: uid(1), itemId: uid(2), kind: "song" }, {}, invalid, 3))
    assertEqual(a, { id: uid(103), seq: 3, operationId: "putFavorite", method: "PUT", path: "/profiles/" + uid(1) + "/favorites/" + uid(2) + "?at=2026-12-01T12%3A00%3A03Z", actingProfileId: uid(1), at: "2026-12-01T12:00:03Z", touched: [] }, "no body, and the local kind left out")
    a = queueSyncAction(entry("putWatchState", { profileId: uid(1), itemId: uid(2) }, {}, { watched: true, positionMs: 0 }, 4))
    assertEqual([a.method, a.path, a.body], ["PUT", "/profiles/" + uid(1) + "/watch-state/" + uid(2), { watched: true, positionMs: 0, at: "2026-12-01T12:00:04Z" }])
    a = queueSyncAction(entry("dismissWatchState", { profileId: uid(1), itemId: uid(2) }, {}, invalid, 5))
    assertEqual([a.method, a.path], ["DELETE", "/profiles/" + uid(1) + "/watch-state/" + uid(2) + "/position?at=2026-12-01T12%3A00%3A05Z"])
    a = queueSyncAction(entry("putYouTubeChannelWatchState", { profileId: uid(1), channelId: uid(3) }, {}, { watched: false }, 6))
    assertEqual(a.body, { watched: false, at: "2026-12-01T12:00:06Z" })
    a = queueSyncAction(entry("putWatchStates", { profileId: uid(1) }, {}, { itemIds: [uid(2)], watched: true }, 7))
    assertEqual(a.body.at, "2026-12-01T12:00:07Z")
end sub

sub testPreferencesActAsTheActiveProfileAndTakeNoAt()
    e = queueEntry({ op: "setProfilePreferences", params: { profileId: uid(9) }, query: {}, body: { autoplay: false }, acting: uid(1) }, uid(101), 1, "2026-12-01T12:00:00Z")
    a = queueSyncAction(e)
    assertEqual([a.path, a.body, a.actingProfileId], ["/profiles/" + uid(9) + "/preferences", { autoplay: false }, uid(1)], "an adult's change to a kid's")
end sub

sub testABatchSendsTheOldestFirstUpToItsLimit()
    entries = []
    for i = 1 to 3
        entries.Push(entry("putFavorite", { profileId: uid(1), itemId: uid(i) }, {}, invalid, i))
    end for
    b = queueBatch(entries, 2)
    assertEqual(b.apiVersion, queueReplayVersion(), "the oldest server that replays it, not the spec's")
    assertEqual([b.actions.Count(), b.actions[0].seq, b.actions[1].seq], [2, 1, 2])
    assertEqual(queueBatch(entries, 100).actions.Count(), 3)
end sub

function sent(n as integer) as object
    out = []
    for i = 1 to n
        out.Push(queueSyncAction(entry("putFavorite", { profileId: uid(1), itemId: uid(i) }, {}, invalid, i)))
    end for
    return out
end function

function ok(results as object) as object
    return { ok: true, status: 200, data: { results: results }, code: "", message: "" }
end function

sub testEveryActionAnsweredLeavesTheQueue()
    out = queueAnswer(sent(2), ok([{ id: uid(101), result: "accepted" }, { id: UCase(uid(102)), result: "accepted" }]))
    assertEqual(out, { remove: [uid(101), uid(102)], tell: [], stop: "" }, "ids match whatever their case")
end sub

sub testARejectionLeavesTheQueueAndIsTold()
    out = queueAnswer(sent(2), ok([{ id: uid(101), result: "rejected", code: "forbidden" }, { id: uid(102), result: "accepted" }]))
    assertEqual(out, { remove: [uid(101), uid(102)], tell: [{ op: "putFavorite", code: "forbidden" }], stop: "" }, "never sent again")
end sub

sub testABatchTheServerStoppedKeepsTheRestInOrder()
    out = queueAnswer(sent(3), ok([{ id: uid(101), result: "accepted" }]))
    assertEqual(out, { remove: [uid(101)], tell: [], stop: "offline" }, "a 5xx stops it at the second")
end sub

sub testAResultThisBuildDoesNotKnowKeepsItAndTheRestInOrder()
    out = queueAnswer(sent(3), ok([{ id: uid(101), result: "accepted" }, { id: uid(102), result: "deferred" }, { id: uid(103), result: "accepted" }]))
    assertEqual(out, { remove: [uid(101)], tell: [], stop: "offline" })
end sub

sub testAnUnsupportedVersionKeepsEverything()
    out = queueAnswer(sent(2), ok([{ id: uid(101), result: "rejected", code: "unsupported_version" }, { id: uid(102), result: "rejected", code: "unsupported_version" }]))
    assertEqual(out, { remove: [], tell: [], stop: "unsupported" })
end sub

sub testAnUnsupportedVersionSaysWhichSideToUpdate()
    server = "Update the Rabbit Ears server to keep this device in sync. The server runs Rabbit Ears "
    app = "Update this app to keep this device in sync."
    built = "; this app was built for " + queueApiVersion() + "."
    assertEqual(queueUnsupportedNotice("0.53.0", "0.52.4"), server + "0.52.4; this app needs 0.53.0 or later.", "a server older than the build")
    assertEqual(queueUnsupportedNotice("0.53.0", "0.9.0"), server + "0.9.0; this app needs 0.53.0 or later.", "by number, not by text")
    assertEqual(queueUnsupportedNotice("1.0.0", "0.99.9"), server + "0.99.9; this app needs 1.0.0 or later.")
    assertEqual(queueUnsupportedNotice("0.53.0", "0.53.0"), app + " The server runs Rabbit Ears 0.53.0" + built, "the server no longer replays this build")
    assertEqual(queueUnsupportedNotice("0.53.0", "0.70.0"), app + " The server runs Rabbit Ears 0.70.0" + built)
    assertEqual(queueUnsupportedNotice("0.53.0", ""), app, "a server that did not say")
end sub

sub testAServerOlderThanTheReplayVersionIsToldToUpdate()
    assertEqual(queueUnsupportedNotice(queueReplayVersion(), "0.0.1"), "Update the Rabbit Ears server to keep this device in sync. The server runs Rabbit Ears 0.0.1; this app needs " + queueReplayVersion() + " or later.")
end sub

sub testABatchRefusedWholeGoesAgainOneByOne()
    refused = { ok: false, status: 400, data: invalid, code: "bad_request", message: "" }
    assertEqual(queueAnswer(sent(2), refused), { remove: [], tell: [], stop: "single" })
    assertEqual(queueAnswer(sent(1), refused), { remove: [uid(101)], tell: [{ op: "putFavorite", code: "bad_request" }], stop: "" }, "one refused alone is dropped")
    tooBig = { ok: false, status: 413, data: invalid, code: "http", message: "" }
    assertEqual(queueAnswer(sent(2), tooBig).stop, "single")
end sub

sub testUnansweredBatchesWait()
    assertEqual(queueAnswer(sent(2), { ok: false, status: 0, data: invalid, code: "network", message: "" }), { remove: [], tell: [], stop: "offline" })
    assertEqual(queueAnswer(sent(2), { ok: false, status: 503, data: invalid, code: "http", message: "" }).stop, "offline")
    assertEqual(queueAnswer(sent(2), { ok: false, status: 401, data: invalid, code: "unauthorized", message: "" }), { remove: [], tell: [], stop: "refused" }, "the device is signed out, not the change")
    assertEqual(queueAnswer(sent(2), { ok: true, status: 200, data: invalid, code: "", message: "" }).stop, "offline", "an answer without results")
end sub

sub testARejectionSaysWhatCouldNotBeSaved()
    assertEqual(queueNotice("putFavorite"), "Couldn't save a favorite.")
    assertEqual(queueNotice("deleteFavorite"), "Couldn't save a favorite.")
    assertEqual(queueNotice("putWatchState"), "Couldn't save watch progress.")
    assertEqual(queueNotice("dismissWatchState"), "Couldn't save watch progress.")
    assertEqual(queueNotice("putYouTubeChannelWatchState"), "Couldn't save watch progress.")
    assertEqual(queueNotice("setProfilePreferences"), "Couldn't save profile settings.")
    assertEqual(queueNotice("somethingElse"), "Couldn't save a change.")
    for each op in queueOps()
        assertTrue(queueNotice(op) <> "Couldn't save a change.", op + " names what it changes")
    end for
    assertTrue(queueClientBug("not_replayable") and queueClientBug("bad_request"), "reported as the app's own bug")
    assertTrue(not queueClientBug("forbidden") and not queueClientBug("not_found"))
end sub

sub testTheQueueKeepsAcrossALaunch()
    state = { server: "https://ears.example", seq: 2, entries: [entry("putFavorite", { profileId: uid(1), itemId: uid(2), kind: "song" }, {}, invalid, 2)] }
    back = queueLoad(queueSaved(state))
    assertEqual(back, { server: "https://ears.example", seq: 2, entries: state.entries, lost: false })
    assertEqual(queueLoad(""), { server: "", seq: 0, entries: [], lost: false }, "none kept")
    assertEqual(queueLoad("{not json"), { server: "", seq: 0, entries: [], lost: true }, "unreadable")
end sub

sub testTheQueueIsBoundedByWhatTheRegistryKeeps()
    state = { server: "https://ears.example", seq: 0, entries: [] }
    n = 0
    while queueFits(state)
        n = n + 1
        state.seq = n
        state.entries.Push(entry("putWatchState", { profileId: uid(1), itemId: uid(n) }, {}, { watched: true, positionMs: 0 }, n))
    end while
    assertTrue(Len(queueSaved(state)) > queueBytes(), "the one past the bound")
    state.entries.Pop()
    assertTrue(Len(queueSaved(state)) <= queueBytes())
    assertTrue(n > 20, "room for a good many changes: " + n.ToStr())
end sub

function page(items as object, more = false as boolean) as object
    p = { items: items }
    if more then p.nextOffset = 200
    return { ok: true, status: 200, data: p, code: "", message: "" }
end function

function itemIds(items as object) as object
    out = []
    for each i in items
        out.Push(i.itemId)
    end for
    return out
end function

sub testPendingFavoritesShowInTheProfilesList()
    entries = [entry("putFavorite", { profileId: uid(1), itemId: uid(5), kind: "song" }, {}, invalid, 1), entry("deleteFavorite", { profileId: uid(1), itemId: uid(6), kind: "song" }, {}, invalid, 2)]
    entries.Push(entry("putFavorite", { profileId: uid(2), itemId: uid(7), kind: "song" }, {}, invalid, 3))
    r = queueOverlay("listFavorites", { profileId: uid(1) }, { kind: "song" }, page([{ itemId: uid(6), kind: "song" }]), entries, uid(1))
    assertEqual(itemIds(r.data.items), [uid(5)], "added, removed, and another profile's left alone")
    assertEqual(r.data.items[0].kind, "song")
    r = queueOverlay("listFavorites", { profileId: uid(1) }, { kind: "album" }, page([]), entries, uid(1))
    assertEqual(r.data.items, [], "another kind's list")
    r = queueOverlay("listFavorites", { profileId: uid(1) }, { kind: "song" }, page([{ itemId: uid(6) }], true), entries, uid(1))
    assertEqual(r.data.items, [], "removed from any page, added only to the last")
    later = [entries[0], entry("deleteFavorite", { profileId: uid(1), itemId: uid(5), kind: "song" }, {}, invalid, 4)]
    assertEqual(queueOverlay("listFavorites", { profileId: uid(1) }, {}, page([]), later, uid(1)).data.items, [], "the later change wins")
end sub

sub testPendingFavoritesShowInOnesAskedForAlone()
    notFound = { ok: false, status: 404, data: invalid, code: "not_found", message: "" }
    found = { ok: true, status: 200, data: { itemId: uid(6), kind: "song" }, code: "", message: "" }
    entries = [entry("putFavorite", { profileId: uid(1), itemId: uid(5), kind: "song" }, {}, invalid, 1), entry("deleteFavorite", { profileId: uid(1), itemId: uid(6), kind: "song" }, {}, invalid, 2)]
    r = queueOverlay("getFavorite", { profileId: uid(1), itemId: uid(5) }, {}, notFound, entries, uid(1))
    assertEqual([r.ok, r.data.itemId, r.data.kind], [true, uid(5), "song"], "added")
    assertEqual(queueOverlay("getFavorite", { profileId: uid(1), itemId: uid(6) }, {}, found, entries, uid(1)).ok, false, "removed")
    assertEqual(queueOverlay("getFavorite", { profileId: uid(2), itemId: uid(5) }, {}, notFound, entries, uid(1)), notFound, "another profile's")
    assertEqual(queueOverlay("getFavorite", { profileId: uid(1), itemId: uid(7) }, {}, notFound, entries, uid(1)), notFound, "another item")
    later = [entries[0], entry("deleteFavorite", { profileId: uid(1), itemId: uid(5), kind: "song" }, {}, invalid, 3)]
    assertEqual(queueOverlay("getFavorite", { profileId: uid(1), itemId: uid(5) }, {}, notFound, later, uid(1)).ok, false, "the later change wins")
    unreached = { ok: false, status: -28, data: invalid, code: "network", message: "" }
    assertEqual(queueOverlay("getFavorite", { profileId: uid(1), itemId: uid(5) }, {}, unreached, entries, uid(1)).ok, true, "shown while the server is out of reach")
end sub

sub testPendingMarksShowInWatchStates()
    entries = [entry("putWatchState", { profileId: uid(1), itemId: uid(5) }, {}, { watched: true, positionMs: 0 }, 1)]
    entries.Push(entry("dismissWatchState", { profileId: uid(1), itemId: uid(6) }, {}, invalid, 2))
    entries.Push(entry("putWatchStates", { profileId: uid(1) }, {}, { itemIds: [uid(7)], watched: false }, 3))
    states = [{ itemId: uid(5), watched: false, positionMs: 600 }, { itemId: uid(6), watched: false, positionMs: 900 }, { itemId: uid(7), watched: true, positionMs: 0 }]
    r = queueOverlay("listWatchStates", { profileId: uid(1) }, {}, page(states), entries, uid(1))
    assertEqual([r.data.items[0].watched, r.data.items[0].positionMs], [true, 0])
    assertEqual([r.data.items[1].watched, r.data.items[1].positionMs], [false, 0], "dismissed")
    assertEqual(r.data.items[2].watched, false, "marked with others")
    r = queueOverlay("listWatchStates", { profileId: uid(1) }, {}, page([]), entries, uid(1))
    assertEqual(itemIds(r.data.items), [uid(5), uid(7)], "states the server has yet to make")
    r = queueOverlay("getWatchState", { profileId: uid(1), itemId: uid(5) }, {}, { ok: false, status: 404, data: invalid, code: "not_found", message: "" }, entries, uid(1))
    assertEqual([r.ok, r.data.watched, r.data.itemId], [true, true, uid(5)], "none on the server yet")
    r = queueOverlay("getWatchState", { profileId: uid(2), itemId: uid(5) }, {}, { ok: false, status: 404, data: invalid, code: "not_found", message: "" }, entries, uid(1))
    assertEqual(r.ok, false, "another profile's")
end sub

sub testPendingMarksShowOnVideos()
    entries = [entry("putWatchState", { profileId: uid(1), itemId: uid(5) }, {}, { watched: true, positionMs: 0 }, 1)]
    entries.Push(entry("putYouTubeChannelWatchState", { profileId: uid(1), channelId: uid(8) }, {}, { watched: true }, 2))
    entries.Push(entry("dismissWatchState", { profileId: uid(2), itemId: uid(6) }, {}, invalid, 3))
    videos = [{ id: uid(5), channelId: uid(9), watched: false, positionMs: 60 }, { id: uid(6), channelId: uid(8), watched: false, positionMs: 30 }]
    r = queueOverlay("listYouTubeVideos", {}, {}, page(videos), entries, uid(1))
    assertEqual([r.data.items[0].watched, r.data.items[0].positionMs], [true, 0])
    assertEqual([r.data.items[1].watched, r.data.items[1].positionMs], [true, 0], "its channel marked, and another profile's dismissal left alone")
    r = queueOverlay("getYouTubeVideo", { videoId: uid(5) }, {}, { ok: true, status: 200, data: { id: uid(5), channelId: uid(9), watched: false, positionMs: 60 }, code: "", message: "" }, entries, uid(2))
    assertEqual(r.data.watched, false, "the active profile's own")
end sub

sub testPendingPreferencesShowOnTheirProfile()
    entries = [queueEntry({ op: "setProfilePreferences", params: { profileId: uid(9) }, query: {}, body: { autoplay: false }, acting: uid(1) }, uid(101), 1, "2026-12-01T12:00:00Z")]
    me = { ok: true, status: 200, data: { profiles: [{ id: uid(1), autoplay: true }, { id: uid(9), autoplay: true }] }, code: "", message: "" }
    r = queueOverlay("getMe", {}, {}, me, entries, uid(1))
    assertEqual([r.data.profiles[0].autoplay, r.data.profiles[1].autoplay], [true, false])
end sub

sub testLeavingAProfileOrSigningOutSendsTheQueueFirst()
    assertTrue(queueSettles("signOut"), "sign-out")
    assertTrue(queueSettles("lockDevice"), "Who's watching")
    assertTrue(not queueSettles("unlockProfile"), "sent while locked, it would have the queue refused")
    assertTrue(not queueSettles("getMe"), "a read")
    assertTrue(not queueSettles("replaySyncActions"), "the queue's own")
end sub

sub testAPendingMarkStampsWhenItWasPlayedSoNextUpMovesBeforeTheServerAnswers()
    entries = [entry("putWatchState", { profileId: uid(1), itemId: uid(5) }, {}, { watched: true, positionMs: 0 }, 1)]
    s = { itemId: uid(5), watched: false, positionMs: 0, lastPlayedAt: "2026-11-01T00:00:00Z" }
    queueMark(s, uid(5), invalid, uid(1), entries)
    assertEqual(s.lastPlayedAt, "2026-12-01T12:00:01Z")
    entries = [entry("putWatchStates", { profileId: uid(1) }, {}, { itemIds: [uid(5)], watched: false }, 2)]
    s = { itemId: uid(5), watched: true, positionMs: 0, lastPlayedAt: "2026-11-01T00:00:00Z" }
    queueMark(s, uid(5), invalid, uid(1), entries)
    assertEqual(s.lastPlayedAt, "2026-12-01T12:00:02Z", "the server stamps an unmark too")
end sub

sub testAPendingMarkOutdatesTheServersWatchStep()
    entries = [entry("putWatchState", { profileId: uid(1), itemId: uid(5) }, {}, { watched: true, positionMs: 0 }, 1)]
    entries.Push(entry("dismissWatchState", { profileId: uid(1), itemId: uid(6) }, {}, invalid, 2))
    entries.Push(entry("putYouTubeChannelWatchState", { profileId: uid(1), channelId: uid(8) }, {}, { watched: true }, 3))
    marked = { itemId: uid(5), watched: false, positionMs: 600, watchStep: 25 }
    queueMark(marked, uid(5), invalid, uid(1), entries)
    assertEqual(libraryStateStep(marked), 100, "marked watched")
    dismissed = { itemId: uid(6), watched: false, positionMs: 900, watchStep: 40 }
    queueMark(dismissed, uid(6), invalid, uid(1), entries)
    assertEqual(libraryStateStep(dismissed), 0, "dismissed")
    video = { id: uid(7), channelId: uid(8), watched: false, positionMs: 60, watchStep: 10 }
    queueMark(video, uid(7), uid(8), uid(1), entries)
    assertEqual(libraryStateStep(video), 100, "its channel marked")
    untouched = { itemId: uid(9), watched: false, positionMs: 600, watchStep: 25 }
    queueMark(untouched, uid(9), invalid, uid(1), entries)
    assertEqual(untouched.watchStep, 25, "no pending mark: the server's step stands")
end sub

sub testAnOpThisBuildDoesNotQueueChangesNoRead()
    entries = [entry("addPlaylistEntry", { profileId: uid(1), itemId: uid(5), playlistId: uid(6) }, {}, { itemId: uid(5) }, 1)]
    r = queueOverlay("listFavorites", { profileId: uid(1) }, {}, page([{ itemId: uid(7) }]), entries, uid(1))
    assertEqual(itemIds(r.data.items), [uid(7)])
    r = queueOverlay("listWatchStates", { profileId: uid(1) }, {}, page([{ itemId: uid(5), watched: false, positionMs: 60 }]), entries, uid(1))
    assertEqual([r.data.items.Count(), r.data.items[0].watched, r.data.items[0].positionMs], [1, false, 60])
    me = { ok: true, status: 200, data: { profiles: [{ id: uid(1), autoplay: true }] }, code: "", message: "" }
    assertEqual(queueOverlay("getMe", {}, {}, me, entries, uid(1)).data.profiles[0].autoplay, true)
end sub
