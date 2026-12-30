' Fixtures follow the WatchTogether schema: Helga (account 2) opened it on
' her iPhone, Joan (account 1) is this TV's profile.
function helga() as object
    return { accountId: uid(2), name: "Helga", deviceName: "iPhone", platform: "ios", present: true, thisDevice: false }
end function

function joan() as object
    return { accountId: uid(1), name: "Joan", deviceName: "Living room", platform: "roku", present: true, thisDevice: true }
end function

function jason() as object
    return { accountId: uid(3), name: "Jason", deviceName: "Pixel", platform: "android", present: true, thisDevice: false }
end function

function wren() as object
    return { accountId: uid(4), name: "Wren", deviceName: "Mac", platform: "macos", present: true, thisDevice: false }
end function

function together(status as string, members as object, playing = false as boolean, positionMs = 0 as integer) as object
    ' In effect from the moment it arrives; started once it plays.
    return { id: uid(7), itemId: uid(41), kind: "movie", title: "Dune", status: status, started: playing, members: members, playing: playing, positionMs: positionMs, version: 3, serverTime: "", serverTimeMs: 1000, effectiveAtMs: 1000, effectivePositionMs: positionMs }
end function

sub testPickPrefersTheOneTheProfileIsIn()
    mine = together("joined", [helga(), joan()])
    mine.id = uid(8)
    other = together("waiting", [wren()])
    assertEqual(togetherPick([other, mine], uid(1)).id, uid(8))
    assertEqual(togetherPick([other], uid(1)).id, uid(7), "someone else's offers Join")
    assertEqual(togetherPick([together("joined", [helga(), jason()], true)], uid(1)).id, uid(7), "one that already plays offers Join too")
    assertEqual(togetherPick([together("ended", [joan()])], uid(1)), invalid, "an ended one is none")
    assertEqual(togetherPick([], uid(1)), invalid)
end sub

sub testStageFromThisDevicesSide()
    assertEqual(togetherStage(invalid, uid(1)), "none")
    assertEqual(togetherStage(together("waiting", [joan()]), uid(1)), "lobby", "alone in the lobby")
    assertEqual(togetherStage(together("joined", [helga(), joan()]), uid(1)), "lobby", "the lobby holds until someone plays")
    assertEqual(togetherStage(together("waiting", [helga()]), uid(1)), "join")
    assertEqual(togetherStage(together("joined", [helga(), jason()], true), uid(1)), "join", "joining one that plays")
    assertEqual(togetherStage(together("joined", [helga(), joan()], true), uid(1)), "joined")
    paused = together("waiting", [joan()])
    paused.started = true
    assertEqual(togetherStage(paused, uid(1)), "joined", "started, alone and paused")
    assertEqual(togetherStage(together("ended", [helga(), joan()]), uid(1)), "none")
end sub

sub testNamesAListAsTheCopySaysIt()
    assertEqual(togetherList(["Helga"]), "Helga")
    assertEqual(togetherList(["Helga", "Jason"]), "Helga and Jason")
    assertEqual(togetherList(["Helga", "Jason", "Wren"]), "Helga, Jason and Wren")
    assertEqual(togetherList(["Helga", "Jason", "Wren", "Sam"]), "Helga, Jason, Wren and Sam")
end sub

sub testTheSyncChipNamesTheOtherMembers()
    assertEqual(togetherSync(together("joined", [helga(), joan()], true), uid(1)), "In sync with Helga")
    assertEqual(togetherSync(together("joined", [helga(), joan(), jason()], true), uid(1)), "In sync with Helga and Jason")
    assertEqual(togetherSync(together("joined", [joan(), helga(), jason(), wren()], true), uid(1)), "In sync with Helga, Jason and Wren")
    assertEqual(togetherSync(together("waiting", [joan()], true), uid(1)), "Watch Together", "alone in it")
    assertEqual(togetherOthers(together("joined", [helga(), joan(), jason()]), uid(1)), ["Helga", "Jason"])
end sub

sub testTheBannerNamesEachOneInItOnce()
    assertEqual(togetherBanner(together("waiting", [helga()])), "Helga is in a Watch Together for Dune.")
    assertEqual(togetherBanner(together("joined", [helga(), jason()])), "Helga and Jason are in a Watch Together for Dune.")
    w = together("joined", [jason(), helga(), wren()])
    w.createdBy = uid(2)
    assertEqual(togetherBanner(w), "Jason, Helga and Wren are in a Watch Together for Dune.", "the opener is not singled out")
    helgaTv = helga()
    helgaTv.deviceName = "TV"
    assertEqual(togetherBanner(together("joined", [helga(), jason(), helgaTv])), "Helga and Jason are in a Watch Together for Dune.", "a person on two devices, once")
end sub

sub testTheBannerOffersTheNewestThisDeviceIsNotInAndHasNotDismissed()
    newest = together("waiting", [helga()])
    newest.id = uid(9)
    older = together("joined", [wren(), jason()], true)
    mine = together("joined", [jason(), joan()])
    mine.id = uid(8)
    assertEqual(togetherOffer([newest, older], uid(1), {}).id, uid(9), "the list is newest first")
    assertEqual(togetherOffer([mine, older], uid(1), {}).id, uid(7), "none for one this device is in")
    dismissed = {}
    dismissed.AddReplace(uid(9), true)
    assertEqual(togetherOffer([newest, older], uid(1), dismissed).id, uid(7), "a dismissed one leaves the next")
    assertEqual(togetherOffer([newest], uid(1), dismissed), invalid)
    assertEqual(togetherOffer([together("ended", [helga()])], uid(1), {}), invalid)
    ipad = together("waiting", [{ accountId: uid(1), name: "Joan", deviceName: "Kitchen iPad", platform: "ios", present: true, thisDevice: false }])
    assertEqual(togetherOffer([ipad], uid(1), {}).id, uid(7), "the profile's other device is not this one")
    assertEqual(togetherOffer([], uid(1), {}), invalid)
end sub

sub testJoinOpensTheTitlesDetails()
    movie = together("waiting", [helga()])
    assertEqual(togetherDetails(movie), { to: "details", item: { id: uid(41), kind: "movie" } })
    movie.kind = "episode"
    assertEqual(togetherDetails(movie), { to: "details", item: { id: uid(41), kind: "episode" } })
    movie.kind = "video"
    assertEqual(togetherDetails(movie), { to: "details", view: "VideoView", video: { id: uid(41) } })
end sub

sub testTheLobbyCountsAndNamesWhoIsHere()
    w = together("joined", [helga(), jason(), joan()])
    assertEqual(togetherHere(w), "Watch Together · 3 here")
    assertEqual(togetherChips(w, uid(1)), ["Helga", "Jason", "You"])
    assertEqual(togetherHere(together("waiting", [joan()])), "Watch Together · 1 here")
    assertEqual(togetherChips(together("waiting", [joan()]), uid(1)), ["You"])
end sub

sub testALobbyChipsPictureIsTheMembersProfile()
    profiles = [{ id: uid(1), name: "Joan", color: "#2E6B5B", avatarUrl: "/api/v2/profiles/1/avatar" }, { id: uid(2), name: "Helga", color: "#6B3A2E" }]
    assertEqual(togetherFace(joan(), profiles).avatarUrl, "/api/v2/profiles/1/avatar")
    assertEqual(togetherFace(helga(), profiles).color, "#6B3A2E")
    assertEqual(togetherFace(jason(), profiles), { name: "Jason" }, "outside the household: the member's name alone")
end sub

sub testAMembersOwnColorAndPictureComeFirst()
    profiles = [{ id: uid(2), name: "Helga", color: "#6B3A2E", avatarUrl: "/api/v2/profiles/2/avatar" }]
    x = helga()
    x.color = "#2E6B5B"
    face = togetherFace(x, profiles)
    assertEqual([face.name, face.color, face.avatarUrl], ["Helga", "#2E6B5B", invalid], "a server that states the color: no Gravatar is no Gravatar")
    x.AddReplace("avatarUrl", "/api/v2/profiles/2/avatar?v=2")
    assertEqual(togetherFace(x, profiles).avatarUrl, "/api/v2/profiles/2/avatar?v=2")
    w = jason()
    w.color = "#5B4A8A"
    assertEqual(togetherFace(w, []).color, "#5B4A8A", "a friend outside the household")
end sub

sub testTheBannersPeopleAreEachPersonOnce()
    helgaTv = helga()
    helgaTv.deviceName = "TV"
    people = togetherPeople(together("joined", [helga(), jason(), helgaTv]))
    assertEqual([people.Count(), people[0].name, people[1].name], [2, "Helga", "Jason"])
    assertEqual(people[0].deviceName, "iPhone", "the first device each joined on")
end sub

sub testLeavingNamesWhoIsStillWatching()
    assertEqual(togetherStill(together("joined", [helga(), joan()], true), uid(1)), "Helga is still watching Dune.")
    assertEqual(togetherStill(together("joined", [helga(), jason(), joan()], true), uid(1)), "Helga and Jason are still watching Dune.")
end sub

sub testAnAnswerClosesThePlayerOnceItEnded()
    was = together("joined", [helga(), jason(), joan()], true)
    assertEqual(togetherOutcome(was, invalid, uid(1)), { close: true, notice: "" }, "404")
    ended = together("ended", [helga(), jason(), joan()], true)
    assertEqual(togetherOutcome(was, ended, uid(1)), { close: true, notice: "" }, "nobody ended it for all")
    ended.endedById = uid(2)
    ended.endedByName = "Helga"
    assertEqual(togetherOutcome(was, ended, uid(1)), { close: true, notice: "Helga ended Watch Together" })
    ended.endedById = uid(1)
    ended.endedByName = "Joan"
    assertEqual(togetherOutcome(was, ended, uid(1)), { close: true, notice: "" }, "this profile ended it")
end sub

sub testAMemberLeavingIsNamedAndPlayGoesOn()
    was = together("joined", [helga(), jason(), joan()], true)
    assertEqual(togetherOutcome(was, together("joined", [jason(), joan()], true), uid(1)), { close: false, notice: "Helga left" })
    assertEqual(togetherOutcome(was, together("waiting", [joan()], true), uid(1)), { close: false, notice: "Helga and Jason left" }, "alone, still in sync")
    assertEqual(togetherOutcome(was, was, uid(1)), { close: false, notice: "" })
    assertEqual(togetherOutcome(was, together("joined", [helga(), jason(), joan(), wren()], true), uid(1)), { close: false, notice: "" }, "a member joining")
end sub

sub testExpectedPositionAdvancesOnlyWhilePlayingFromItsInstant()
    assertEqual(togetherExpected(together("joined", [], true, 60000), 1500), 61500)
    assertEqual(togetherExpected(together("joined", [], false, 60000), 1500), 60000)
    ahead = together("joined", [], true, 60000)
    ahead.effectiveAtMs = 2500
    assertEqual(togetherExpected(ahead, 1000), 60000, "held until its instant")
    assertEqual(togetherExpected(ahead, 1800, 200), 60500, "less the time the answer took to arrive")
end sub

sub testDueCountsToTheInstantOnTheServersClock()
    w = together("joined", [], true, 60000)
    w.effectiveAtMs = 2500
    assertEqual(togetherDue(w, 0, 0), 1500)
    assertEqual(togetherDue(w, 400, 100), 1000)
    assertEqual(togetherDue(w, 2000, 0), -500)
end sub

sub testFollowWaitsForTheInstantThenSeeksPastHalfASecond()
    playing = together("joined", [helga(), joan()], true, 60000)
    assertEqual(togetherFollow(playing, 0, 0, true, 60000), { "play": true, "pause": false, "seekMs": -1, "waitMs": 0, "hold": false, "aimMs": -1, "tries": 0 })
    assertEqual(togetherFollow(playing, 0, 0, false, 60400), { "play": false, "pause": false, "seekMs": -1, "waitMs": 0, "hold": false, "aimMs": -1, "tries": 0 }, "0.4 s off stays")
    assertEqual(togetherFollow(playing, 1000, 0, false, 60200), { "play": false, "pause": false, "seekMs": 65000, "waitMs": 0, "hold": true, "aimMs": 61000, "tries": 1 }, "0.8 s behind seeks ahead, to wait there")
    assertEqual(togetherFollow(playing, 1000, 0, false, 61800), { "play": false, "pause": true, "seekMs": -1, "waitMs": 800, "hold": false, "aimMs": -1, "tries": 0 }, "0.8 s ahead waits to be caught up")
    assertEqual(togetherFollow(playing, 1000, 0, true, 61800).pause, false, "already waiting")
    assertEqual(togetherFollow(playing, 1000, 0, false, 90000).seekMs, 65000, "too far ahead to wait")
    paused = together("joined", [helga(), joan()], false, 60000)
    assertEqual(togetherFollow(paused, 5000, 0, false, 60300), { "play": false, "pause": true, "seekMs": -1, "waitMs": 0, "hold": false, "aimMs": -1, "tries": 0 })
    ahead = together("joined", [helga(), joan()], true, 30000)
    ahead.effectiveAtMs = 2500
    assertEqual(togetherFollow(ahead, 0, 100, true, 0), { "play": false, "pause": false, "seekMs": -1, "waitMs": 1400, "hold": false, "aimMs": -1, "tries": 0 }, "nothing until its instant")
    assertEqual(togetherFollow(together("waiting", [joan()], true, 0), 0, 0, true, 90000), { "play": false, "pause": false, "seekMs": 4000, "waitMs": 0, "hold": true, "aimMs": 0, "tries": 1 }, "alone, it follows too")
    assertEqual(togetherFollow(together("waiting", [joan()], false, 600000), 0, 0, false, 600000), { "play": false, "pause": true, "seekMs": -1, "waitMs": 0, "hold": false, "aimMs": -1, "tries": 0 }, "the lobby holds where it opened")
    assertEqual(togetherFollow(together("ended", [helga(), joan()], true, 0), 0, 0, true, 90000), { "play": false, "pause": false, "seekMs": -1, "waitMs": 0, "hold": false, "aimMs": -1, "tries": 0 }, "nothing to follow once ended")
end sub

sub testAPausedStateSeeksThenHoldsUntilTheSeekPlays()
    paused = together("joined", [helga(), joan()], false, 60000)
    assertEqual(togetherFollow(paused, 5000, 0, false, 65000), { "play": false, "pause": false, "seekMs": 60000, "waitMs": 0, "hold": true, "aimMs": 60000, "tries": 0 }, "playing here")
    assertEqual(togetherFollow(paused, 5000, 0, true, 50000), { "play": false, "pause": false, "seekMs": 60000, "waitMs": 0, "hold": true, "aimMs": 60000, "tries": 0 }, "paused here")
end sub

sub testATranscodeAllowsThreeSecondsOfDriftEitherWay()
    w = together("joined", [helga(), joan()], true, 60000)
    transcode = { entry: { verdict: "video_transcode" } }
    assertEqual(togetherAllowance(transcode), 3000)
    assertEqual(togetherAllowance({ entry: { verdict: "audio_transcode" } }), 3000)
    assertEqual(togetherAllowance({ entry: { verdict: "remux" } }), 500)
    assertEqual(togetherAllowance({ entry: { verdict: "direct_play" } }), 500)
    assertEqual(togetherAllowance({}), 500, "unknown")
    assertEqual(togetherAllowance(invalid), 500, "no stream")
    allow = togetherAllowance(transcode)
    assertEqual(togetherFollow(w, 0, 0, false, 58000, allow).seekMs, -1, "2 s behind stays")
    assertEqual(togetherFollow(w, 0, 0, false, 62000, allow).seekMs, -1, "2 s ahead stays")
    assertEqual(togetherFollow(w, 0, 0, false, 56000, allow).seekMs, 64000, "4 s behind seeks")
    assertEqual(togetherFollow(w, 0, 0, false, 64000, allow).waitMs, 4000, "4 s ahead waits")
    assertEqual(togetherFollow(w, 0, 0, false, 58000, togetherAllowance({ entry: { verdict: "direct_play" } })).seekMs, 64000, "direct play past 0.5 s seeks")
    assertTrue(not togetherLocal(w, 0, 0, false, 57500, allow), "a transcode 2.5 s behind is not a seek")
    assertTrue(togetherLocal(w, 0, 0, false, 56000, allow), "4 s behind is a seek")
    assertTrue(togetherLocal(w, 0, 0, false, 57500), "direct play keeps 2 s")
end sub

sub testOnlyALocalChangeIsSent()
    w = together("joined", [helga(), joan()], true, 60000)
    assertTrue(not togetherLocal(w, 0, 0, false, 61500), "following the shared state")
    assertTrue(togetherLocal(w, 0, 0, true, 60500), "the viewer paused")
    assertTrue(togetherLocal(w, 0, 0, false, 90000), "the viewer seeked")
    assertTrue(togetherLocal(together("waiting", [joan()]), 0, 0, false, 0), "alone, a play is sent")
    assertTrue(not togetherLocal(together("ended", [joan()]), 0, 0, false, 0), "ended")
    w.effectiveAtMs = 2500
    assertTrue(not togetherLocal(w, 0, 0, true, 60000), "a change still ahead moves this player itself")
end sub

sub testPausedByNamesOnlyTheOtherSide()
    w = together("joined", [helga(), joan()])
    w.pausedById = uid(2)
    w.pausedByName = "Helga"
    assertEqual(togetherPausedBy(w, uid(1)), "Helga paused")
    assertEqual(togetherPausedBy(w, uid(2)), "")
    w.playing = true
    assertEqual(togetherPausedBy(w, uid(1)), "")
end sub

sub testAnyMembersPlayOpensThePlayer()
    was = together("joined", [helga(), joan()], false)
    now = together("joined", [helga(), joan()], true)
    assertTrue(togetherStarts(was, now, uid(1)))
    assertTrue(not togetherStarts(now, now, uid(1)), "already playing")
    assertTrue(togetherStarts(together("waiting", [joan()]), together("waiting", [joan()], true), uid(1)), "alone")
    assertTrue(togetherStarts(invalid, now, uid(1)), "first seen playing, as on details after Join")
    assertTrue(togetherStarts(together("joined", [helga(), jason()], true), together("joined", [helga(), jason(), joan()], true), uid(1)), "joined one that plays")
    assertTrue(not togetherStarts(was, together("joined", [helga(), jason()], true), uid(1)), "not a member")
end sub

sub testAnOlderAnswerIsDropped()
    w = together("joined", [helga(), joan()])
    older = together("joined", [helga(), joan()])
    older.version = 2
    assertTrue(togetherStale(w, older))
    assertTrue(not togetherStale(w, w))
    assertTrue(not togetherStale(invalid, older))
    other = together("waiting", [joan()])
    other.id = uid(9)
    other.version = 1
    assertTrue(not togetherStale(w, other), "another Watch together")
end sub

' Joan's own iPad and this TV, as "Playing on" pairs them.
function ipad() as object
    return { accountId: uid(1), name: "Joan", deviceName: "Kitchen iPad", platform: "ios", present: true, thisDevice: false }
end function

sub testOneProfileOnTwoDevicesIsAMemberPerDevice()
    waiting = together("waiting", [ipad()])
    assertEqual(togetherMember(waiting, uid(1)), invalid, "the iPad waits; this TV is not in it")
    assertEqual(togetherStage(waiting, uid(1)), "join")
    assertEqual(togetherPick([waiting], uid(1)).id, uid(7))
    assertEqual(togetherName(waiting.members[0], uid(1)), "Kitchen iPad")
    joined = together("joined", [ipad(), joan()], true)
    assertEqual(togetherMember(joined, uid(1)).deviceName, "Living room")
    assertEqual(togetherSync(joined, uid(1)), "In sync with Kitchen iPad")
    assertEqual(togetherChips(joined, uid(1)), ["Kitchen iPad", "You"])
    assertEqual(togetherStill(joined, uid(1)), "Kitchen iPad is still watching Dune.")
    assertEqual(togetherOutcome(joined, together("waiting", [joan()], true), uid(1)), { close: false, notice: "Kitchen iPad left" })
    assertEqual(togetherName(helga(), uid(1)), "Helga")
end sub

sub testTheReportCarriesTheLatestQuickRoundTripAndThePlayersFloor()
    assertEqual(togetherReport(-1), {}, "nothing before a round trip is measured")
    r = togetherReport(35)
    assertEqual(r.Count(), 2)
    assertEqual(r["rttMs"], 35)
    assertEqual(r["floorMs"], 600)
    q = apiRequest("getWatchTogether", { watchTogetherId: 3 }, r)
    assertTrue(Instr(1, q.path, "rttMs=35") > 0, "spelled as the spec spells it: " + q.path)
    assertTrue(Instr(1, q.path, "floorMs=600") > 0, "spelled as the spec spells it: " + q.path)
end sub

sub testAHoldThatRanOutIsAskedAgainAtOnce()
    assertTrue(togetherAsksAgain(true, true, false, 40), "a change")
    assertTrue(togetherAsksAgain(true, false, false, 25000), "a hold that ran out")
    assertTrue(not togetherAsksAgain(true, false, false, 40), "unchanged and quick")
    assertTrue(not togetherAsksAgain(true, false, true, 1500), "a quick sample waits for the tick")
    assertTrue(not togetherAsksAgain(false, true, false, 25000), "a failure waits")
end sub

sub testFailedPollsBackOffToThirtySeconds()
    waits = []
    wait = 0
    for i = 1 to 7
        wait = togetherRetryMs(wait, false)
        waits.Push(wait)
    end for
    assertEqual(waits, [1000, 2000, 4000, 8000, 16000, 30000, 30000], "each failure in a row doubles the wait")
    assertEqual(togetherRetryMs(16000, true), 0, "an answer polls at the next tick")
end sub

sub testAChangeAheadOfAnyLengthWaitsForItsInstant()
    w = together("joined", [helga(), joan()], true, 30000)
    w.effectiveAtMs = 1300
    assertEqual(togetherFollow(w, 0, 20, true, 0), { "play": false, "pause": false, "seekMs": -1, "waitMs": 280, "hold": false, "aimMs": -1, "tries": 0 }, "a lead of 0.3 s")
    assertEqual(togetherFollow(w, 290, 20, true, 0), { "play": false, "pause": false, "seekMs": 34010, "waitMs": 0, "hold": true, "aimMs": 30010, "tries": 1 }, "at its instant it seeks ahead of the shared position")
end sub

function held(devices as object, positionMs = 60000 as integer) as object
    w = together("joined", [helga(), joan()], false, positionMs)
    w.hold = { id: uid(60), positionMs: positionMs, devices: devices }
    return w
end function

function holdRow(name as string, status as string, deviceName = invalid as dynamic, thisDevice = false as boolean) as object
    r = { accountId: uid(2), name: name, status: status, thisDevice: thisDevice }
    if deviceName <> invalid then r.deviceName = deviceName
    return r
end function

sub testAHoldIsPausedOnItsOwnPosition()
    w = held([holdRow("Helga", "ready")], 61000)
    w.effectivePositionMs = 1
    assertEqual(togetherExpected(w, 5000, 0), 61000)
    assertEqual(togetherFollow(w, 0, 0, true, 61200).seekMs, -1, "paused within half a second of it")
    assertEqual(togetherFollow(w, 0, 0, true, 40000).seekMs, 61000)
    assertEqual(togetherFollow(w, 0, 0, false, 61200).pause, true, "a player that plays pauses")
end sub

sub testAHoldOpensThePlayerLikeAPlay()
    me = uid(1)
    lobby = together("joined", [helga(), joan()])
    hold = held([holdRow("Helga", "ready"), holdRow("Joan", "opening")])
    assertTrue(togetherStarts(lobby, hold, me), "the first play from the lobby")
    assertTrue(togetherStarts(invalid, hold, me), "joining one in a hold")
    playing = together("joined", [helga(), joan()], true, 5000)
    assertTrue(not togetherStarts(playing, hold, me), "a seek while playing finds the player open")
    assertTrue(not togetherStarts(hold, hold, me), "the hold already seen")
    started = together("joined", [helga(), joan()], true, 60000)
    assertTrue(not togetherStarts(hold, started, me), "the hold ending in a start opens nothing more")
    cancelled = together("joined", [helga(), joan()], false, 60000)
    assertTrue(not togetherStarts(hold, cancelled, me), "a cancel opens nothing")
    assertTrue(not togetherStarts(lobby, held([holdRow("Helga", "ready")]), uid(9)), "a profile that is not a member")
    newer = held([holdRow("Helga", "opening")], 90000)
    newer.hold.id = uid(61)
    assertTrue(not togetherStarts(hold, newer, me), "a seek in a hold is the player's to follow")
end sub

sub testHeldToTheExactFrameNotTheTranscodeAllowance()
    transcode = { entry: { verdict: "video_transcode" } }
    assertEqual(togetherAllowance(transcode, false), 3000)
    assertEqual(togetherAllowance(transcode, true), 500, "a transcode held")
    assertEqual(togetherAllowance(invalid, true), 500)
    w = held([holdRow("Helga", "ready")], 60000)
    assertEqual(togetherFollow(w, 0, 0, true, 58000, togetherAllowance(transcode, true)).seekMs, 60000, "2 s off in a hold seeks")
    assertEqual(togetherFollow(w, 0, 0, true, 58000, togetherAllowance(transcode, false)).seekMs, -1, "but 2 s off while playing does not")
end sub

sub testTheStatusFollowsTheVideoNode()
    assertEqual(togetherStatus(false, "none", true, 0, 60000), "starting", "no stream yet")
    assertEqual(togetherStatus(true, "none", true, 0, 60000), "buffering")
    assertEqual(togetherStatus(true, "buffering", true, 60000, 60000), "buffering")
    assertEqual(togetherStatus(true, "playing", true, 60100, 60000), "buffering", "playing only to pause on the frame")
    assertEqual(togetherStatus(true, "paused", true, 60000, 60000), "buffering", "still held to pause")
    assertEqual(togetherStatus(true, "paused", false, 60000, 60000), "ready")
    assertEqual(togetherStatus(true, "paused", false, 60400, 60000), "ready", "within half a second")
    assertEqual(togetherStatus(true, "paused", false, 59400, 60000), "buffering", "paused on another frame")
    assertEqual(togetherStatus(true, "playing", false, 60000, 60000), "buffering", "playing is not ready")
    assertEqual(togetherStatus(true, "error", false, 0, 60000), "buffering")
end sub

sub testTheWaitingListNamesEachDeviceAndItsStatus()
    hold = held([holdRow("Helga", "ready", "iPhone"), holdRow("Jason", "opening"), holdRow("Wren", "starting"), holdRow("Sam", "buffering"), holdRow("Joan", "not_responding", "Living room", true)]).hold
    rows = togetherWaitRows(hold, false)
    assertEqual(rows.Count(), 5)
    assertEqual(rows[0], { text: "Helga · iPhone", detail: "(ready)", mark: "ready", dim: false })
    assertEqual(rows[1], { text: "Jason", detail: "(opening the player)", mark: "ring", dim: false })
    assertEqual(rows[2], { text: "Wren", detail: "(starting the stream)", mark: "spin", dim: false })
    assertEqual(rows[3], { text: "Sam", detail: "(buffering)", mark: "spin", dim: false })
    assertEqual(rows[4], { text: "Joan · Living room", detail: "(not responding)", mark: "ring", dim: true })
    done = togetherWaitRows(hold, true)
    for each r in done
        assertEqual(r.mark, "ready")
        assertEqual(r.detail, "(ready)")
        assertTrue(not r.dim)
    end for
    assertEqual(togetherWaitRows({ id: uid(60), positionMs: 0, devices: [] }, false), [])
end sub

sub testTheAppAlwaysWaitsForEveryoneAndReportsItsStatus()
    for each op in ["getWatchTogether", "setWatchTogetherState", "joinWatchTogether"]
        q = apiRequest(op, { watchTogetherId: 3 })
        assertTrue(Instr(1, q.path, "waits=true") > 0, op + " opts in: " + q.path)
    end for
    q = apiRequest("getWatchTogether", { watchTogetherId: 3 }, { "afterVersion": 4, "rttMs": 20 })
    assertTrue(Instr(1, q.path, "afterVersion=4") > 0 and Instr(1, q.path, "waits=true") > 0, q.path)
    assertEqual(apiRequest("listWatchTogethers", {}, {}).path, "/api/v2/watch-together", "a list asks nothing")
    r = apiRequest("reportWatchTogetherReadiness", { watchTogetherId: 3 }, {}, { "holdId": uid(60), "status": "ready" })
    assertEqual(r.method, "PUT")
    assertEqual(r.path, "/api/v2/watch-together/3/readiness", "a report is itself a check-in")
    assertEqual(ParseJson(r.body), { holdId: uid(60), status: "ready" })
    j = apiRequest("reportPlaybackEvent", { sessionId: 5 }, {}, { "kind": "sync_jump", "positionMs": 60000, "driftMs": -2500 })
    assertEqual(ParseJson(j.body), { kind: "sync_jump", positionMs: 60000, driftMs: -2500 })
end sub

sub testBackAsksOnlyOnceItPlaysWhileOthersWatch()
    me = uid(1)
    w = together("joined", [helga(), joan()], true)
    assertTrue(togetherAsksToLeave(true, w, me))
    assertTrue(not togetherAsksToLeave(true, together("waiting", [joan()], true), me), "alone in it")
    assertTrue(not togetherAsksToLeave(false, w, me), "before the stream plays")
    assertTrue(not togetherAsksToLeave(true, invalid, me), "not together")
end sub

sub testTheLeaveDialogKeepsWatchingFirstAndEndsForAllLast()
    d = togetherLeaveMenu(together("joined", [helga(), joan()], true), uid(1))
    assertEqual(d.title, "Leaving the player")
    assertEqual(d.message, "Helga is still watching Dune.")
    keys = []
    labels = []
    for each o in d.options
        keys.Push(o.key)
        labels.Push(o.label)
    end for
    assertEqual(keys, ["stay", "leave", "end"])
    assertEqual(labels, ["Keep watching", "Leave Watch Together", "End for all"])
    assertEqual(d.options[2].labelTone, "bad")
    assertEqual(d.options[0].labelTone, invalid)
end sub

sub testOnlyEndForAllEndsItForEveryone()
    assertEqual(togetherLeaveScope("leave"), "self")
    assertEqual(togetherLeaveScope("end"), "everyone")
    assertEqual(togetherLeaveScope("stay"), invalid, "keeps watching")
end sub

' A player the router drops, as for a deep link, leaves only this TV; the
' router leaves with the scope the player names.
sub testTheRouterLeavesWithThePlayersScope()
    w = together("joined", [helga(), joan()], true)
    s = { info: { nextId: invalid }, shuffle: false, queue: [], upNext: invalid, params: {} }
    assertEqual(togetherLeaveCall(playerHeld(0, invalid, w)), { op: "leaveWatchTogether", params: { watchTogetherId: uid(7) }, query: { scope: "self" } }, "dropped")
    assertEqual(togetherLeaveCall(playerLeave(playerHeld(0, invalid, w), "back", "self", s)).query.scope, "self", "Back")
    assertEqual(togetherLeaveCall(playerLeave(playerHeld(0, invalid, w), "back", "everyone", s)).query.scope, "everyone", "End for all")
    assertEqual(togetherLeaveCall(playerHeld(0, invalid, invalid)), invalid, "not together, or ended by someone else")
end sub

' Every member's player reaches the end by itself; End for all is the only end for everyone.
sub testTheEndOfTheVideoLeavesWithNoUpNext()
    assertEqual(playerAtEnd(false, true), "leave")
    assertEqual(playerAtEnd(false, false), "upNext")
    assertEqual(playerAtEnd(true, false), "program")
end sub

sub testADroppedOrCoveredDetailsViewLeavesOnlyThisTV()
    me = uid(1)
    w = together("joined", [helga(), joan()])
    assertEqual(togetherLeaving(w, me), { leaveTogether: uid(7), leaveScope: "self" })
    assertEqual(togetherLeaveCall(togetherLeaving(w, me)).query, { scope: "self" })
    assertEqual(togetherLeaving(together("waiting", [helga()]), me), invalid, "one this TV is not in")
    assertEqual(togetherLeaving(invalid, me), invalid)
end sub

sub testDetailsRowsOpenJoinOrLeaveOnlyThisTV()
    w = together("waiting", [helga()])
    item = { id: uid(41) }
    a = togetherAction("together", invalid, item)
    assertEqual([a.kind, a.op, a.params, a.query, a.body], ["act", "openWatchTogether", {}, {}, { itemId: uid(41) }])
    a = togetherAction("join", w, item)
    assertEqual([a.kind, a.op, a.params, a.query, a.body], ["act", "joinWatchTogether", { watchTogetherId: uid(7) }, {}, invalid])
    a = togetherAction("leave", w, item)
    assertEqual([a.kind, a.op, a.params, a.query, a.body], ["gone", "leaveWatchTogether", { watchTogetherId: uid(7) }, { scope: "self" }, invalid])
    assertEqual(togetherAction("play", w, invalid), invalid, "another button")
end sub

sub testTheBannerStaysOffThePlayer()
    items = [together("waiting", [helga()])]
    assertEqual(togetherBannerFor("TabsView", items, uid(1), {}).id, uid(7))
    assertEqual(togetherBannerFor("PlayerView", items, uid(1), {}), invalid)
    assertEqual(togetherBannerFor("", items, uid(1), {}), invalid, "no view yet")
end sub

sub testUpFromAViewReachesJoinAndDownGoesBack()
    assertEqual(togetherBannerKey("up", false, false, false), "join")
    for each key in ["down", "left", "right", "OK", "back"]
        assertEqual(togetherBannerKey(key, false, false, false), "", key + " stays the view's")
    end for
    assertEqual(togetherBannerKey("left", true, false, true), "join")
    assertEqual(togetherBannerKey("right", true, true, false), "dismiss")
    assertEqual(togetherBannerKey("down", true, true, false), "view")
    assertEqual(togetherBannerKey("back", true, false, true), "view")
    assertEqual(togetherBannerKey("OK", true, true, false), "joinOffer")
    assertEqual(togetherBannerKey("OK", true, false, true), "dismissOffer")
    assertEqual(togetherBannerKey("up", true, true, false), "none", "kept on the banner")
end sub

' Play together's answer in a hold, or while playing, opens the player;
' togetherStarts opens it for the rest, and never both.
sub testPlayTogethersAnswerOpensThePlayerOnce()
    me = uid(1)
    lobby = together("joined", [helga(), joan()])
    playing = together("joined", [helga(), joan()], true, 5000)
    hold = held([holdRow("Helga", "ready")])
    assertTrue(togetherReopens(playing, playing), "already playing")
    assertTrue(togetherReopens(hold, hold), "already holding")
    assertTrue(togetherReopens(playing, hold), "a seek while playing")
    assertTrue(not togetherReopens(lobby, hold), "the first play from the lobby")
    assertTrue(not togetherReopens(invalid, playing), "none before")
    assertTrue(not togetherReopens(playing, invalid), "ended")
    assertTrue(not togetherReopens(playing, lobby), "paused since")
    for each was in [invalid, lobby, playing, hold]
        for each now in [lobby, playing, hold]
            assertTrue(not (togetherReopens(was, now) and togetherStarts(was, now, me)), "opened twice")
        end for
    end for
end sub

sub testTheStatusIsReportedOnceInAHoldThenOnEachChange()
    w = held([holdRow("Helga", "ready")], 60000)
    r = togetherReadiness(w, "", true, "paused", false, 60000)
    assertEqual(r.body, { "holdId": uid(60), "status": "ready" })
    assertEqual(togetherReadiness(w, r.key, true, "paused", false, 60000), invalid, "already sent")
    assertEqual(togetherReadiness(w, r.key, true, "buffering", false, 60000).body.status, "buffering", "a change")
    assertEqual(togetherReadiness(w, "", false, "none", false, 0).body.status, "starting", "before the stream")
    newer = held([holdRow("Helga", "ready")], 60000)
    newer.hold.id = uid(61)
    assertEqual(togetherReadiness(newer, r.key, true, "paused", false, 60000).body.holdId, uid(61), "the same status in another hold")
    assertEqual(togetherReadiness(together("joined", [helga(), joan()], true), "", true, "playing", false, 0), invalid, "no hold")
    assertEqual(togetherReadiness(invalid, "", true, "playing", false, 0), invalid, "not together")
end sub

' The report is not a held poll: no round trip or floor rides on it.
sub testOnlyAPollOrAnActionCarriesTheRoundTrip()
    assertEqual(togetherAskQuery("reportWatchTogetherReadiness", {}, 35), {})
    assertEqual(togetherAskQuery("getWatchTogether", { "afterVersion": 4 }, 35), { "afterVersion": 4, "rttMs": 35, "floorMs": 600 })
    assertEqual(togetherAskQuery("setWatchTogetherState", {}, -1), {}, "before a round trip")
end sub

sub testPlayOrPauseInAHoldCancelsItOnTheHoldsFrame()
    assertEqual(togetherCancel(held([holdRow("Helga", "ready")], 61000)), { "playing": false, "positionMs": 61000 })
    assertEqual(togetherCancel(together("joined", [helga(), joan()], true)), invalid, "no hold")
    assertEqual(togetherCancel(invalid), invalid)
end sub

' A player whose every seek lands on a keyframe 2.3 s before its target and
' takes 0.8 s, as a Roku playing a file as stored does, driven as the
' player drives togetherFollow: once a second while it plays, when a seek
' lands and when a wait runs out. Returns the seeks made and how far off the
' shared position it ends, over a minute.
function landingEarly(w as object, atMs as integer, paused as boolean) as object
    p = { at: atMs, paused: paused, seeks: 0, sought: -1, tries: 0, landsAt: -1, landsOn: 0, wakeAt: -1, settled: -4000, off: 0 }
    for t = 0 to 60000 step 100
        follow = false
        if p.landsAt >= 0
            if t >= p.landsAt
                p.at = p.landsOn
                p.paused = true
                p.landsAt = -1
                follow = true
            end if
        else
            if not p.paused and t > 0 then p.at = p.at + 100
            if p.wakeAt >= 0 and t >= p.wakeAt
                p.wakeAt = -1
                follow = true
            end if
            ' A poll's answer, every 2 s, and the tick of a settled playing player.
            if t mod 2000 = 0 or (not p.paused and t mod 1000 = 0 and t - p.settled > 3000) then follow = true
        end if
        if follow
            f = togetherFollow(w, t, 0, p.paused, p.at, 500, p.sought, p.tries)
            p.tries = f.tries
            if f.pause then p.paused = true
            if f.waitMs > 0
                p.wakeAt = t + f.waitMs
            else
                if f.play then p.paused = false
                if f.seekMs >= 0
                    p.seeks = p.seeks + 1
                    p.sought = -1
                    if not w.playing then p.sought = f.aimMs
                    p.landsAt = t + 800
                    p.landsOn = f.seekMs - 2300
                    p.settled = t
                end if
            end if
        end if
    end for
    p.off = p.at - togetherExpected(w, 60000, 0)
    return p
end function

sub testAPausedPlayerThatLandsEarlyIsNotSoughtAgain()
    p = landingEarly(together("joined", [helga(), joan()], false, 141398), 141398 + 30000, true)
    assertEqual(p.seeks, 1, "one seek to the shared position")
    assertEqual(p.at, 139098, "and it stays where that landed")
    assertEqual(togetherFollow(together("joined", [helga(), joan()], false, 141404), 0, 0, true, p.at, 500, p.sought).seekMs, 141404, "another position is sought")
end sub

sub testAHeldPlayerThatLandsEarlyIsReady()
    w = held([holdRow("Helga", "ready")], 141404)
    p = landingEarly(w, 141404 + 30000, true)
    assertEqual(p.seeks, 1)
    assertEqual(togetherStatus(true, "paused", false, p.at, 141404, p.sought), "ready", "on the frame its seek to the hold landed on")
    assertEqual(togetherStatus(true, "paused", true, p.at, 141404, p.sought), "buffering", "not while the seek still lands")
    assertEqual(togetherStatus(true, "paused", false, p.at, 141404), "buffering", "nor on a frame it never sought")
    assertEqual(togetherStatus(true, "paused", false, 141404 - 60000, 141404, p.sought), "buffering", "nor further off than a seek lands")
    assertEqual(togetherReadiness(w, "", true, "paused", false, p.at, p.sought).body.status, "ready")
end sub

sub testAPlayingPlayerThatLandsEarlyConverges()
    ' It starts where its seek to the hold landed, 2.3 s behind.
    p = landingEarly(together("joined", [helga(), joan()], true, 141404), 139104, true)
    assertTrue(p.seeks <= 2, "a seek or two, not one every few seconds: " + p.seeks.ToStr())
    assertTrue(Abs(p.off) <= 500, "and it ends on the shared position: " + p.off.ToStr())
    assertTrue(not p.paused, "playing")
end sub

sub testAPlayerThatNeverLandsInTimeStopsSeeking()
    w = together("joined", [helga(), joan()], true, 60000)
    assertEqual(togetherFollow(w, 0, 0, false, 50000, 500, -1, 1).seekMs, 68000, "a second try leads further")
    assertEqual(togetherFollow(w, 0, 0, false, 50000, 500, -1, 2).seekMs, 76000)
    assertEqual(togetherFollow(w, 0, 0, true, 50000, 500, -1, 3), { "play": true, "pause": false, "seekMs": -1, "waitMs": 0, "hold": false, "aimMs": -1, "tries": 3 }, "after three it plays where it is")
    assertEqual(togetherFollow(w, 0, 0, false, 60100, 500, -1, 3).tries, 0, "in sync again, it may seek anew")
end sub

sub testAJumpReportsWhereItLandedAndHowFarOff()
    assertEqual(togetherJump(64000, 57700, 60000), { "kind": "sync_jump", "positionMs": 64000, "driftMs": -2300 })
end sub

sub testTheWaitingCardTicksOnAStartAndGoesAtOnceOnACancel()
    assertEqual(togetherWaitEnd(together("joined", [helga(), joan()], true, 60000)), "finish")
    assertEqual(togetherWaitEnd(together("joined", [helga(), joan()], false, 60000)), "remove")
end sub

sub testMoresWatchTogetherRowFollowsThisTVsStage()
    assertEqual(togetherMenuRows(invalid, uid(1)), [{ id: "together", label: "Watch Together" }])
    assertEqual(togetherMenuRows(together("ended", [joan()]), uid(1)), [{ id: "together", label: "Watch Together" }], "one that ended")
    assertEqual(togetherMenuRows(together("waiting", [helga()]), uid(1)), [{ id: "join", label: "Join Helga" }])
    assertEqual(togetherMenuRows(together("waiting", [joan()]), uid(1)), [{ id: "leave", label: "Leave" }], "in the lobby")
    assertEqual(togetherMenuRows(together("joined", [helga(), joan()], true), uid(1)), [{ id: "leave", label: "Leave" }], "watching")
end sub
