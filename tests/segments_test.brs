function segmentsFixture() as object
    return [{ id: uid(1), kind: "intro", startMs: 30000, endMs: 90000, source: "audio" }, { id: uid(2), kind: "credits", startMs: 1300000, endMs: 1400000, source: "chapter" }]
end function

sub testTheSegmentAtAPositionRunsFromItsStartToJustBeforeItsEnd()
    s = segmentsFixture()
    assertEqual(segmentsAt(s, 29999), invalid, "before the intro")
    assertEqual(segmentsAt(s, 30000).id, uid(1), "at its start")
    assertEqual(segmentsAt(s, 89999).id, uid(1), "just before its end")
    assertEqual(segmentsAt(s, 90000), invalid, "at its end")
    assertEqual(segmentsAt(s, 1350000).id, uid(2), "in the credits")
    assertEqual(segmentsAt([], 30000), invalid, "a file without segments")
end sub

sub testASegmentPastTheFilesEndEndsWithTheFile()
    s = segmentsFixture()
    assertEqual(segmentsAt(s, 1390000, 1380000), invalid, "past a file shorter than its credits")
    assertEqual(segmentsAt(s, 1370000, 1380000).id, uid(2), "before the file's end")
    assertEqual(segmentsAt(s, 1390000, 0).id, uid(2), "a length not yet known")
end sub

sub testAProfilesModeIsTheButtonUntilItChoosesOne()
    p = { introSkip: "auto", creditsSkip: "off" }
    assertEqual(segmentsMode(p, "intro"), "auto", "intro")
    assertEqual(segmentsMode(p, "credits"), "off", "credits")
    assertEqual(segmentsMode({ id: uid(9) }, "intro"), "button", "a server before Skip Intro")
    assertEqual(segmentsMode(invalid, "credits"), "button", "no profile")
end sub

sub testSkippingSeeksToTheSegmentsEndOrEndsPlaybackForCreditsAtTheEnd()
    intro = { id: uid(1), kind: "intro", startMs: 0, endMs: 60000 }
    credits = { id: uid(2), kind: "credits", startMs: 1300000, endMs: 1395000 }
    assertEqual(segmentsSkipTo(intro, 60000, false), 60000, "an intro ends where it ends, even at the file's end")
    assertEqual(segmentsSkipTo(credits, 1400000, false), 1400000, "credits 5 s from the end end playback")
    assertEqual(segmentsSkipTo(credits, 1400001, false), 1395000, "credits more than 5 s from the end")
    assertEqual(segmentsSkipTo(credits, 1400000, true), 1399000, "a Watch together lands 1 s short of the end")
    assertEqual(segmentsSkipTo(credits, 1400001, true), 1395000, "a Watch together's credits before the end")
    assertEqual(segmentsSkipTo(credits, 0, false), 1395000, "a length not yet known")
end sub

sub testTheButtonShowsTheSkipControlWhileTheSegmentPlays()
    p = segmentsPlayback(segmentsFixture())
    profile = { introSkip: "button", creditsSkip: "button" }
    assertEqual(segmentsStep(p, 10000, 1400000, profile, false), {}, "before the intro")
    assertEqual(segmentsStep(p, 30000, 1400000, profile, false).show.id, uid(1), "in the intro")
    assertEqual(segmentsStep(p, 45000, 1400000, profile, false).show.id, uid(1), "still in it")
    assertEqual(segmentsStep(p, 90000, 1400000, profile, false), {}, "past it")
    assertEqual(segmentsStep(p, 1300000, 1400000, {}, false).show.id, uid(2), "a profile that never chose")
end sub

sub testOffShowsNothing()
    p = segmentsPlayback(segmentsFixture())
    profile = { introSkip: "off", creditsSkip: "auto" }
    assertEqual(segmentsStep(p, 30000, 1400000, profile, false), {}, "the intro, off")
    assertEqual(segmentsStep(p, 1300000, 1400000, profile, false).skip.id, uid(2), "the credits, auto")
end sub

sub testAutoSkipsEachSegmentOnceThenShowsItsControl()
    p = segmentsPlayback(segmentsFixture())
    profile = { introSkip: "auto", creditsSkip: "auto" }
    assertEqual(segmentsStep(p, 30000, 1400000, profile, false).skip.id, uid(1), "plays into the intro")
    now = segmentsStep(p, 31000, 1400000, profile, false)
    assertEqual([now.skip, now.show.id], [invalid, uid(1)], "back in it: the control, no second skip")
    assertEqual(segmentsStep(p, 1350000, 1400000, profile, false).skip.id, uid(2), "the credits, still to skip")
end sub

sub testAViewersSeekIntoASegmentShowsItsControlInsteadOfSkipping()
    p = segmentsPlayback(segmentsFixture())
    profile = { introSkip: "auto", creditsSkip: "auto" }
    segmentsSeeked(p, 1000)
    segmentsSeeked(p, 45000)
    now = segmentsStep(p, 45000, 1400000, profile, false)
    assertEqual([now.skip, now.show.id], [invalid, uid(1)], "the intro the viewer sought")
    assertEqual(segmentsStep(p, 1300000, 1400000, profile, false).skip.id, uid(2), "the credits, never sought")
end sub

sub testInAWatchTogetherAutoShowsTheControlInstead()
    p = segmentsPlayback(segmentsFixture())
    profile = { introSkip: "auto", creditsSkip: "auto" }
    now = segmentsStep(p, 30000, 1400000, profile, true)
    assertEqual([now.skip, now.show.id], [invalid, uid(1)], "together")
    now = segmentsStep(p, 31000, 1400000, profile, false)
    assertEqual([now.skip, now.show.id], [invalid, uid(1)], "after leaving it, never skipped unasked")
end sub

sub testAPlaybackWithoutSegmentsOffersNoSkip()
    p = segmentsPlayback(invalid)
    assertEqual(segmentsStep(p, 30000, 1400000, { introSkip: "auto" }, false), {}, "a station, or a server with the setting off")
    segmentsSeeked(p, 30000)
end sub

sub testTheSkipControlNamesItsSegment()
    assertEqual(segmentsLabel("intro"), "Skip Intro")
    assertEqual(segmentsLabel("credits"), "Skip Credits")
end sub

sub testTheSettingOffersTheSkipControlAutoAndOffWithTheProfilesChecked()
    o = segmentsOptions("credits", { introSkip: "off", creditsSkip: "auto" })
    assertEqual(o, [{ label: "Show Skip Credits", mode: "button", checked: false, disabled: false }, { label: "Skip automatically", mode: "auto", checked: true, disabled: false }, { label: "Off", mode: "off", checked: false, disabled: false }])
    o = segmentsOptions("intro", invalid)
    assertEqual([o[0].label, o[0].checked, o[1].checked, o[2].checked], ["Show Skip Intro", true, false, false], "the button until the profile chooses")
end sub
