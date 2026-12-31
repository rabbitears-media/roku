sub testTheMiniPlayerShowsOverEveryViewWhileASongPlaysButNowPlaying()
    playing = { song: { id: uid(1) } }
    for each view in ["TabsView", "DetailsView", "SeasonView", "AlbumView", "VideoView", "PreferencesView"]
        assertTrue(chipShown(view, playing), view)
    end for
    assertTrue(not chipShown("NowPlayingView", playing), "Now playing is the player itself")
    assertTrue(not chipShown("PlayerView", playing), "a video holds the music, and fills the screen")
    assertTrue(not chipShown("TabsView", {}), "nothing plays")
    assertTrue(not chipShown("TabsView", { station: "Jazz" }), "a station off air has no song")
end sub

sub testViewsMakeRoomForTheMiniPlayerExceptTheTabsLevelWithIt()
    playing = { song: { id: uid(1) } }
    assertEqual(chipRoom("TabsView", playing), 0, "level with the tab bar")
    assertEqual(chipRoom("DetailsView", playing), 60)
    assertEqual(chipRoom("DetailsView", {}), 0, "nothing plays")
    assertEqual(chipRoom("NowPlayingView", playing), 0, "it is hidden there")
end sub

sub testUpFromAViewReachesTheMiniPlayerWhichOpensNowPlaying()
    assertEqual(chipKey("up", false, true, false), "focus")
    assertEqual(chipKey("up", false, true, true), "focus", "before the banner above it")
    assertEqual(chipKey("up", false, false, false), "", "hidden")
    for each key in ["down", "left", "right", "OK", "back"]
        assertEqual(chipKey(key, false, true, false), "", key + " stays with the view")
    end for
    assertEqual(chipKey("OK", true, true, false), "open")
    assertEqual([chipKey("down", true, true, false), chipKey("back", true, true, false)], ["view", "view"])
    assertEqual([chipKey("left", true, true, false), chipKey("right", true, true, false), chipKey("up", true, true, false)], ["none", "none", "none"], "it keeps the arrows")
    assertEqual(chipKey("up", true, true, true), "", "on to the banner")
    assertEqual(chipKey("OK", true, false, false), "view", "it went away with focus on it")
end sub
