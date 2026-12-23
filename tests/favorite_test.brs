sub testFavoriteToggleCallsAndState()
    on = favoriteCall("episode", uid(1), uid(2), true)
    r = apiRequest(on.op, on.params)
    assertEqual([r.method, r.path, r.body], ["PUT", "/api/v2/profiles/" + uid(1) + "/favorites/" + uid(2), ""])
    assertEqual(on.params.kind, "episode", "kept for the queue's local view, which no path names")
    off = favoriteCall("video", uid(1), uid(2), false)
    r = apiRequest(off.op, off.params)
    assertEqual([r.method, r.path], ["DELETE", "/api/v2/profiles/" + uid(1) + "/favorites/" + uid(2)])
    assertEqual(favoriteButton(true), { text: "", kind: "p", icon: "lucide-star-filled.png" }, "on, as Shuffle and Repeat show it, a star with no word")
    assertEqual(favoriteButton(false), { text: "", kind: "s", icon: "lucide-star.png" })
end sub

sub testOnlyTheElevenKindsCanBeStarred()
    for each k in ["movie", "show", "season", "episode", "artist", "album", "song", "video", "channel", "collection", "playlist"]
        assertTrue(favoriteCall(k, uid(1), uid(2), true) <> invalid, k)
    end for
    for each k in ["person", "station"]
        assertEqual(favoriteCall(k, uid(1), uid(2), true), invalid, k)
    end for
end sub

