function poster(name as string, alive = true as boolean) as object
    return { name: name, alive: alive }
end function

function artAliveFake(p as object) as boolean
    return p.alive
end function

sub testOneDownloadPerUrl()
    s = artNew(1000)
    assertEqual(artWant(s, "u1", poster("a")), "")
    assertEqual(artWant(s, "u1", poster("b")), "", "joins the wait")
    assertEqual(artNext(s, artAliveFake), "u1")
    assertEqual(artNext(s, artAliveFake), "", "begun once")
    assertEqual(artWant(s, "u1", poster("c")), "", "joins the download in flight")
    assertEqual(artNext(s, artAliveFake), "", "still once")
    out = artDone(s, "u1", "tmp:/art-1.jpg", 100)
    assertEqual(out.posters.Count(), 3, "every poster waiting gets it")
    assertEqual(artWant(s, "u1", poster("d")), "tmp:/art-1.jpg", "kept: no download")
end sub

sub testTheNewestIsBegunFirstAndTheGoneSkipped()
    s = artNew(1000)
    artWant(s, "u1", poster("a"))
    artWant(s, "u2", poster("b", false))
    artWant(s, "u3", poster("c"))
    assertEqual(artNext(s, artAliveFake), "u3", "newest first")
    assertEqual(artNext(s, artAliveFake), "u1", "u2's poster scrolled away")
    assertEqual(artNext(s, artAliveFake), "")
    artWant(s, "u2", poster("e"))
    assertEqual(artNext(s, artAliveFake), "u2", "asked again once back")
end sub

sub testAFailureLeavesThePostersClearAndIsNotKept()
    s = artNew(1000)
    artWant(s, "u1", poster("a"))
    artNext(s, artAliveFake)
    assertEqual(artDone(s, "u1", "", 0), { posters: [], evict: [] })
    artWant(s, "u1", poster("b"))
    assertEqual(artNext(s, artAliveFake), "u1", "asked again")
end sub

sub testTheLeastRecentlyUsedIsEvictedPastTheBudget()
    s = artNew(250)
    for each u in ["u1", "u2"]
        artWant(s, u, poster(u))
        artNext(s, artAliveFake)
        assertEqual(artDone(s, u, "tmp:/" + u, 100).evict, [], u)
    end for
    assertEqual(artWant(s, "u1", poster("again")), "tmp:/u1", "u1 used again")
    artWant(s, "u3", poster("c"))
    artNext(s, artAliveFake)
    assertEqual(artDone(s, "u3", "tmp:/u3", 100).evict, ["tmp:/u2"], "u2 is the least recent")
    assertEqual(s.bytes, 200)
    artWant(s, "u4", poster("d"))
    artNext(s, artAliveFake)
    out = artDone(s, "u4", "tmp:/u4", 300)
    assertEqual(out.evict.Count(), 2, "one larger than the budget keeps itself alone")
    assertEqual(s.bytes, 300)
end sub

sub testTheExtensionFollowsTheType()
    assertEqual(artExtension("image/jpeg"), ".jpg")
    assertEqual(artExtension("image/png"), ".png")
    assertEqual(artExtension("image/webp"), ".webp")
    assertEqual(artExtension(""), ".jpg")
end sub

sub testFilesKeptByAnEarlierLaunchAreReusedWithoutADownload()
    s = artNew(1000)
    name = cacheName("u1")
    artAdopt(s, "cachefs:/art/" + name + ".png", 100)
    assertEqual(artWant(s, "u1", poster("a")), "cachefs:/art/" + name + ".png")
    assertEqual(artNext(s, artAliveFake), "", "nothing to download")
    assertEqual(artWant(s, "u2", poster("b")), "", "another url is not confused with it")
end sub

sub testAdoptedFilesPastTheBudgetAreTrimmed()
    s = artNew(250)
    for each u in ["u1", "u2", "u3"]
        artAdopt(s, "cachefs:/art/" + cacheName(u) + ".jpg", 100)
    end for
    out = artTrim(s, "")
    assertEqual(out.Count(), 1)
    assertEqual(s.bytes, 200)
end sub

sub testAFileTheSystemEvictedIsForgottenSoItDownloadsAgain()
    s = artNew(1000)
    file = "cachefs:/art/" + cacheName("u1") + ".jpg"
    artAdopt(s, file, 100)
    artLost(s, "u1")
    assertEqual(s.bytes, 0)
    assertEqual(artWant(s, "u1", poster("a")), "", "asks for a download")
    assertEqual(artNext(s, artAliveFake), "u1")
end sub

function artExistsFake(file as string) as boolean
    return file = "tmp:/art-2.jpg"
end function

sub testForgettingDropsOnlyTheFilesGone()
    s = artNew(1000)
    artWant(s, "u1", poster("a"))
    artWant(s, "u2", poster("b"))
    artDone(s, "u1", "tmp:/art-1.jpg", 100)
    artDone(s, "u2", "tmp:/art-2.jpg", 30)
    artForget(s, artExistsFake)
    assertEqual(s.bytes, 30)
    assertEqual(artWant(s, "u2", poster("c")), "tmp:/art-2.jpg", "still there")
    assertEqual(artWant(s, "u1", poster("d")), "", "asked for again")
end sub
