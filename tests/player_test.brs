sub testAHeldStreamCountsAsPausedBeforeItPlays()
    assertTrue(playerPaused("paused", false), "paused")
    assertTrue(playerPaused("buffering", true), "re-decided while paused, not playing yet")
    assertTrue(not playerPaused("buffering", false), "a stall")
    assertTrue(not playerPaused("playing", false), "playing")
end sub

sub testPositionIsTheStreamsStartUntilItPlays()
    assertEqual(playerPositionMs(4360000, 0), 4360000, "a resumed film still buffering")
    assertEqual(playerPositionMs(0, 0), 0, "from the start")
    assertEqual(playerPositionMs(invalid, 4372.5), 4372500, "playing")
end sub

sub testTheBarShowsTheExpectedStartAndRuntimeUntilThePlayerReports()
    film = { id: 1, metadata: { runtimeMinutes: 122 } }
    bar = playerBarClock(4360000, 0, 0, film)
    assertEqual([bar.at, bar.duration], [4360, 7320], "a resumed film still buffering")
    bar = playerBarClock(4360000, 0, 7300.5, film)
    assertEqual([bar.at, bar.duration], [4360, 7300.5], "the player's own length wins once it has it")
    bar = playerBarClock(invalid, 4372.5, 7300.5, film)
    assertEqual([bar.at, bar.duration], [4372.5, 7300.5], "playing")
    bar = playerBarClock(0, 0, 0, { id: 2, channelId: 3, durationMs: 754000 })
    assertEqual([bar.at, bar.duration], [0, 754], "a video's own length")
    bar = playerBarClock(0, 0, 0, { id: 3 })
    assertEqual([bar.at, bar.duration], [0, 0], "no runtime known")
end sub

sub testTheNodesPositionCountsOnceItHasPlayed()
    assertTrue(not playerStarted("buffering", 0), "loading")
    assertTrue(not playerStarted("buffering", 4372.5), "the stream before, still read while the next loads")
    assertTrue(not playerStarted("playing", 0), "playing before its first reading")
    assertTrue(playerStarted("playing", 4372.5), "playing")
    assertTrue(playerStarted("paused", 4372.5), "held to pause as it began")
end sub

sub testUpNextFromAPlaylistPlaysTheAnsweredRowAndKeepsTheRest()
    queue = [{ id: 21 }, { id: 22, editionId: 6 }, { id: 23 }]
    n = playerUpNext({ itemId: 22, editionId: 6, index: 2, item: { id: 22 } }, queue, 0)
    assertEqual(n.item.id, 22, "the row two on, past one skipped")
    assertEqual(n.editionId, 6, "its edition")
    assertEqual(n.index, 2, "its index")
    assertEqual(n.queue.Count(), 1, "the rows after it")
    assertEqual(n.queue[0].id, 23, "the next row")
end sub

sub testUpNextInAPlaylistStartedFromHomeKeepsItsRowWithNoQueue()
    n = playerUpNext({ itemId: 22, index: 5, item: { id: 22 } }, [], 4)
    assertEqual([n.item.id, n.index, n.queue.Count()], [22, 5, 0], "the answered row and its index, so the playlist goes on")
end sub

sub testUpNextInACollectionCarriesTheCollection()
    n = playerUpNext({ itemId: 22, collectionId: uid(3), item: { id: 22 } }, [], invalid)
    assertEqual([n.item.id, n.collectionId, n.index], [22, uid(3), invalid])
end sub

sub testUpNextOutsideAPlaylistPlaysTheAnsweredTitle()
    n = playerUpNext({ itemId: 9, kind: "video", video: { id: 9, channelId: 3 } }, [], invalid)
    assertEqual(n.item.channelId, 3, "a video plays as a video")
    assertEqual(n.queue.Count(), 0, "no queue")
    assertTrue(n.index = invalid, "no index")
    n = playerUpNext({ itemId: 8, kind: "episode", item: { id: 8 } }, [], invalid)
    assertEqual(n.item.id, 8, "the episode")
end sub

sub testAQuickPressMovesOneStepMoreUpToSix()
    assertEqual(playerPressSteps(0, 0, false, 1), 1, "a first press")
    assertEqual(playerPressSteps(1, 400, true, 1), 2, "a quick second press")
    assertEqual(playerPressSteps(2, 600, true, 1), 3, "at 0.6 s still quick")
    assertEqual(playerPressSteps(6, 300, true, 1), 6, "no more than six")
    assertEqual(playerPressSteps(3, 601, true, 1), 1, "a longer gap starts again")
    assertEqual(playerPressSteps(3, 200, false, 1), 1, "the other way starts again")
end sub

sub testRewindAndFastForwardPressesStartAtThreeSteps()
    assertEqual(playerPressSteps(0, 0, false, 3), 3, "a first press")
    assertEqual(playerPressSteps(3, 400, true, 3), 4, "a quick second press")
    assertEqual(playerPressSteps(6, 400, true, 3), 6, "no more than six")
    assertEqual(playerPressSteps(1, 400, true, 3), 3, "after a quick arrow press, no fewer than three")
end sub

sub testAHoldScansInFourStagesPastHalfASecond()
    assertEqual(playerScanStage(499, 1), 0, "a press, not yet a hold")
    assertEqual(playerScanStage(500, 1), 1, "scanning")
    assertEqual(playerScanStage(1999, 1), 1, "still the first stage")
    assertEqual(playerScanStage(2000, 1), 2, "second")
    assertEqual(playerScanStage(4000, 1), 3, "third")
    assertEqual(playerScanStage(8000, 1), 4, "fourth")
    assertEqual(playerScanStage(60000, 1), 4, "no fifth")
    assertEqual(playerScanStage(499, 2), 0, "Fast forward, not yet a hold")
    assertEqual(playerScanStage(500, 2), 2, "Fast forward starts at the second")
    assertEqual(playerScanStage(4000, 2), 3, "and builds as an arrow does")
end sub

sub testEachStageMovesAFixedAmountFourTimesASecond()
    assertEqual(playerScanMove(1), 10, "first")
    assertEqual(playerScanMove(2), 30, "second")
    assertEqual(playerScanMove(3), 60, "third")
    assertEqual(playerScanMove(4), 150, "fourth")
    assertEqual(playerScanSpeed(1), "40 s a second", "first")
    assertEqual(playerScanSpeed(2), "2 min a second", "second")
    assertEqual(playerScanSpeed(3), "4 min a second", "third")
    assertEqual(playerScanSpeed(4), "10 min a second", "fourth")
end sub

sub testTheTotalSaysHowFarTheScrubHasMoved()
    assertEqual(playerMoved(10), "+0:10", "forward")
    assertEqual(playerMoved(790), "+13:10", "minutes")
    assertEqual(playerMoved(-60), "-1:00", "back")
    assertEqual(playerMoved(0), "+0:00", "back where it began")
end sub

sub testOneStepIsTheProfilesSkipAmountEachWay()
    profile = { id: "p", skipForwardSeconds: 60, skipBackSeconds: 20 }
    assertEqual(playerSkipBack(profile), 20, "back")
    assertEqual(playerSkipForward(profile), 60, "forward")
end sub

sub testOneStepIsTenSecondsWithoutSkipAmounts()
    assertEqual(playerSkipBack({ id: "p" }), 10, "an account")
    assertEqual(playerSkipForward({ id: "p" }), 10, "an account")
    assertEqual(playerSkipBack(invalid), 10, "no profile")
    assertEqual(playerSkipForward(invalid), 10, "no profile")
end sub

function chapters() as object
    return [{ startMs: 0, endMs: 760000, title: "Low Tide" }, { startMs: 760000, endMs: 1635000 }, { startMs: 1635000, endMs: 6480000, title: "Lighthouse Keeper" }]
end function

sub testTheChapterAtAPositionIsTheLastToStartAtOrBeforeIt()
    assertEqual(playerChapterAt(chapters(), 0), 0, "the first, from its start")
    assertEqual(playerChapterAt(chapters(), 759999), 0, "the first, to the next's start")
    assertEqual(playerChapterAt(chapters(), 760000), 1, "the second, at its start")
    assertEqual(playerChapterAt(chapters(), 9000000), 2, "the last, past its end")
    late = [{ startMs: 5000, endMs: 9000 }, { startMs: 9000, endMs: 20000 }]
    assertEqual(playerChapterAt(late, 4000), -1, "none before the first starts")
end sub

sub testATitleWithFewerThanTwoChaptersHasNone()
    assertEqual(playerChapterAt([], 1000), -1, "none")
    assertEqual(playerChapterAt([{ startMs: 0, endMs: 9000, title: "Only" }], 1000), -1, "one")
end sub

sub testAChapterReadsItsNumberAndTitleOrChapterN()
    assertEqual(playerChapterName(chapters(), 0), "1 · Low Tide", "titled")
    assertEqual(playerChapterName(chapters(), 1), "Chapter 2", "untitled, counting from 1")
    assertEqual(playerChapterName(chapters(), 2), "3 · Lighthouse Keeper", "titled")
end sub

sub testTheStripShowsFiveCardsAroundTheFocusedOne()
    assertEqual(playerStripFirst(2, 8), 0, "the third card, from the first")
    assertEqual(playerStripFirst(4, 8), 2, "kept in the middle")
    assertEqual(playerStripFirst(7, 8), 3, "the last five at the end")
    assertEqual(playerStripFirst(1, 3), 0, "fewer than five")
end sub

function subtitleTracks() as object
    return [{ id: uid(1), language: "eng", forced: true }, { id: uid(2), language: "fre", forced: false }, { id: uid(3), language: "eng", forced: false }]
end function

sub testCaptionsOffStartsWithTheForcedTrackOnly()
    assertEqual(playerSubtitleDefault("Off", subtitleTracks(), "eng"), "forced")
end sub

sub testCaptionsOnStartsWithThePreferredLanguageElseTheFirstFullTrack()
    for each mode in ["On", "Instant replay", "When mute"]
        assertEqual(playerSubtitleDefault(mode, subtitleTracks(), "eng"), uid(3), mode + ", the preferred language")
    end for
    assertEqual(playerSubtitleDefault("On", subtitleTracks(), "spa"), uid(2), "none in it, the first full track")
    assertEqual(playerSubtitleDefault("On", [subtitleTracks()[0]], "eng"), "forced", "only a forced track")
    assertEqual(playerSubtitleDefault("On", [], "eng"), "forced", "no tracks")
end sub

function audioTracks() as object
    return [{ id: uid(1), language: "eng", isDefault: true }, { id: uid(2), language: "jpn", isDefault: false }, { id: uid(3), language: "JPN", isDefault: false }]
end function

sub testTheAudioPlayedIsTheFirstInTheProfilesLanguageElseTheFilesDefault()
    assertEqual(playerAudioDefault(audioTracks(), "jpn").id, uid(2), "the first in the language")
    assertEqual(playerAudioDefault(audioTracks(), "JPN").id, uid(2), "case is ignored")
    assertEqual(playerAudioDefault(audioTracks(), "spa").id, uid(1), "none in it, the default")
    assertEqual(playerAudioDefault(audioTracks(), "").id, uid(1), "blank, the default")
    assertEqual(playerAudioDefault([audioTracks()[1], audioTracks()[2]], "").id, uid(2), "no default, the first")
    assertEqual(playerAudioDefault([], "eng"), invalid, "no tracks")
end sub

sub testTheViewersAudioPickWinsOverTheProfilesLanguage()
    assertEqual(playerAudioPlaying(audioTracks(), uid(1), "jpn").id, uid(1))
    assertEqual(playerAudioPlaying(audioTracks(), invalid, "jpn").id, uid(2))
    assertEqual(playerAudioPlaying(audioTracks(), uid(9), "jpn"), invalid, "a track the file lacks")
end sub

function languageSubtitles() as object
    return [{ id: uid(1), language: "eng", forced: false }, { id: uid(2), language: "FRE", forced: false }, { id: uid(3), language: "fre", forced: false }]
end function

sub testAudioInAnotherLanguageTurnsOnTheFirstFullTrackInTheSubtitleLanguage()
    japanese = audioTracks()[1]
    assertEqual(playerSubtitleByLanguage("fre", japanese, languageSubtitles(), []), uid(2), "the first, case ignored")
    assertEqual(playerSubtitleByLanguage("eng", japanese, languageSubtitles(), [{ language: "eng" }]), uid(1), "a forced track does not stand in")
    assertEqual(playerSubtitleByLanguage("spa", japanese, languageSubtitles(), [{ language: "spa" }]), "off", "no full track in it")
    assertEqual(playerSubtitleByLanguage("eng", japanese, [{ id: uid(5), language: "eng", forced: true }], []), "off", "only a forced one")
end sub

sub testAudioInTheSubtitleLanguageTurnsOnItsForcedTrackElseOff()
    english = audioTracks()[0]
    assertEqual(playerSubtitleByLanguage("eng", english, languageSubtitles(), [{ language: "ENG" }]), "forced")
    assertEqual(playerSubtitleByLanguage("eng", english, languageSubtitles(), [{ language: "fre" }]), "off", "a forced track in another language")
    assertEqual(playerSubtitleByLanguage("eng", english, languageSubtitles(), []), "off", "no forced track")
end sub

sub testAudioWithNoLanguageIsTakenToBeInTheSubtitleLanguage()
    for each audio in [invalid, { id: uid(1) }, { id: uid(1), language: "und" }]
        assertEqual(playerSubtitleByLanguage("eng", audio, languageSubtitles(), [{ language: "eng" }]), "forced")
        assertEqual(playerSubtitleByLanguage("eng", audio, languageSubtitles(), []), "off")
    end for
end sub

sub testASubtitleLanguageOverridesTheRokusCaptionsModeAndBlankLeavesItBe()
    info = { audio: audioTracks(), subtitles: languageSubtitles() }
    forced = [{ language: "eng" }]
    assertEqual(playerSubtitleStart({ subtitleLanguage: "fre", audioLanguage: "" }, invalid, info, forced, "On", "eng"), uid(2), "the default audio is English, so a French full track")
    assertEqual(playerSubtitleStart({ subtitleLanguage: "eng", audioLanguage: "" }, invalid, info, forced, "On", "fre"), "forced", "English audio, English subtitles, over the Roku's French")
    assertEqual(playerSubtitleStart({ subtitleLanguage: "eng", audioLanguage: "jpn" }, invalid, info, forced, "Off", "eng"), uid(1), "Japanese audio by the profile's language, over a Roku with captions off")
    assertEqual(playerSubtitleStart({ subtitleLanguage: "fre", audioLanguage: "jpn" }, uid(1), info, forced, "On", "eng"), uid(2), "the English track the viewer chose")
    assertEqual(playerSubtitleStart({ subtitleLanguage: "eng", audioLanguage: "jpn" }, uid(1), info, forced, "On", "fre"), "forced", "the viewer's English track, in the subtitle language")
    assertEqual(playerSubtitleStart({}, invalid, info, forced, "On", "fre"), uid(3), "blank, the Roku's mode and language")
    assertEqual(playerSubtitleStart({ subtitleLanguage: "" }, invalid, info, forced, "Off", "fre"), "forced", "blank, the Roku's mode")
end sub

function sidecars() as object
    return [{ trackId: uid(1), forced: true, url: "/s/1.vtt" }, { trackId: uid(3), forced: false, url: "/s/3.vtt" }]
end function

sub testWithoutAPickTheSystemModeStandsAndOnlyTheTrackIsSet()
    assertEqual(playerCaptions("forced", false, sidecars()), { url: "/s/1.vtt", mode: invalid }, "forced")
    assertEqual(playerCaptions(uid(3), false, sidecars()), { url: "/s/3.vtt", mode: invalid }, "the default track")
    assertEqual(playerCaptions("forced", false, []), { url: invalid, mode: invalid }, "none")
end sub

sub testAPickInThePlayerWinsOverTheSystemMode()
    assertEqual(playerCaptions("off", true, sidecars()), { url: invalid, mode: "Off" }, "off")
    assertEqual(playerCaptions(uid(3), true, sidecars()), { url: "/s/3.vtt", mode: "On" }, "a track")
    assertEqual(playerCaptions("forced", true, sidecars()), { url: "/s/1.vtt", mode: "On" }, "forced")
    assertEqual(playerCaptions("forced", true, [sidecars()[1]]), { url: invalid, mode: "Off" }, "forced, with none")
    assertEqual(playerCaptions(uid(7), true, sidecars()), { url: invalid, mode: "Off" }, "a track this stream lacks")
end sub

function leaving(over = {} as object) as object
    s = { info: { nextId: uid(9) }, shuffle: false, queue: [], upNext: invalid, params: { item: { id: uid(8) } }, containerCount: invalid, collectionIds: invalid }
    s.Append(over)
    return s
end function

sub testAClosedPlayerNamesWhatTheRouterEnds()
    n = playerHeld(61000, { sessionId: uid(5) }, { id: uid(7) })
    assertEqual([n.Count(), n.endPositionMs, n.endSession, n.leaveTogether, n.leaveScope], [4, 61000, uid(5), uid(7), "self"])
    assertEqual(playerHeld(0, invalid, invalid), { endPositionMs: 0 }, "nothing opened")
end sub

' A Shuffle's queue has no playlist, so the server's Up next knows nothing of it.
sub testAShuffledQueuesEndNeverAsksGetUpNext()
    p = { item: { id: uid(8) }, playlistId: uid(3), index: 2 }
    assertEqual(playerUpNextCall(p, uid(1), true), invalid)
    call = playerUpNextCall(p, uid(1), false)
    assertEqual(call.params, { profileId: uid(1), itemId: uid(8) })
    assertEqual([call.query.Count(), call.query.playlistId, call.query.index], [2, uid(3), 2], "a playlist's row")
    assertEqual(playerUpNextCall({ item: { id: uid(8) }, index: 2 }, uid(1), false).query, {}, "an index outside a playlist")
    q = playerUpNextCall({ item: { id: uid(8) }, collectionId: uid(4) }, uid(1), false).query
    assertEqual([q.Count(), q.collectionId], [1, uid(4)])
end sub

sub testNextFollowsAQueueAndStopsTogether()
    assertEqual(playerNextId(uid(9), {}, false, false, []), uid(9), "the show's next episode")
    assertEqual(playerNextId(uid(9), {}, true, false, []), invalid, "together, both stop at the end")
    assertEqual(playerNextId(uid(9), { playlistId: uid(3) }, false, false, []), invalid, "a playlist's last row")
    assertEqual(playerNextId(uid(9), { collectionId: uid(4) }, false, false, []), invalid, "a collection's last movie")
    assertEqual(playerNextId(uid(9), {}, false, true, []), invalid, "a Shuffle's last row")
    assertEqual(playerNextId(uid(9), {}, false, true, [{ id: uid(11) }]), uid(11), "the queue's next row")
    assertEqual(playerNextId(uid(9), { alone: true }, false, false, []), invalid, "a title played from Search has no Next")
end sub

' A title played from Search plays alone: its end asks for no Up next.
sub testATitlePlayedAloneAsksForNoUpNext()
    assertEqual(playerUpNextCall({ item: { id: uid(8) }, alone: true }, uid(1), false), invalid)
end sub

sub testNextInAShuffledQueuePlaysItsNextRowFromTheStart()
    rows = [{ id: uid(11), title: "B" }, { id: uid(12), title: "C" }]
    n = playerLeave(playerHeld(0, invalid, invalid), "next", "self", leaving({ shuffle: true, queue: rows }))
    assertEqual([n.to, n.item.id, n.positionMs, n.shuffle, n.queue], ["next", uid(11), 0, true, [rows[1]]])
end sub

sub testNextPlaysTheUpNextCardsTitleElseTheQueueElseTheNextEpisode()
    n = playerLeave(playerHeld(0, invalid, invalid), "next", "self", leaving())
    assertEqual(n.item, { id: uid(9) }, "the next episode")
    queue = [{ id: uid(11), editionId: 6 }, { id: uid(12) }]
    n = playerLeave(playerHeld(0, invalid, invalid), "next", "self", leaving({ queue: queue, params: { playlistId: uid(3), index: 4, containerName: "Mix" }, containerCount: 9 }))
    assertEqual([n.item.id, n.editionId, n.queue, n.playlistId, n.index, n.containerName, n.containerCount], [uid(11), 6, [queue[1]], uid(3), 5, "Mix", 9], "a playlist's next row")
    up = { item: { id: uid(13) }, editionId: invalid, queue: [], index: invalid, collectionId: uid(4) }
    n = playerLeave(playerHeld(0, invalid, invalid), "next", "self", leaving({ queue: queue, upNext: up, params: { containerName: "Dune" }, collectionIds: [uid(12), uid(13)] }))
    assertEqual([n.item.id, n.collectionId, n.index, n.playlistId, n.containerName], [uid(13), uid(4), 1, invalid, "Dune"], "the card's title, before the queue")
    n = playerLeave(playerHeld(0, invalid, invalid), "back", "self", leaving({ queue: queue }))
    assertEqual([n.to, n.item], ["back", invalid], "Back plays nothing")
end sub
