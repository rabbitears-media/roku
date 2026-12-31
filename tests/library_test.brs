function episodes() as object
    return [{ id: 1 }, { id: 2 }, { id: 3 }, { id: 4 }]
end function

sub testNextEpisodeResumesTheOneInProgress()
    states = { "2": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-01T00:00:00Z" }, "3": { watched: false, positionMs: 5000, lastPlayedAt: "2025-02-02T00:00:00Z" } }
    assertEqual(libraryNextEpisode(episodes(), states), 2)
end sub

sub testNextEpisodeAfterTheLatestWatched()
    states = { "1": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-03T00:00:00Z" }, "3": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-01T00:00:00Z" } }
    assertEqual(libraryNextEpisode(episodes(), states), 1)
end sub

sub testNextEpisodeStartsAtTheTop()
    assertEqual(libraryNextEpisode(episodes(), {}), 0)
    all = {}
    for each e in episodes()
        all[e.id.ToStr()] = { watched: true, positionMs: 0, lastPlayedAt: "2025-02-0" + e.id.ToStr() + "T00:00:00Z" }
    end for
    assertEqual(libraryNextEpisode(episodes(), all), 0, "all watched starts again at the first")
    assertEqual(libraryNextEpisode([], {}), -1, "no episodes")
end sub

sub testNextEpisodeResumesAnyInProgressBeforeMovingOn()
    states = { "2": { watched: false, positionMs: 9000, lastPlayedAt: "2025-02-01T00:00:00Z" }, "3": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-05T00:00:00Z" } }
    assertEqual(libraryNextEpisode(episodes(), states), 1, "an older episode in progress beats a newer one watched")
end sub

sub testNextEpisodeIsTheOneAfterTheLatestWatchedEvenIfWatched()
    states = { "1": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-05T00:00:00Z" }, "2": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-01T00:00:00Z" }, "3": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-02T00:00:00Z" } }
    assertEqual(libraryNextEpisode(episodes(), states), 1, "E1 rewatched after E2 and E3 plays E2, not E4")
end sub

sub testNextEpisodeFallsBackToTheFirstUnwatched()
    states = { "1": { watched: false, positionMs: 0 }, "2": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-01T00:00:00Z" }, "4": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-05T00:00:00Z" } }
    assertEqual(libraryNextEpisode(episodes(), states), 0, "the latest watched is the last")
end sub

sub testNextEpisodeLeavesOutSpecials()
    eps = [{ id: 1, seasonNumber: 0 }, { id: 2, seasonNumber: 1 }, { id: 3, seasonNumber: 1 }]
    assertEqual(libraryNextEpisode(eps, {}), 1, "the first regular episode")
    started = { "1": { watched: false, positionMs: 9000, lastPlayedAt: "2025-02-05T00:00:00Z" } }
    assertEqual(libraryNextEpisode(eps, started), 1, "a special in progress is not resumed")
    specials = [{ id: 1, seasonNumber: 0 }, { id: 5, seasonNumber: 0 }]
    assertEqual(libraryNextEpisode(specials, { "1": { watched: true, positionMs: 0, lastPlayedAt: "2025-02-05T00:00:00Z" } }), 1, "specials alone are a season of their own")
end sub

sub testEpisodeAfterIsTheNextInItsSeason()
    season = [{ id: uid(1) }, { id: uid(2) }, { id: uid(3) }, { id: uid(4) }]
    assertEqual(libraryEpisodeAfter(season, uid(2)).id, uid(3), "mid-season")
    assertEqual(libraryEpisodeAfter(season, uid(4)), invalid, "season finale")
end sub

sub testNextSeasonSkipsSpecials()
    seasons = [{ id: 31, seasonNumber: 1 }, { id: 30, seasonNumber: 0 }, { id: 32, seasonNumber: 2 }]
    assertEqual(libraryNextSeason(seasons, 1).id, 32, "after a season finale")
    assertEqual(libraryNextSeason(seasons, 2), invalid, "after the series finale")
    assertEqual(libraryNextSeason(seasons, 0).id, 31, "after the specials, never the specials")
end sub

sub testSpecialsListLastAmongSeasons()
    seasons = [{ id: 30, seasonNumber: 0 }, { id: 31, seasonNumber: 1 }, { id: 32, seasonNumber: 2 }]
    ids = []
    for each s in librarySpecialsLast(seasons)
        ids.Push(s.id)
    end for
    assertEqual(ids, [31, 32, 30], "the rest keep their order")
end sub

sub testAWatchedItemWithAPositionIsInProgress()
    assertTrue(libraryInProgress({ watched: true, positionMs: 5000 }), "played again partway")
    assertTrue(not libraryInProgress({ watched: true, positionMs: 0 }))
end sub

' One Home entry of the server's, as the rows of HomeEntry carry them.
function homeItem(n as integer, kind = "movie" as string) as object
    return { item: { id: uid(n), kind: kind } }
end function

sub testHomeDrawsTheServersRowsInTheServersOrder()
    h = libraryHome({
        rows: [
            { kind: "recently_added", entries: [homeItem(1)] }
            { kind: "next_up", entries: [homeItem(2, "episode")] }
            { kind: "on_now", entries: [{ station: { id: uid(3), name: "Movies" } }] }
            { kind: "new_videos", entries: [{ video: { id: uid(4), title: "v" } }] }
        ]
    })
    titles = []
    for each r in h.rows
        titles.Push(r.title)
    end for
    assertEqual(titles, ["Recently added", "Next up", "On now", "New from your channels"])
end sub

sub testEachHomeRowKindMapsToItsTileType()
    h = libraryHome({
        rows: [
            { kind: "continue_watching", entries: [homeItem(1), homeItem(2)] }
            { kind: "next_up", entries: [homeItem(3, "episode")] }
            { kind: "on_now", entries: [{ station: { id: uid(4) } }] }
            { kind: "occasion", occasion: { id: uid(5), name: "Halloween" }, entries: [homeItem(6)] }
            { kind: "recently_added", entries: [homeItem(7)] }
            { kind: "new_videos", entries: [{ video: { id: uid(8) } }] }
        ]
    })
    tiles = []
    for each r in h.rows
        tiles.Push(r.tiles)
    end for
    assertEqual(tiles, ["progress", "next", "station", "title", "title", "video"])
    assertEqual(h.rows[2].entries[0].id, uid(4), "a station row holds the stations")
    assertEqual(h.rows[3].entries[0].id, uid(6), "a title row holds the items")
    assertEqual(h.rows[5].entries[0].id, uid(8), "a video row holds the videos")
end sub

sub testTheFirstOfContinueWatchingIsTheHeroAndTheRestAreAlsoInProgress()
    state = { itemId: uid(1), positionMs: 60000 }
    h = libraryHome({
        rows: [{
            kind: "continue_watching", entries: [
                { item: { id: uid(1), kind: "episode" }, show: { id: uid(9), kind: "show" }, watchState: state }
                homeItem(2)
                { video: { id: uid(3), title: "v", positionMs: 1000 } }
            ]
        }]
    })
    assertEqual(h.hero.item.id, uid(1))
    assertEqual(h.hero.show.id, uid(9), "the server names an episode's show")
    assertEqual(h.hero.state, state)
    assertEqual(h.hero.video, false)
    assertEqual(h.rows.Count(), 1)
    assertEqual(h.rows[0].title, "Also in progress")
    assertEqual([h.rows[0].entries[0].item.id, h.rows[0].entries[1].item.id], [uid(2), uid(3)])
    assertEqual([h.rows[0].entries[0].video, h.rows[0].entries[1].video], [false, true])
    assertEqual(h.rows[0].entries[1].state.positionMs, 1000, "a video is its own state")
end sub

sub testAnEmptyHomeRowIsNotDrawnAndHomeWithNoRowIsEmpty()
    h = libraryHome({ rows: [{ kind: "continue_watching", entries: [homeItem(1)] }, { kind: "next_up", entries: [] }, { kind: "recently_added", entries: [] }] })
    assertEqual(h.rows.Count(), 0, "a hero alone leaves no row")
    assertEqual(h.hero.item.id, uid(1))
    assertEqual(libraryHomeEmpty(h), false, "a hero is something to show")
    assertEqual(libraryHomeEmpty(libraryHome({ rows: [{ kind: "on_now", entries: [] }] })), true)
    assertEqual(libraryHomeEmpty(libraryHome({ rows: [] })), true)
    assertEqual(libraryHomeEmpty(libraryHome({ rows: [{ kind: "recently_added", entries: [homeItem(2)] }] })), false)
end sub

sub testHomeSaysWhyItFailedOrThatItHasNothingYet()
    assertEqual(libraryHomeNotice({ ok: false, message: "The server is offline." }, invalid), "Couldn't load Home: The server is offline.")
    assertEqual(libraryHomeNotice({ ok: true }, libraryHome({ rows: [] })), "Nothing here yet.")
    assertEqual(libraryHomeNotice({ ok: true }, libraryHome({ rows: [{ kind: "recently_added", entries: [homeItem(2)] }] })), "", "rows to draw")
end sub

function homeRowKinds(home as object) as object
    kinds = []
    for each r in home.rows
        kinds.Push(r.kind)
    end for
    return kinds
end function

sub testHomeReadsOnlyTheWatchRowsForWatchChangesAndOnNowForAStation()
    watch = ["continue_watching", "next_up", "on_now"]
    assertEqual(libraryHomeKinds({ watch: true }), watch)
    assertEqual(libraryHomeKinds({ watch: true, stationVersion: true }), watch)
    assertEqual(libraryHomeKinds({ stationVersion: true }), ["on_now"])
    assertEqual(libraryHomeKinds({ watch: true, libraryVersion: true }), invalid, "every row")
    assertEqual(libraryHomeKinds({ playlistVersion: true }), invalid)
    assertEqual(libraryHomeKinds({ stateVersion: true }), invalid)
    assertEqual(libraryHomeKinds({ marks: true }), invalid, "a mark a row outside the watch rows draws")
end sub

sub testAReadOfHomeAlsoReadsTheRowsOfTheOneItDrops()
    assertEqual(libraryHomeUnion(["on_now"], ["continue_watching", "on_now"]), ["on_now", "continue_watching"])
    assertEqual(libraryHomeUnion(invalid, ["on_now"]), invalid, "every row")
    assertEqual(libraryHomeUnion(["on_now"], invalid), invalid)
end sub

sub testAReadOfSomeRowsReplacesThemInPlaceAndDropsTheEmptied()
    home = {
        rows: [
            { kind: "continue_watching", entries: [homeItem(1)] }
            { kind: "next_up", entries: [homeItem(2, "episode")] }
            { kind: "recently_added", entries: [homeItem(3)] }
            { kind: "on_now", entries: [{ station: { id: uid(4) } }] }
        ]
    }
    order = [{ kind: "next_up", enabled: true }, { kind: "recently_added", enabled: true }, { kind: "on_now", enabled: true }]
    p = libraryHomePatched(home, { rows: [{ kind: "next_up", entries: [homeItem(5, "episode")] }] }, ["continue_watching", "next_up", "on_now"], order)
    assertEqual(homeRowKinds(p), ["next_up", "recently_added"])
    assertEqual([p.rows[0].entries[0].item.id, p.rows[1].entries[0].item.id], [uid(5), uid(3)], "the row it did not read stays")
    p = libraryHomePatched(home, { rows: [{ kind: "on_now", entries: [{ station: { id: uid(6) } }] }] }, ["on_now"], order)
    assertEqual(homeRowKinds(p), ["continue_watching", "next_up", "recently_added", "on_now"], "only the rows read")
    assertEqual(p.rows[3].entries[0].station.id, uid(6))
end sub

' Account.homeRows orders every row after continue_watching; a kind it
' lacks follows in getHome's default order.
sub testAReadOfSomeRowsAddsARowWhereTheProfilesOrderPlacesIt()
    home = { rows: [{ kind: "recently_added", entries: [homeItem(3)] }, { kind: "new_videos", entries: [{ video: { id: uid(4) } }] }] }
    fresh = {
        rows: [
            { kind: "continue_watching", entries: [homeItem(1)] }
            { kind: "next_up", entries: [homeItem(2, "episode")] }
            { kind: "on_now", entries: [{ station: { id: uid(5) } }] }
        ]
    }
    order = [{ kind: "recently_added", enabled: true }, { kind: "next_up", enabled: true }, { kind: "on_now", enabled: true }]
    p = libraryHomePatched(home, fresh, ["continue_watching", "next_up", "on_now"], order)
    assertEqual(homeRowKinds(p), ["continue_watching", "recently_added", "next_up", "on_now", "new_videos"])
    p = libraryHomePatched(home, fresh, ["continue_watching", "next_up", "on_now"], invalid)
    assertEqual(homeRowKinds(p), ["continue_watching", "next_up", "on_now", "recently_added", "new_videos"], "the default order")
end sub

' A patched answer redraws only the rows whose tiles read something new: a
' row's own entries, and for a title row the marks its tiles read.
sub testHomeNamesTheRowsAnAnswerChanged()
    a = { rows: [{ kind: "next_up", entries: [homeItem(2, "episode")] }, { kind: "recently_added", entries: [homeItem(3, "movie")] }] }
    b = { rows: [{ kind: "next_up", entries: [homeItem(5, "episode")] }, { kind: "recently_added", entries: [homeItem(3, "movie")] }] }
    sigs = libraryHomeRowSigs(libraryHome(a))
    assertEqual(libraryHomeStaleRows(sigs, libraryHomeRowSigs(libraryHome(a))), [], "the same answer changes none")
    assertEqual(libraryHomeStaleRows(sigs, libraryHomeRowSigs(libraryHome(b))), [0], "only the row whose entries differ")
    marked = { rows: [a.rows[0], { kind: "recently_added", entries: [{ item: homeItem(3, "movie").item, watchState: { itemId: uid(3), watched: true, positionMs: 0 } }] }] }
    assertEqual(libraryHomeStaleRows(sigs, libraryHomeRowSigs(libraryHome(marked))), [1], "a title row whose mark changed")
    dropped = libraryHome({ rows: [a.rows[1]] })
    assertEqual(libraryHomeStaleRows(sigs, libraryHomeRowSigs(dropped)), invalid, "a row gone shifts the rest")
    swapped = libraryHome({ rows: [a.rows[1], a.rows[0]] })
    assertEqual(libraryHomeStaleRows(sigs, libraryHomeRowSigs(swapped)), invalid, "another kind of row in a place")
    assertEqual(libraryHomeStaleRows(invalid, sigs), invalid, "nothing drawn to patch")
end sub

sub testHomeKeepsEachEntrysStateAndShowProgressForItsTile()
    h = libraryHome({
        rows: [{
            kind: "recently_added", entries: [
                { item: { id: uid(1), kind: "movie" }, watchState: { itemId: uid(1), watched: true } }
                { item: { id: uid(2), kind: "show" }, showProgress: { showId: uid(2), seasons: 3 } }
            ]
        }]
    })
    assertEqual(h.states[uid(1)].watched, true)
    assertEqual(h.progress[uid(2)].seasons, 3)
    assertEqual(libraryCaption(h.rows[0].entries[1], h.progress), "3 seasons")
end sub

sub testAnOccasionRowIsTitledByItsHeadlineElseItsNameAndOpensItsOccasion()
    h = libraryHome({
        rows: [
            { kind: "occasion", occasion: { id: uid(7), name: "Christmas", headline: "Ho, Ho, Ho!" }, entries: [homeItem(1)] }
            { kind: "occasion", occasion: { id: uid(8), name: "Halloween" }, entries: [homeItem(2)] }
            { kind: "occasion", occasion: { id: uid(9), name: "Easter", headline: "  " }, entries: [homeItem(3)] }
        ]
    })
    assertEqual([h.rows[0].title, h.rows[1].title, h.rows[2].title], ["Ho, Ho, Ho!", "Halloween", "Easter"])
    assertEqual(h.rows[0].occasion.id, uid(7))
end sub

sub testGetHomeAsksForTheDeviceDate()
    assertEqual(apiRequest("getHome", { profileId: uid(3) }, { date: "2026-12-05" }).path, "/api/v2/profiles/" + uid(3) + "/home?date=2026-12-05")
end sub

sub testSortByTitle()
    list = librarySort([{ parsedTitle: "b" }, { parsedTitle: "A", metadata: { title: "c" } }, { parsedTitle: "a" }], "title")
    assertEqual([itemTitle(list[0]), itemTitle(list[1]), itemTitle(list[2])], ["a", "b", "c"])
end sub

sub testSortByTitleFilesByTheServersSortTitle()
    items = [{ id: 1, parsedTitle: "The Matrix", sortTitle: "Matrix" }, { id: 2, parsedTitle: "A Quiet Place", sortTitle: "quiet Place" }, { id: 3, parsedTitle: "Die Hard", sortTitle: "Die Hard" }, { id: 4, parsedTitle: "2001", sortTitle: "2001" }, { id: 5, parsedTitle: "Brazil" }]
    assertEqual(ids(librarySort(items, "title")), [4, 5, 3, 1, 2], "digits first, then D, M, Q ignoring case; no sortTitle sorts by the title")
end sub

sub testSortByTitleOrdersDigitRunsByValue()
    items = [{ id: 1, sortTitle: "10 Things" }, { id: 2, sortTitle: "2 Fast" }, { id: 3, sortTitle: "Apollo 13" }, { id: 4, sortTitle: "apollo 2" }, { id: 5, sortTitle: "100 Hits" }, { id: 6, sortTitle: "Area 51 Part 02" }, { id: 7, sortTitle: "Area 51 Part 1" }]
    assertEqual(ids(librarySort(items, "title")), [2, 1, 5, 4, 3, 7, 6], "2 before 10 before 100; 02 after 1")
    assertEqual(libraryTitleKey("Heat"), "heat", "no digits: lowercased only")
    assertEqual(libraryTitleKey("01"), libraryTitleKey("1"), "leading zeros do not count")
end sub

sub testSortByYearNewestFirst()
    list = librarySort([{ id: 1, parsedTitle: "a", parsedYear: 1995 }, { id: 2, parsedTitle: "b" }, { id: 3, parsedTitle: "c", parsedYear: 2024 }], "year")
    assertEqual(ids(list), [3, 1, 2])
end sub

sub testReleasedReadsTheReleaseDatesYearWithoutAParsedYear()
    items = [{ id: "a", parsedTitle: "a", parsedYear: 1999 }, { id: "b", parsedTitle: "b", metadata: { releaseDate: "2001-01-01" } }, { id: "c", parsedTitle: "c", metadata: {} }]
    assertEqual(ids(librarySort(items, "year")), ["b", "a", "c"])
end sub

sub testTiesFallToTheNewestAddedThenTheIdAsOnApple()
    early = "2026-01-01T00:00:00.000Z"
    late = "2026-03-01T00:00:00.000Z"
    items = [{ id: "1", parsedTitle: "Same", parsedYear: 2000, addedAt: early }, { id: "3", parsedTitle: "Same", parsedYear: 2000, addedAt: late }, { id: "2", parsedTitle: "Same", parsedYear: 2000, addedAt: late }]
    assertEqual(ids(librarySort(items, "year")), ["3", "2", "1"], "newest added first, then the greater id")
    assertEqual(ids(librarySort(items, "year", {}, {}, true)), ["1", "2", "3"], "reversed whole")
    assertEqual(ids(librarySort(items, "added")), ["3", "2", "1"])
    assertEqual(ids(librarySort(items, "title")), ["1", "2", "3"], "the lesser id first")
    assertEqual(ids(librarySort(items, "title", {}, {}, true)), ["3", "2", "1"])
    states = { "1": { watched: true, positionMs: 0, lastPlayedAt: early }, "2": { watched: true, positionMs: 0, lastPlayedAt: early } }
    assertEqual(ids(librarySort(items, "watched", states)), ["2", "1", "3"], "never played last, ordered among themselves")
    undated = [{ id: "1", parsedTitle: "a", addedAt: early }, { id: "2", parsedTitle: "a", addedAt: late }, { id: "4", parsedTitle: "a", parsedYear: 1990, addedAt: early }]
    assertEqual(ids(librarySort(undated, "year")), ["4", "2", "1"])
    assertEqual(ids(librarySort(undated, "year", {}, {}, true)), ["4", "1", "2"], "undated still last")
end sub

sub testAReversedSortRunsBackwardsWithRowsLackingItsValueStillLast()
    items = [{ id: 1, parsedTitle: "b", parsedYear: 1995 }, { id: 2, parsedTitle: "c" }, { id: 3, parsedTitle: "a", parsedYear: 2024 }, { id: 4, parsedTitle: "d" }]
    assertEqual(ids(librarySort(items, "title", {}, {}, true)), [4, 2, 1, 3], "Z to A")
    assertEqual(ids(librarySort(items, "year", {}, {}, true)), [1, 3, 2, 4], "oldest first; undated last")
    states = { "1": { watched: true, positionMs: 0, lastPlayedAt: "2025-01-01T00:00:00Z" }, "3": { watched: true, positionMs: 0, lastPlayedAt: "2025-03-01T00:00:00Z" } }
    assertEqual(ids(librarySort(items, "watched", states, {}, true)), [1, 3, 2, 4], "least recently first; never played last")
end sub

sub testAServerSortedListReversedKeepsRowsLackingTheSortsValueLast()
    videos = [{ id: 1, lastPlayedAt: "2025-03-01T00:00:00Z" }, { id: 2, lastPlayedAt: "2025-01-01T00:00:00Z" }, { id: 3 }, { id: 4 }]
    assertEqual(ids(libraryReversed(videos, "played")), [2, 1, 3, 4])
    assertEqual(ids(libraryReversed(videos, "title")), [4, 3, 2, 1], "a sort every row has a value for")
    assertEqual(ids(libraryReversed([{ id: 1, year: 2024 }, { id: 2 }], "year")), [1, 2])
    assertEqual(ids(libraryReversed([{ id: 1, durationMs: 9 }, { id: 2 }], "length")), [1, 2])
    assertEqual(ids(libraryReversed([{ id: 1, lastVideoOn: "2025-01-01" }, { id: 2 }], "latest")), [1, 2])
end sub

sub testSortByLastWatchedReadsAShowsProgress()
    states = { "1": { watched: true, positionMs: 0, lastPlayedAt: "2025-01-01T00:00:00Z" } }
    progress = { "2": { showId: 2, seasons: 1, episodes: 2, unwatched: 1, inProgress: false, lastPlayedAt: "2025-03-01T00:00:00Z" } }
    items = [{ id: 1, kind: "movie", parsedTitle: "a" }, { id: 3, kind: "movie", parsedTitle: "c" }, { id: 2, kind: "show", parsedTitle: "b" }]
    assertEqual(ids(librarySort(items, "watched", states, progress)), [2, 1, 3])
end sub

sub testStoredSortIsOneOfTheGridsOrRecentlyAdded()
    assertEqual(librarySorts(), ["added", "title", "year", "watched"])
    assertEqual(libraryStoredSort("year"), "year")
    assertEqual(libraryStoredSort(""), "added", "none stored yet")
    assertEqual(libraryStoredSort("rating"), "added", "a sort the grid no longer offers")
end sub

function ids(items as object) as object
    out = []
    for each i in items
        out.Push(i.id)
    end for
    return out
end function

sub testTheSortMenuEndsWithReverseOrderBoxedWhileReversed()
    options = librarySortOptions([["added", "Recently added"], ["title", "Title"]], "title", true)
    assertEqual(labels(options), ["Recently added", "Title", "Reverse order"])
    assertEqual([options[0].checked, options[1].checked, options[1].rule, options[2].id, options[2].box], [false, true, true, "reverse", true])
    assertEqual(librarySortOptions([["title", "Title"]], "title", false)[1].box, false)
end sub

sub testReverseOrderTurnsTheSortAroundAndAnotherSortStartsInItsDefaultDirection()
    options = librarySortOptions([["added", "Recently added"], ["title", "Title"]], "title", false)
    assertEqual(librarySortChoice(options[2], "title", false), { sort: "title", reversed: true })
    assertEqual(librarySortChoice(options[2], "title", true), { sort: "title", reversed: false })
    assertEqual(librarySortChoice(options[0], "title", true), { sort: "added", reversed: false }, "another sort")
    assertEqual(librarySortChoice(options[1], "title", true), { sort: "title", reversed: true }, "the same sort")
end sub

sub testVideosHaveNoOldestSinceItIsNewestReversed()
    for each view in ["albums", "songs", "videos", "channels"]
        for each s in libraryMediaSorts(view)
            assertTrue(s[0] <> "oldest", view)
        end for
    end for
    assertEqual(libraryMediaSorts("videos")[0], ["newest", "Newest"], "the default first")
    assertEqual(libraryMediaSorts("artists"), [], "none")
end sub

sub testAReversedListingLoadsWholeUnlessTheServerSortsItThatWay()
    assertEqual(libraryMediaQuery("newest", true, {}), { query: { sort: "oldest" }, reversed: false, max: 400 }, "Newest reversed is the server's Oldest")
    assertEqual(libraryMediaQuery("title", true, {}), { query: { sort: "title" }, reversed: true, max: 0 })
    assertEqual(libraryMediaQuery("newest", false, {}), { query: { sort: "newest" }, reversed: false, max: 400 }, "two server pages first; scrolling loads the rest")
    assertEqual(libraryMediaQuery(invalid, false, {}).query, {}, "no sort")
end sub

sub testAServerThatTakesADirectionAndFavoritesPagesAReversedOrFavoriteListing()
    both = { order: true, favorite: true }
    assertEqual(libraryMediaQuery("title", true, {}, invalid, both), { query: { sort: "title", order: "desc" }, reversed: false, max: 400 }, "A to Z reversed")
    assertEqual(libraryMediaQuery("year", true, {}, invalid, both), { query: { sort: "year", order: "asc" }, reversed: false, max: 400 }, "largest first reversed")
    assertEqual(libraryMediaQuery("newest", true, {}, invalid, both), { query: { sort: "oldest" }, reversed: false, max: 400 }, "Newest reversed stays Oldest")
    assertEqual(libraryMediaQuery("added", false, { favorites: true }, 650, both), { query: { sort: "added", favorite: true }, reversed: false, max: 651 }, "favorites page to the tile kept")
    assertEqual(libraryMediaQuery("title", true, { favorites: true }, invalid, both), { query: { sort: "title", order: "desc", favorite: true }, reversed: false, max: 400 })
    assertEqual(libraryMediaQuery("title", false, {}, invalid, both).query, { sort: "title" }, "forward sends no direction")
end sub

sub testAServerThatTakesOnlyOneOfThemLoadsTheOtherWhole()
    assertEqual(libraryMediaQuery("title", true, { favorites: true }, invalid, { order: true, favorite: false }), { query: { sort: "title", order: "desc" }, reversed: false, max: 0 }, "favorites kept here")
    assertEqual(libraryMediaQuery("title", true, { favorites: true }, invalid, { order: false, favorite: true }), { query: { sort: "title", favorite: true }, reversed: true, max: 0 }, "reversed here")
    assertEqual(libraryMediaQuery("title", true, {}, invalid, { order: false, favorite: true }).max, 0)
    assertEqual(libraryMediaQuery("title", false, { favorites: true }, invalid, { order: true, favorite: false }).query, { sort: "title" }, "no favorite parameter to a server that lacks it")
end sub

sub testAReversedSortAsksTheOppositeOfItsOwnDirection()
    for each sort in ["year", "added", "popular", "latest", "length", "played"]
        assertEqual(libraryReverseOrder(sort), "asc", sort)
    end for
    for each sort in ["title", "artist", "album", "channel"]
        assertEqual(libraryReverseOrder(sort), "desc", sort)
    end for
end sub

sub testAReloadLoadsRowsUpToTheTileItKeepsInFocus()
    assertEqual(libraryMediaQuery("newest", false, {}, 399).max, 400, "the first pages reach it")
    assertEqual(libraryMediaQuery("newest", false, {}, 650).max, 651, "past them, rows to it")
    assertEqual(libraryMediaQuery("title", true, {}, 650).max, 0, "a reversed list loads whole")
    assertEqual(libraryMediaQuery("added", false, { favorites: true }, 650).max, 0, "as Favorites does")
end sub

sub testEveryVideoIsSomeChannelsSoTheChannelsCountThemAll()
    assertEqual(libraryVideoCount([{ videoCount: 3 }, { videoCount: 0 }, { videoCount: 9 }]), 12)
    assertEqual(libraryVideoCount([]), 0)
end sub

sub testFavoritesKeepsOnlyTheListsOwnKindFromEveryPage()
    assertEqual(libraryMediaQuery("added", false, { favorites: true }).max, 0)
    kinds = []
    for each view in ["albums", "artists", "songs", "channels", "videos"]
        kinds.Push(libraryFavoriteKind(view))
    end for
    assertEqual(kinds, ["album", "artist", "song", "channel", "video"])
end sub

sub testYouTubesFiltersAskForVideosByTheirOwnNames()
    q = libraryVideoQuery({ sort: "newest" }, { unwatched: true }, uid(9))
    assertEqual(q, { channelId: uid(9), sort: "newest", unwatched: true })
    assertTrue(Instr(1, FormatJson(q), """unwatched"":true") > 0, "spelled as the spec spells it")
    assertEqual(libraryVideoQuery({}, { progress: true }, invalid), {}, "In progress is no filter any more")
    assertEqual(libraryVideoQuery({}, {}, invalid), {}, "nothing on")
    assertEqual(libraryVideoQuery({}, { favorites: true }, invalid), {}, "Favorites is the app's own")
end sub

sub testUnwatchedCountsEpisodesWithoutAWatchedState()
    states = { "11": { watched: true, positionMs: 0 }, "12": { watched: false, positionMs: 900 } }
    assertEqual(libraryUnwatched([11, 12, 13], states), 2)
    assertEqual(libraryUnwatched([], states), 0)
end sub

sub testFilterMoviesByTheirOwnState()
    states = { "1": { watched: true, positionMs: 0 }, "2": { watched: false, positionMs: 5000 } }
    movies = [{ id: 1, kind: "movie" }, { id: 2, kind: "movie" }, { id: 3, kind: "movie" }]
    assertEqual(ids(libraryFilter(movies, {}, states, {})), [1, 2, 3], "no filter")
    assertEqual(ids(libraryFilter(movies, { unwatched: true }, states, {})), [2, 3])
    assertEqual(ids(libraryFilter(movies, { progress: true }, states, {})), [1, 2, 3], "In progress is no filter any more")
end sub

sub testFilterShowsByTheirUnwatchedEpisodes()
    progress = { "1": { showId: 1, seasons: 1, episodes: 2, unwatched: 1, inProgress: true }, "2": { showId: 2, seasons: 1, episodes: 1, unwatched: 0, inProgress: false } }
    shows = [{ id: 1, kind: "show" }, { id: 2, kind: "show" }, { id: 3, kind: "show" }]
    assertEqual(ids(libraryFilter(shows, { unwatched: true }, {}, progress)), [1], "a show without progress counts for nothing")
end sub

sub testStandingOfAMovieAndAShow()
    states = { "1": { watched: false, positionMs: 900, lastPlayedAt: "2025-01-01T00:00:00Z" } }
    progress = { "2": { showId: 2, seasons: 3, episodes: 24, unwatched: 5, inProgress: false, lastPlayedAt: "2025-02-01T00:00:00Z" } }
    m1 = libraryStanding({ id: 1, kind: "movie" }, states, progress)
    assertEqual([m1.unwatched, m1.inProgress, m1.lastPlayedAt], [1, true, "2025-01-01T00:00:00Z"])
    m3 = libraryStanding({ id: 3, kind: "movie" }, states, progress)
    assertEqual([m3.unwatched, m3.inProgress, m3.lastPlayedAt], [1, false, ""])
    s2 = libraryStanding({ id: 2, kind: "show" }, states, progress)
    assertEqual([s2.unwatched, s2.inProgress, s2.lastPlayedAt], [5, false, "2025-02-01T00:00:00Z"])
    s4 = libraryStanding({ id: 4, kind: "show" }, states, progress)
    assertEqual([s4.unwatched, s4.inProgress, s4.lastPlayedAt], [0, false, ""])
end sub

sub testFilterForAnAudienceByTheServersShownAudience()
    items = [{ id: 1, kind: "movie", shownAudience: "kids" }, { id: 2, kind: "movie", shownAudience: "adults" }, { id: 3, kind: "movie", shownAudience: "everyone" }, { id: 4, kind: "show", shownAudience: "kids", kidsContent: false }, { id: 5, kind: "show" }]
    assertEqual(ids(libraryFilter(items, {}, {}, {})), [1, 2, 3, 4, 5], "Anyone filters nothing")
    assertEqual(ids(libraryFilter(items, { audience: "adults" }, {}, {})), [2])
    assertEqual(ids(libraryFilter(items, { audience: "everyone" }, {}, {})), [3])
    assertEqual(ids(libraryFilter(items, { audience: "kids" }, {}, {})), [1, 4], "the audience, not kidsContent")
end sub

sub testFiltersCombineSoEachOneOnMustHold()
    states = { "1": { watched: true, positionMs: 0 }, "2": { watched: false, positionMs: 5000 } }
    items = [{ id: 1, kind: "movie", shownAudience: "kids" }, { id: 2, kind: "movie", shownAudience: "kids" }, { id: 3, kind: "movie", shownAudience: "adults" }, { id: 4, kind: "movie", shownAudience: "kids" }]
    favorites = { "2": true, "3": true, "4": true }
    assertEqual(ids(libraryFilter(items, { unwatched: true, audience: "kids" }, states, {}, favorites)), [2, 4])
    assertEqual(ids(libraryFilter(items, { unwatched: true, audience: "kids", favorites: true }, states, {}, favorites)), [2, 4])
    assertEqual(ids(libraryFilter(items, { unwatched: true, favorites: true }, states, {}, favorites)), [2, 3, 4])
    assertEqual(ids(libraryFilter(items, { unwatched: true, favorites: true, audience: "kids" }, states, {}, favorites)), [2, 4])
    assertEqual(ids(libraryFilter(items, { unwatched: true, favorites: true }, states, {}, { "1": true })), [], "the one watched is not unwatched")
end sub

sub testKidsChipAsksTheServerOnlyWhileKidsContentIsHidden()
    assertEqual(libraryKidsOnly({ audience: "kids" }, true), true, "hide on, Kids")
    assertEqual(libraryKidsOnly({ audience: "kids", unwatched: true }, true), true, "with another filter")
    assertEqual(libraryKidsOnly({ audience: "kids" }, false), false, "hide off filters the loaded list")
    assertEqual(libraryKidsOnly({ audience: "adults" }, true), false, "Adults is in the unfiltered listing")
    assertEqual(libraryKidsOnly({ audience: "everyone" }, true), false, "Everyone is in the unfiltered listing")
    assertEqual(libraryKidsOnly({}, true), false, "hide on without the filter")
    assertEqual(libraryKidsOnly({ unwatched: true }, true), false)
end sub

sub testEveryTabShowsUntilTheServerHasAnswered()
    assertEqual(libraryTabs(invalid), ["home", "tv", "movies", "music", "youtube", "search"])
end sub

sub testTabsFollowTheKindsOfLibraryTheServerHas()
    assertEqual(libraryTabs(["music", "movies", "movies"]), ["home", "movies", "music", "search"])
    assertEqual(libraryTabs([]), ["home", "search"], "no library")
end sub

sub testEachTabOpensItsViewWithTheKindItLoads()
    assertEqual(libraryTabView("home"), { view: "HomeView", kind: invalid })
    assertEqual(libraryTabView("search"), { view: "SearchView", kind: invalid })
    assertEqual(libraryTabView("tv"), { view: "GridView", kind: "show" })
    assertEqual(libraryTabView("movies"), { view: "GridView", kind: "movie" })
    assertEqual(libraryTabView("music"), { view: "MediaView", kind: "music" })
    assertEqual(libraryTabView("youtube"), { view: "MediaView", kind: "youtube" })
end sub

sub testLibraryKindsFollowTheItemOrContainerKind()
    expected = { movie: "movies", collection: "movies", show: "tv", season: "tv", episode: "tv", artist: "music", album: "music", song: "music", video: "youtube", channel: "youtube" }
    for each k in expected
        assertEqual(libraryKindOf(k), expected[k], k)
    end for
    assertEqual(libraryKindOf("playlist"), invalid)
end sub

sub testAKidHasPlaylistsOnceOneIsShared()
    assertEqual(ids(libraryBar("music", false, "songs").views), ["albums", "artists", "songs", "stations"], "none shared")
    assertEqual(ids(libraryBar("music", false, "songs", true).views), ["albums", "artists", "songs", "playlists", "stations"], "shared")
    assertEqual(ids(libraryBar("show", false, "library").views), ["library", "stations"], "none shared")
    assertEqual(ids(libraryBar("movie", false, "library", true).views), ["library", "collections", "playlists", "stations"], "shared")
    assertEqual(ids(libraryBar("music", true, "songs", false).views), ["albums", "artists", "songs", "playlists", "stations"], "an adult always")
end sub

sub testSearchSectionsHoldTheNonEmptyLists()
    r = { movies: [{ id: 1 }], shows: [], episodes: [{ id: 2 }], people: [{ id: 5 }], artists: [{ id: 6 }], albums: [{ id: 7 }], songs: [{ id: 3 }], channels: [{ id: 8 }], videos: [{ id: 4 }] }
    s = searchSections(r)
    titles = []
    for each x in s
        titles.Push(x.title)
    end for
    assertEqual(titles, ["Movies", "TV", "Songs", "Albums", "Artists", "Videos", "Channels", "People"])
    assertEqual(s[7].kind, "people")
    assertEqual(s[1].items.Count(), 1)
    assertEqual(searchSections({ movies: [], shows: [], episodes: [], people: [], artists: [], albums: [], songs: [], channels: [], videos: [] }).Count(), 0)
end sub

sub testSearchSectionsJoinEpisodesThenShows()
    r = { movies: [], shows: [{ id: 1 }], episodes: [{ id: 2 }, { id: 3 }], people: [], artists: [], albums: [], songs: [], channels: [], videos: [] }
    s = searchSections(r)
    assertEqual(s.Count(), 1)
    assertEqual([s[0].items[0].id, s[0].items[2].id], [2, 1])
end sub

function texts(items as object) as object
    out = []
    for each i in items
        out.Push(i.text)
    end for
    return out
end function

sub testTheLibraryFiltersAndCollectionsPlaylistsAndStationsDoNot()
    movies = libraryBar("movie", true, "library")
    assertEqual(texts(movies.views), ["Movies", "Collections", "Playlists", "Stations"])
    assertEqual(ids(movies.views), ["library", "collections", "playlists", "stations"])
    assertEqual([movies.view, texts(movies.filters), movies.pick], ["library", ["Unwatched", "Favorites"], "genre"])
    assertEqual(ids(movies.filters), ["unwatched", "favorites"])
    assertEqual([movies.audience, libraryBar("show", true, "library").audience], [true, true], "an adult chooses For")
    assertEqual([libraryBar("movie", true, "collections").audience, libraryBar("music", true, "albums").audience, libraryBar("youtube", true, "videos").audience], [false, false, false])
    assertEqual(ids(libraryAudiences()), ["adults", "everyone", "kids"])
    kid = libraryBar("movie", false, "library", true)
    assertEqual([texts(kid.views), ids(kid.filters), kid.pick], [["Movies", "Collections", "Playlists", "Stations"], ["unwatched", "favorites"], "genre"], "shared playlists for a kid")
    assertEqual(kid.audience, false, "no For for a kid")
    shows = libraryBar("show", true, "stations")
    assertEqual([texts(shows.views), shows.view, shows.filters, shows.pick], [["Shows", "Playlists", "Stations"], "stations", [], ""], "the order is the content")
    for each view in ["collections", "playlists"]
        bar = libraryBar("movie", true, view)
        assertEqual([bar.filters, bar.pick], [[], ""], view)
    end for
end sub

sub testFavoritesIsAFilterNeverATabOrAView()
    assertTrue(not libraryHas(libraryTabs(invalid), "favorites"), "a tab")
    for each screen in ["movie", "show", "music", "youtube"]
        for each v in libraryBar(screen, true, "", true).views
            assertTrue(v.id <> "favorites", screen)
        end for
    end for
    assertEqual(texts(libraryBar("movie", true, "library").filters).Peek(), "Favorites")
end sub

sub testMusicAndYouTubeListsHaveTheirOwnFilters()
    music = libraryBar("music", true, "songs")
    assertEqual([texts(music.views), music.view, texts(music.filters), music.pick], [["Albums", "Artists", "Songs", "Playlists", "Stations"], "songs", ["Favorites"], "genre"])
    assertEqual(ids(music.views), ["albums", "artists", "songs", "playlists", "stations"])
    for each view in ["albums", "artists"]
        bar = libraryBar("music", true, view)
        assertEqual([ids(bar.filters), bar.pick], [["favorites"], "genre"], view)
    end for
    for each view in ["playlists", "stations"]
        bar = libraryBar("music", true, view)
        assertEqual([bar.filters, bar.pick], [[], ""], view)
    end for
    videos = libraryBar("youtube", true, "videos")
    assertEqual([ids(videos.views), texts(videos.views)], [["videos", "channels", "playlists", "stations"], ["Videos", "Channels", "Playlists", "Stations"]])
    assertEqual(ids(libraryBar("youtube", false, "videos").views), ["videos", "channels", "stations"], "no playlists unless shared")
    assertEqual(ids(libraryBar("youtube", false, "videos", true).views), ["videos", "channels", "playlists", "stations"], "shared")
    assertEqual([texts(videos.filters), videos.pick], [["Unwatched", "Favorites"], "channel"])
    channels = libraryBar("youtube", false, "channels")
    assertEqual([ids(channels.filters), channels.pick], [["unwatched", "favorites"], ""])
end sub

sub testFilterLabelSaysWhatIsOn()
    filters = libraryBar("movie", true, "library").filters
    assertEqual(libraryFilterText(filters, {}, invalid), "None")
    assertEqual(libraryFilterText(filters, { unwatched: true }, "Comedy"), "Unwatched · Comedy")
    assertEqual(libraryFilterText(filters, { audience: "kids", unwatched: true }, invalid), "Unwatched · Kids", "the menu's order")
    assertEqual(libraryFilterText(filters, { audience: "everyone", unwatched: true }, "Comedy"), "Unwatched · Everyone · Comedy", "For before the pick")
    assertEqual(libraryFilterText(filters, { audience: "adults" }, invalid), "Adults")
    assertEqual(libraryFilterText(filters, {}, "Drama"), "Drama")
end sub

function cuts() as object
    return [
        { id: 31, name: "Standard", isDefault: true, runtimeMs: 7920000, copies: [{ mediaFileId: 301, quality: "1080p" }] }
        { id: 32, name: "Extended", isDefault: false, runtimeMs: 13680000, copies: [{ mediaFileId: 302, quality: "4K" }, { mediaFileId: 303, quality: "1080p" }] }
    ]
end function

sub testPreselectedEditionHoldsTheSavedPositionElseTheDefault()
    assertEqual(libraryPreselectedEdition(cuts(), { watched: false, positionMs: 60000, editionId: 32 }).id, 32, "the position's edition")
    assertEqual(libraryPreselectedEdition(cuts(), invalid).id, 31, "never played")
    assertEqual(libraryPreselectedEdition(cuts(), { watched: true, positionMs: 0, editionId: 32 }).id, 31, "watched holds no position")
    assertEqual(libraryPreselectedEdition(cuts(), { watched: false, positionMs: 60000 }).id, 31, "a position without an edition is the default's")
    assertEqual(libraryPreselectedEdition(cuts(), { watched: false, positionMs: 60000, editionId: 99 }).id, 31, "an edition gone from the title")
    assertEqual(libraryPreselectedEdition(invalid, invalid), invalid, "no editions")
end sub

sub testResumeIsOfferedOnlyOnTheEditionHoldingThePosition()
    standard = cuts()[0]
    extended = cuts()[1]
    onExtended = { watched: false, positionMs: 60000, editionId: 32 }
    assertTrue(libraryResumes(onExtended, extended), "its own edition")
    assertTrue(not libraryResumes(onExtended, standard), "another edition starts from the beginning")
    assertTrue(libraryResumes({ watched: false, positionMs: 60000 }, standard), "no edition named is the default's")
    assertTrue(not libraryResumes({ watched: false, positionMs: 60000 }, extended))
    assertTrue(libraryResumes(onExtended, invalid), "one edition: as before")
    assertTrue(not libraryResumes({ watched: true, positionMs: 0, editionId: 32 }, extended), "nothing to resume")
    assertTrue(not libraryResumes(invalid, extended))
end sub

sub testEditionLabelReadsNameRuntimeAndCopies()
    assertEqual(libraryEditionLabel(cuts()[1]), "Extended · 3h 48m · 4K, 1080p")
    assertEqual(libraryEditionLabel(cuts()[0]), "Standard · 2h 12m · 1080p")
    assertEqual(libraryEditionLabel({ name: "Director's Cut", copies: [{ mediaFileId: 1 }, { mediaFileId: 2, quality: "1080p" }, { mediaFileId: 3, quality: "1080p" }] }), "Director's Cut · 1080p", "no runtime, a copy without video, a quality named once")
    assertEqual(libraryEditionLabel({ name: "Theatrical", copies: [] }), "Theatrical")
end sub

sub testCollectionStepIsTheServersElseFromItsCounts()
    assertEqual(libraryCollectionStep({ movieCount: 3, unwatchedCount: 3, inProgress: false, watchStep: 15 }), 15, "the server's step over the counts")
    assertEqual(libraryCollectionStep({ movieCount: 3, unwatchedCount: 3, inProgress: false }), 0, "an older server: unwatched")
    assertEqual(libraryCollectionStep({ movieCount: 3, unwatchedCount: 1, inProgress: false }), 50, "an older server: partly")
    assertEqual(libraryCollectionStep({ movieCount: 3, unwatchedCount: 0, inProgress: false }), 100, "an older server: watched")
    assertEqual(libraryCollectionStep({ movieCount: 3 }), -1, "counts unknown")
end sub

sub testEditionFileIsItsFirstCopyElseTheItemsFirst()
    files = [{ id: 301 }, { id: 303 }, { id: 302 }]
    assertEqual(libraryEditionFile(files, cuts()[1]).id, 302, "the tallest copy of the chosen cut")
    assertEqual(libraryEditionFile(files, invalid).id, 301, "no edition chosen: as before")
    assertEqual(libraryEditionFile(files, { id: 33, copies: [] }).id, 301, "a cut without files")
    assertEqual(libraryEditionFile([], cuts()[0]), invalid)
end sub

sub testAFactRowOpensAMenuForEditionsAndForMoreThanOneAudioTrack()
    assertEqual([libraryFactMenu("Edition", 0), libraryFactMenu("Audio", 2)], [true, true])
    assertEqual([libraryFactMenu("Audio", 1), libraryFactMenu("Subtitles", 3), libraryFactMenu("Video", 2)], [false, false, false])
end sub

sub testTheAudioMenuListsTheFilesTracksWithTheOnePlayingChecked()
    english = { id: uid(5), kind: "audio", language: "eng", codec: "eac3", channels: 6 }
    french = { id: uid(6), kind: "audio", language: "fre", codec: "aac", channels: 2 }
    tracks = libraryAudioTracks({ tracks: [{ id: uid(4), kind: "video" }, english, { id: uid(7), kind: "subtitle" }, french] })
    assertEqual(tracks, [english, french])
    assertEqual(libraryAudioTracks(invalid), [], "no file")
    options = libraryAudioOptions(tracks, french)
    assertEqual(labels(options), ["English · 5.1", "French · Stereo"])
    assertEqual([options[0].checked, options[1].checked], [false, true])
    assertEqual(libraryAudioOptions(tracks, invalid)[0].checked, false, "none known playing")
end sub

sub testThePlayersFileIsTheOneTheStreamNames()
    files = [{ id: 301 }, { id: 303 }, { id: 302 }]
    assertEqual(libraryEditionFile(files, cuts()[1], 303).id, 303, "the copy the server plays, not the cut's first")
    assertEqual(libraryEditionFile(files, invalid, 303).id, 303, "the default cut's copy, not the item's first file")
    assertEqual(libraryEditionFile(files, cuts()[1], invalid).id, 302, "a stream that names no file")
    assertEqual(libraryEditionFile(files, cuts()[1], 999).id, 302, "a file the listing lacks")
end sub

sub testProgressLineOfAVideoWithoutADuration()
    video = { video: true, item: { title: "V", channelTitle: "Chan" }, state: { positionMs: 540000 } }
    assertEqual(libraryProgressLine(video), "Chan", "no duration: the channel alone")
    video.item.durationMs = 1080000
    assertEqual(libraryProgressLine(video), "Chan · 9m left")
    assertEqual(libraryRuntimeOf(video), 18)
end sub

' An ItemRelated as the server sends it: two collections of other films
' and a franchise neighbor on each side.
function relatedAnswer() as object
    text = "{""collections"":[{""collection"":{""id"":1,""name"":""The Lord of the Rings""},""items"":[{""id"":11,""kind"":""movie"",""parsedTitle"":""a"",""metadata"":{""title"":""The Fellowship of the Ring""}},{""id"":13,""kind"":""movie"",""parsedTitle"":""c"",""metadata"":{""title"":""The Return of the King""}}]},{""collection"":{""id"":2,""name"":""Favorites""},""items"":[{""id"":21,""kind"":""movie"",""parsedTitle"":""The Hobbit""}]}],"
    text = text + """previous"":{""id"":11,""kind"":""movie"",""parsedTitle"":""a"",""metadata"":{""title"":""The Fellowship of the Ring""}},""next"":{""id"":13,""kind"":""movie"",""parsedTitle"":""c"",""metadata"":{""title"":""The Return of the King""}}}"
    return apiResult(200, text).data
end function

sub testRelatedIsOneShelfPerCollectionInOrder()
    shelves = []
    for each s in libraryRelated(relatedAnswer())
        ids = []
        for each item in s.items
            ids.Push(item.id)
        end for
        shelves.Push([s.collection.name, ids])
    end for
    assertEqual(shelves, [["The Lord of the Rings", [11, 13]], ["Favorites", [21]]])
end sub

sub testRelatedIsEmptyUntilAnAnswerAndWhenItIsEmpty()
    assertEqual(libraryRelated(invalid), [], "loading or failed")
    assertEqual(libraryRelated(apiResult(200, "{""collections"":[]}").data), [], "empty")
end sub

sub testNeighborsAreTheNextFilmThenThePreviousEachOpenedInPlace()
    n = libraryNeighbors(relatedAnswer(), "2026-12-11")
    assertEqual(n.Count(), 2)
    assertEqual([n[0].id, n[0].heading, n[0].title, n[0].item.id], ["next", "Next film", "The Return of the King", 13])
    assertEqual([n[1].id, n[1].heading, n[1].title, n[1].item.id], ["previous", "Previous film", "The Fellowship of the Ring", 11])
    assertEqual(n[0].artWidth, 90, "a film's poster is upright")
    assertEqual(n[0].navigate.to, "details")
    assertTrue(n[0].navigate.replace and n[1].navigate.replace, "replace the page rather than stack one")
end sub

sub testNeighborsOfAnEpisodeAreEpisodes()
    text = "{""collections"":[],""next"":{""id"":40,""kind"":""episode"",""parsedTitle"":""Pilot"",""seasonNumber"":2,""episodeNumber"":1,""metadata"":{""overview"":""It starts."",""runtimeMinutes"":28}}}"
    n = libraryNeighbors(apiResult(200, text).data, "2026-12-11")
    assertEqual(n.Count(), 1, "no previous at the first episode")
    assertEqual([n[0].id, n[0].heading, n[0].title, n[0].line, n[0].text], ["next", "Next episode", "Pilot", "28m", "It starts."])
    assertEqual(n[0].artWidth, 240)
end sub

sub testNeighborsOfAVideoOpenVideoDetails()
    video = { id: "v1", title: "Older", channelTitle: "Chan", durationMs: 1080000 }
    n = libraryNeighbors({ previous: video }, "2026-12-11")
    assertEqual([n[0].id, n[0].heading, n[0].title, n[0].line, n[0].text], ["previous", "Previous video", "Older", "18m", ""])
    assertEqual(n[0].navigate, { to: "details", view: "VideoView", video: video, replace: true })
end sub

sub testNoNeighborsWithoutThem()
    assertEqual(libraryNeighbors(invalid, "2026-12-11"), [], "loading or failed")
    assertEqual(libraryNeighbors(apiResult(200, "{""collections"":[]}").data, "2026-12-11"), [], "neither")
end sub

sub testAnEntrysDetailsAreItsOwnTitlesNeverItsShows()
    episode = { item: { id: 40, kind: "episode" }, state: invalid, show: { id: 4, kind: "show" }, video: false }
    assertEqual(libraryDetailsRoute(episode), { to: "details", item: episode.item })
    movie = { item: { id: 11, kind: "movie" }, state: invalid, show: invalid, video: false }
    assertEqual(libraryDetailsRoute(movie), { to: "details", item: movie.item })
    clip = { item: { id: "v1" }, state: invalid, show: invalid, video: true }
    assertEqual(libraryDetailsRoute(clip), { to: "details", view: "VideoView", video: clip.item })
end sub

sub testAWashBrightensEachColorAndGlowsColorTwoLastFromTheBottomCenter()
    wash = libraryWash(["#1F6B45", "#B3263E", "#E0B252"], { strength: 200, brightness: 15, sharpness: 0, reach: 100 })
    assertEqual(washGlows(wash), [["0x418161FF", 480, 1536, 0, 0, "glow0.png"], ["0xE5BE6CFF", 480, 1536, 1920, 0, "glow0.png"], ["0xBE475BFF", 600, 1536, 960, 1080, "glow0.png"]])
end sub

sub testAWashCapsItsOpacityAtOneAndScalesItsRadiusByTheReach()
    wash = libraryWash(["#1F6B45", "#B3263E", "#E0B252"], { strength: 400, brightness: 0, sharpness: 40, reach: 140 })
    assertEqual(washGlows(wash), [["0x1F6B45FF", 960, 2150, 0, 0, "glow35.png"], ["0xE0B252FF", 960, 2150, 1920, 0, "glow35.png"], ["0xB3263EFF", 1000, 2150, 960, 1080, "glow35.png"]])
end sub

sub testAWashTakesTheGlowNearestItsSharpness()
    colors = ["#1F6B45", "#B3263E", "#E0B252"]
    for each c in [[17, "glow0.png"], [18, "glow35.png"], [52, "glow35.png"], [53, "glow70.png"], [70, "glow70.png"]]
        assertEqual(libraryWash(colors, { strength: 100, brightness: 0, sharpness: c[0], reach: 100 })[0].image, c[1], c[0].ToStr())
    end for
end sub

sub testAWashNeedsThreeValidColors()
    wash = { strength: 200, brightness: 15, sharpness: 0, reach: 100 }
    assertEqual(libraryWash(["#c8102e", "#00843d", "#ffd100"], { strength: 100, brightness: 0, sharpness: 0, reach: 100 })[0].color, "0xC8102EFF", "lowercase")
    assertEqual(libraryWash(["#C8102E", "#00843D"], wash).Count(), 0, "two")
    assertEqual(libraryWash([], wash).Count(), 0, "none")
    assertEqual(libraryWash(invalid, wash).Count(), 0, "absent")
    assertEqual(libraryWash(["#C8102E", "#00843D", "nope"], wash).Count(), 0, "one bad")
    assertEqual(libraryWash(["C8102E", "#00843D", "#FFD100"], wash).Count(), 0, "no hash")
    assertEqual(libraryWash(["#C8102E0", "#00843D", "#FFD100"], wash).Count(), 0, "long")
    assertEqual(libraryWash(["#C8102G", "#00843D", "#FFD100"], wash).Count(), 0, "not hex")
end sub

' Each glow as [color, opacity in thousandths, radius, x, y, image].
function washGlows(wash as object) as object
    out = []
    for each g in wash
        out.Push([g.color, Int(g.opacity * 1000 + 0.5), g.radius, g.x, g.y, g.image])
    end for
    return out
end function

sub testADetailsRowHoldsTheOtherMembersOfEachOccasionAndSkipsAnEmptyOne()
    active = [{ id: uid(7), name: "Christmas" }, { id: uid(8), name: "Halloween" }]
    rows = libraryOccasionRelated(active, [[{ id: uid(31) }, { id: uid(32) }], [{ id: uid(31) }]], uid(31))
    assertEqual(rows.Count(), 1)
    assertEqual(rows[0].collection.name, "Christmas")
    assertEqual(rows[0].items.Count(), 1)
    assertEqual(rows[0].items[0].id, uid(32))
end sub

sub testActiveOccasionsForATitleAskForItsId()
    r = apiRequest("listActiveOccasions", { profileId: uid(3) }, { date: "2026-12-05", itemId: uid(31) })
    assertEqual(r.path, "/api/v2/profiles/" + uid(3) + "/occasions?date=2026-12-05&itemId=" + uid(31))
end sub

sub testActiveOccasionsAskForTheDeviceDate()
    r = apiRequest("listActiveOccasions", { profileId: 3 }, { date: "2026-12-05" })
    assertEqual(r.path, "/api/v2/profiles/3/occasions?date=2026-12-05")
end sub

sub testGuestStarsAreTheFirstThreeCast()
    cast = [{ name: "C" }, { name: "D" }, { name: "E" }, { name: "F" }]
    assertEqual(libraryGuestLines(cast), [["Guest stars", "C, D, E"]])
    assertEqual(libraryGuestLines([{ name: "C" }]), [["Guest stars", "C"]])
    assertEqual(libraryGuestLines([]), [])
end sub

sub testSeasonCountLeavesOutSpecials()
    assertEqual(libraryRegularSeasons([{ seasonNumber: 0 }, { seasonNumber: 1 }, { seasonNumber: 2 }]), 2)
end sub

sub testSelectingANextUpEpisodePlaysItResumingItsEdition()
    never = { item: { id: 3, kind: "episode" }, state: invalid, video: false }
    assertEqual(libraryNextUpRoute(never), { to: "player", item: never.item, editionId: invalid })
    kept = { item: { id: 4, kind: "episode" }, state: { itemId: 4, editionId: 9, positionMs: 100 }, video: false }
    assertEqual(libraryNextUpRoute(kept), { to: "player", item: kept.item, editionId: 9 })
    clip = { item: { id: 5, title: "Clip" }, state: invalid, video: true }
    assertEqual(libraryNextUpRoute(clip), { to: "details", view: "VideoView", video: clip.item }, "a video keeps its details")
end sub

sub testResumeBarIsTheStartedTitlesWatchedFraction()
    movie = { id: 1, kind: "movie", metadata: { runtimeMinutes: 60 } }
    assertEqual(libraryResumeFraction({ item: movie, state: { watched: false, positionMs: 1800000 }, video: false }), 0.5, "started, not finished")
    assertEqual(libraryResumeFraction({ item: movie, state: { watched: true, positionMs: 0 }, video: false }), invalid, "finished")
    assertEqual(libraryResumeFraction({ item: movie, state: invalid, video: false }), invalid, "never played")
    assertEqual(libraryResumeFraction({ item: movie, state: { watched: false, positionMs: 4000000 }, video: false }), 1, "past its runtime")
    assertEqual(libraryResumeFraction({ item: { id: 2, kind: "movie" }, state: { watched: false, positionMs: 1000 }, video: false }), invalid, "runtime unknown")
    assertEqual(libraryResumeFraction({ item: { id: 3, kind: "show", metadata: { runtimeMinutes: 60 } }, state: { watched: false, positionMs: 1800000 }, video: false }), invalid, "a show resumes an episode, never itself")
end sub

sub testResumeBarFollowsTheEditionPlayWouldPlay()
    onExtended = { watched: false, positionMs: 6840000, editionId: 32 }
    movie = { id: 1, kind: "movie", metadata: { runtimeMinutes: 132 } }
    assertEqual(libraryResumeFraction({ item: movie, state: onExtended, video: false }, cuts()[1]), 0.5, "the edition's own runtime")
    assertEqual(libraryResumeFraction({ item: movie, state: onExtended, video: false }, cuts()[0]), invalid, "another edition starts from the beginning")
end sub

sub testResumeBarOfAYouTubeVideo()
    v = { id: 5, title: "Clip", watched: false, positionMs: 270000, durationMs: 1080000 }
    assertEqual(libraryResumeFraction({ item: v, state: v, video: true }), 0.25, "its own position and duration")
    v.positionMs = 0
    assertEqual(libraryResumeFraction({ item: v, state: v, video: true }), invalid, "not started")
    assertEqual(libraryResumeFraction({ item: { id: 6, positionMs: 1000 }, state: { positionMs: 1000 }, video: true }), invalid, "no duration")
end sub

' A draw that always takes the first of the rows left, so a shuffle's order
' is known.
function drawFirst(n as integer) as integer
    GetGlobalAA().draws.Push(n)
    return 0
end function

function episode(id as integer, season as integer, number as integer) as object
    return { id: id, kind: "episode", parsedTitle: "S0" + season.ToStr() + "E0" + number.ToStr(), metadata: { title: "Ep" + id.ToStr() }, seasonNumber: season, episodeNumber: number }
end function

sub testShuffleIsOneFlatOrderAcrossSeasonsWithSpecials()
    GetGlobalAA().draws = []
    eps = [episode(11, 1, 1), episode(12, 1, 2), episode(21, 2, 1), episode(1, 0, 1)]
    rows = libraryShuffle(eps, { parsedTitle: "Show" }, drawFirst)
    ids = []
    for each r in rows
        ids.Push(r.id)
    end for
    assertEqual(ids, [12, 21, 1, 11], "season 1 split up, the special among them")
    assertEqual(GetGlobalAA().draws, [4, 3, 2], "each row drawn from those not yet placed")
    assertEqual(rows[0].title, "Show · S1 E2 · Ep12", "the card names the episode as getUpNext does")
end sub

sub testShuffleSkipsOnlyTitlesWhoseFilesAreMissing()
    GetGlobalAA().draws = []
    movies = [{ id: 1, parsedTitle: "A" }, { id: 2, parsedTitle: "B", unavailable: true }, { id: 3, parsedTitle: "C", unavailable: false }]
    rows = libraryShuffle(movies, invalid, drawFirst)
    assertEqual(rows, [{ id: 3, title: "C" }, { id: 1, title: "A" }], "a movie's card names the movie")
end sub

sub testShuffleOfNothingOrOneTitle()
    GetGlobalAA().draws = []
    assertEqual(libraryShuffle([], invalid, drawFirst), [])
    assertEqual(libraryQueueNext([]), invalid, "no queue")
    assertEqual(libraryShuffle([{ id: 7, parsedTitle: "Only" }], invalid, drawFirst), [{ id: 7, title: "Only" }])
    assertEqual(GetGlobalAA().draws, [], "nothing to draw")
end sub

sub testADealSwapsEachPlaceFromTheEndWithADrawnOneInPlace()
    GetGlobalAA().draws = []
    items = [1, 2, 3, 4]
    libraryDeal(items, drawFirst)
    assertEqual(items, [2, 3, 4, 1])
    assertEqual(GetGlobalAA().draws, [4, 3, 2], "each place drawn from those not yet placed")
    GetGlobalAA().draws = []
    items = [7]
    libraryDeal(items, drawFirst)
    assertEqual(items, [7])
    assertEqual(GetGlobalAA().draws, [], "nothing to draw")
end sub

sub testTheRealDrawStaysInRange()
    for i = 1 to 200
        j = libraryDraw(3)
        if j < 0 or j > 2 then assertEqual(j, "0 to 2")
    end for
end sub

' The same rows play each from its start, in order, and stop after the last.
sub testAShuffledQueuePlaysEachRowFromItsStartToTheEnd()
    n = libraryQueueNext([{ id: 3, title: "C" }, { id: 1, title: "A" }])
    assertEqual(n.item.id, 3, "the first row")
    assertEqual(n.positionMs, 0, "from the start, not resumed")
    assertTrue(n.shuffle, "the player follows the queue, not getUpNext")
    assertEqual(n.title, "C", "the Up next card's title")
    n = libraryQueueNext(n.queue)
    assertEqual(n.item.id, 1, "the next row")
    assertEqual(n.positionMs, 0, "a later row from the start too")
    assertEqual(n.queue, [], "the last row")
    assertEqual(libraryQueueNext(n.queue), invalid, "nothing after it")
end sub

sub testAShuffledQueueHoldsAtMost200RowsAfterTheFirst()
    rows = []
    for i = 0 to 499
        rows.Push({ id: i, title: "T" })
    end for
    n = libraryQueueNext(rows)
    assertEqual(n.item.id, 0)
    assertEqual(n.queue.Count(), 200)
    assertEqual([n.queue[0].id, n.queue[199].id], [1, 200], "the next of them, in the dealt order")
end sub

sub testFavoritesFilterKeepsTheProfilesFavorites()
    movies = [{ id: uid(1), kind: "movie" }, { id: uid(2), kind: "movie" }, { id: uid(3), kind: "movie" }]
    favorites = libraryFavoriteIds([{ itemId: uid(3), kind: "movie", createdAt: "2026-01-02T00:00:00Z" }, { itemId: uid(1), kind: "movie", createdAt: "2026-01-01T00:00:00Z" }])
    assertEqual(ids(libraryFilter(movies, { favorites: true }, {}, {}, favorites)), [uid(1), uid(3)], "the grid's own order")
    assertEqual(ids(libraryFilter(movies, { favorites: true }, {}, {})), [], "none without favorites")
    assertEqual(ids(libraryFilter(movies, {}, {}, {}, favorites)).Count(), 3)
end sub

sub testTileCaptionFollowsTheStandard()
    progress = { "2": { showId: 2, seasons: 4 }, "3": { showId: 3, seasons: 1 } }
    assertEqual(libraryCaption({ id: 1, kind: "movie", parsedYear: 2024, metadata: { runtimeMinutes: 166 } }, progress), "2h 46m · 2024")
    assertEqual(libraryCaption({ id: 2, kind: "show", parsedYear: 2019, metadata: { runtimeMinutes: 58 } }, progress), "58m · 4 seasons")
    assertEqual(libraryCaption({ id: 3, kind: "show", parsedYear: 2019 }, progress), "1 season")
    assertEqual(libraryCaption({ id: 4, kind: "show", parsedYear: 2019 }, progress), "", "a show without progress has no count")
    episode = { id: 5, kind: "episode", seasonNumber: 4, episodeNumber: 1, metadata: { runtimeMinutes: 49, releaseDate: "2020-01-02" } }
    assertEqual(libraryCaption(episode, progress), "49m", "an episode out of context with no show known")
    assertEqual(libraryCaption(episode, progress, "Harbor Lights"), "49m · Harbor Lights", "no air date out of context")
    assertEqual(libraryCaption({ id: 6, kind: "episode", showId: 2, showTitle: "Silicon Valley", metadata: { runtimeMinutes: 28 } }, progress), "28m · Silicon Valley", "the show's name from the item itself")
end sub

sub testCollectionStatusFromItsCounts()
    assertEqual(libraryCollectionStatus({ movieCount: 3, unwatchedCount: 3, inProgress: false }), "UNWATCHED", "nothing watched, nothing in progress")
    assertEqual(libraryCollectionStatus({ movieCount: 3, unwatchedCount: 3, inProgress: true }), "PARTIAL", "one in progress")
    assertEqual(libraryCollectionStatus({ movieCount: 3, unwatchedCount: 1, inProgress: false }), "PARTIAL", "some watched")
    assertEqual(libraryCollectionStatus({ movieCount: 3, unwatchedCount: 0, inProgress: false }), "WATCHED", "all watched")
    assertEqual(libraryCollectionStatus({ movieCount: 3, unwatchedCount: 0, inProgress: true }), "WATCHED", "all watched, one with a leftover position")
    assertEqual(libraryCollectionStatus({ movieCount: 3 }), "", "counts unknown")
end sub

sub testNextUpLineAppendsTheLeftMarkerToTheStandard()
    episode = { id: 5, kind: "episode", metadata: { runtimeMinutes: 49 } }
    show = { parsedTitle: "Harbor Lights" }
    fresh = { video: false, item: episode, show: show, state: invalid }
    assertEqual(libraryNextUpLine(fresh, {}, "2026-11-14"), "49m · Harbor Lights")
    started = { video: false, item: episode, show: show, state: { positionMs: 27 * 60000 } }
    assertEqual(libraryNextUpLine(started, {}, "2026-11-14"), "49m · Harbor Lights · 22m left")
    clip = { title: "V", channelTitle: "Chan", durationMs: 18 * 60000, publishedOn: "2026-11-13" }
    assertEqual(libraryNextUpLine({ video: true, item: clip, state: { positionMs: 0 } }, {}, "2026-11-14"), "18m · yesterday · Chan", "not started: no marker")
    assertEqual(libraryNextUpLine({ video: true, item: clip, state: { positionMs: 540000 } }, {}, "2026-11-14"), "18m · yesterday · Chan · 9m left")
end sub

sub testWatchStatusOfASingleTitle()
    assertEqual(watchStatus(1, 0, false), "UNWATCHED", "no position")
    assertEqual(watchStatus(1, 0, true), "PARTIAL", "a position, not watched")
    assertEqual(watchStatus(1, 1, false), "WATCHED")
    assertEqual(watchStatus(1, 1, true), "WATCHED", "watched wins over a leftover position")
end sub

sub testWatchStatusOfAContainer()
    assertEqual(watchStatus(4, 0, false), "UNWATCHED", "every child unwatched, none in progress")
    assertEqual(watchStatus(4, 0, true), "PARTIAL", "one child in progress, none watched")
    assertEqual(watchStatus(4, 1, false), "PARTIAL", "one watched")
    assertEqual(watchStatus(4, 3, true), "PARTIAL", "some watched, one in progress")
    assertEqual(watchStatus(4, 4, false), "WATCHED", "all watched")
    assertEqual(watchStatus(4, 4, true), "WATCHED", "all watched, one with a leftover position")
    assertEqual(watchStatus(0, 0, false), "WATCHED", "an empty container has nothing to watch")
end sub

sub testStatusOfStatesAndChildren()
    assertEqual(libraryStateStatus(invalid), "UNWATCHED", "no state")
    assertEqual(libraryStateStatus({ watched: false, positionMs: 0 }), "UNWATCHED")
    assertEqual(libraryStateStatus({ watched: false, positionMs: 500 }), "PARTIAL")
    assertEqual(libraryStateStatus({ watched: true, positionMs: 0 }), "WATCHED")
    states = { "1": { watched: true, positionMs: 0 }, "2": { watched: false, positionMs: 900 }, "3": { watched: true, positionMs: 0 } }
    assertEqual(libraryChildrenStatus([1, 3], states), "WATCHED")
    assertEqual(libraryChildrenStatus([2, 4], states), "PARTIAL", "one in progress, none watched")
    assertEqual(libraryChildrenStatus([1, 4], states), "PARTIAL", "one watched, one never played")
    assertEqual(libraryChildrenStatus([4, 5], states), "UNWATCHED")
    assertEqual(libraryChildrenStatus([], states), "WATCHED")
end sub

sub testTileStepIsTheTitlesOrTheShowsProgress()
    states = { "1": { watched: true, positionMs: 0, watchStep: 100 }, "6": { watched: false, positionMs: 70, watchStep: 5 }, "10": { watched: false, positionMs: 70 } }
    progress = {
        "3": { showId: 3, episodes: 8, unwatched: 8, inProgress: false, watchStep: 0 }
        "4": { showId: 4, episodes: 8, unwatched: 0, inProgress: false, watchStep: 100 }
        "5": { showId: 5, episodes: 8, unwatched: 5, inProgress: false, watchStep: 40 }
        "7": { showId: 7, episodes: 8, unwatched: 8, inProgress: true }
    }
    assertEqual(libraryTileStep({ id: 1, kind: "movie" }, states, progress), 100)
    assertEqual(libraryTileStep({ id: 2, kind: "movie" }, states, progress), 0, "never played")
    assertEqual(libraryTileStep({ id: 6, kind: "episode" }, states, progress), 5)
    assertEqual(libraryTileStep({ id: 10, kind: "episode" }, states, progress), 50, "a state from an older server")
    assertEqual(libraryTileStep({ id: 3, kind: "show" }, states, progress), 0)
    assertEqual(libraryTileStep({ id: 4, kind: "show" }, states, progress), 100)
    assertEqual(libraryTileStep({ id: 5, kind: "show" }, states, progress), 40)
    assertEqual(libraryTileStep({ id: 7, kind: "show" }, states, progress), 50, "progress from an older server, an episode in progress")
    assertEqual(libraryTileStep({ id: 8, kind: "show" }, states, progress), -1, "no progress to read")
    assertEqual(libraryTileStep({ id: 9, kind: "playlist" }, states, progress), -1, "no watch step")
end sub

sub testChannelStatusFromItsCounts()
    assertEqual(libraryChannelStatus({ videoCount: 10, unwatchedCount: 10 }), "UNWATCHED")
    assertEqual(libraryChannelStatus({ videoCount: 10, unwatchedCount: 3 }), "PARTIAL")
    assertEqual(libraryChannelStatus({ videoCount: 10, unwatchedCount: 0 }), "WATCHED")
end sub

sub testChannelStepIsTheServersElseFromItsCounts()
    assertEqual(libraryChannelStep({ videoCount: 10, unwatchedCount: 10, watchStep: 0 }), 0)
    assertEqual(libraryChannelStep({ videoCount: 10, unwatchedCount: 3, watchStep: 70 }), 70)
    assertEqual(libraryChannelStep({ videoCount: 10, unwatchedCount: 3 }), 50, "an older server")
    assertEqual(libraryChannelStep({ videoCount: 10, unwatchedCount: 0 }), 100, "an older server")
end sub

sub testWatchedButtonIsTheStepsIconAloneAmberUntilWatched()
    assertEqual(watchedButton(0), { text: "", kind: "a", icon: "lucide-circle-filled.png" })
    assertEqual(watchedButton(45), { text: "", kind: "a", icon: "lucide-circle-wedge-45.png" })
    assertEqual(watchedButton(95), { text: "", kind: "a", icon: "lucide-circle-wedge-95.png" })
    assertEqual(watchedButton(100), { text: "", kind: "s", icon: "lucide-circle-52.png" }, "the ring in the plain foreground, as an unstarred star")
end sub

sub testAStatusStandsForStepsZeroFiftyAndAHundred()
    assertEqual(libraryStatusStep("UNWATCHED"), 0)
    assertEqual(libraryStatusStep("PARTIAL"), 50)
    assertEqual(libraryStatusStep("WATCHED"), 100)
    assertEqual(libraryStatusStep(""), -1, "no status, no mark")
end sub

sub testStateStepIsTheServersElseFromTheState()
    assertEqual(libraryStateStep(invalid), 0, "no state")
    assertEqual(libraryStateStep({ watched: false, positionMs: 900, watchStep: 35 }), 35, "the server's step over the state")
    assertEqual(libraryStateStep({ watched: false, positionMs: 0, watchStep: 0 }), 0)
    assertEqual(libraryStateStep({ watched: false, positionMs: 500 }), 50, "an older server: in progress")
    assertEqual(libraryStateStep({ watched: true, positionMs: 0 }), 100, "an older server: watched")
    assertEqual(libraryStateStep({ watched: false, positionMs: 0 }), 0, "an older server: unwatched")
end sub

sub testChildrenStepIsTheHoldersElseFromTheChildren()
    states = { "1": { watched: true, positionMs: 0 }, "2": { watched: false, positionMs: 900 } }
    assertEqual(libraryChildrenStep({ watchStep: 65 }, [3, 4], states), 65, "the server's step, never the children's")
    assertEqual(libraryChildrenStep({ watchStep: 0 }, [1], states), 0, "a step of 0 is the server's too")
    assertEqual(libraryChildrenStep(invalid, [1, 4], states), 50, "no holder: one watched, one never played")
    assertEqual(libraryChildrenStep({ itemCount: 2 }, [1], states), 100, "a holder from an older server")
    assertEqual(libraryChildrenStep(invalid, [3, 4], states), 0)
end sub

sub testShowStepIsItsProgressesElseFromItsCounts()
    assertEqual(libraryShowStep({ episodes: 8, unwatched: 5, inProgress: false, watchStep: 40 }), 40)
    assertEqual(libraryShowStep({ episodes: 8, unwatched: 5, inProgress: false }), 50, "an older server")
    assertEqual(libraryShowStep({ episodes: 8, unwatched: 8, inProgress: false }), 0, "an older server")
    assertEqual(libraryShowStep(invalid), -1, "a show the progress lacks")
end sub

sub testASeasonsProgressIsFoundInItsShows()
    progress = { showId: uid(1), seasonProgress: [{ seasonId: uid(2), watchStep: 20 }, { seasonId: uid(3), watchStep: 85 }] }
    assertEqual(librarySeasonProgress(progress, uid(3)), { seasonId: uid(3), watchStep: 85 })
    assertEqual(librarySeasonProgress(progress, uid(4)), invalid, "a season it lacks")
    assertEqual(librarySeasonProgress({ showId: uid(1) }, uid(2)), invalid, "progress without its seasons")
    assertEqual(librarySeasonProgress(invalid, uid(2)), invalid, "no progress, as from a server older than getShowProgress")
end sub

sub testAContainerNeverHasAResumeBar()
    state = { watched: false, positionMs: 1800000 }
    for each kind in ["show", "season", "collection", "channel"]
        item = { id: 3, kind: kind, metadata: { runtimeMinutes: 60 } }
        assertEqual(libraryResumeFraction({ item: item, state: state, video: false }), invalid, kind)
    end for
    assertEqual(libraryResumeFraction({ item: { id: 4, kind: "episode", metadata: { runtimeMinutes: 60 } }, state: state, video: false }), 0.5, "an episode keeps its bar")
end sub

sub testEmptyListingsSayWhatIsMissing()
    assertEqual(libraryEmptyText("movie", "library"), "No movies match.")
    assertEqual(libraryEmptyText("show", "library", true), "No shows match.")
    assertEqual(libraryEmptyText("movie", "collections"), "No collections yet.")
    assertEqual(libraryEmptyText("show", "playlists"), "No playlists yet.")
    assertEqual(libraryEmptyText("music", "stations"), "No stations yet.")
    assertEqual(libraryEmptyText("youtube", "videos"), "No videos yet.")
    assertEqual(libraryEmptyText("youtube", "videos", true), "No videos match.")
    assertEqual(libraryEmptyText("music", "albums"), "", "Music's own tabs say nothing")
    assertEqual(libraryEmptyText("music", "songs", true), "No songs match.", "until a filter leaves nothing")
    assertEqual(libraryEmptyText("youtube", "channels"), "")
    assertEqual(libraryEmptyText("youtube", "channels", true), "No channels match.")
end sub

sub testStoredViewIsOneTheBarStillOffers()
    assertEqual(libraryStoredView("show", "playlists"), "library", "Movies and TV open on their library")
    assertEqual(libraryStoredView("movie", ""), "library", "none stored yet")
    assertEqual(libraryStoredView("music", "stations"), "stations")
    assertEqual(libraryStoredView("music", "playlists", true), "playlists")
    assertEqual(libraryStoredView("music", "playlists", false), "albums", "a kid with none shared")
    assertEqual(libraryStoredView("music", "videos"), "albums")
    assertEqual(libraryStoredView("youtube", "unwatched"), "videos", "a filter is no view")
    assertEqual(libraryStoredView("youtube", "channels"), "channels")
    assertEqual(libraryStoredView("youtube", "albums"), "videos")
end sub

sub testShuffleIsOfferedWhileSomethingCanPlay()
    assertTrue(libraryShuffles([{ id: 1, unavailable: true }, { id: 2 }]))
    assertTrue(not libraryShuffles([{ id: 1, unavailable: true }]), "every file missing")
    assertTrue(not libraryShuffles([]), "nothing in it")
end sub

sub testCrewMergesAPersonWithSeveralJobsAtTheirFirstCredit()
    crew = [
        { personId: "a", name: "Ann", job: "Director" },
        { personId: "b", name: "Bob", job: "Producer" },
        { personId: "a", name: "Ann", job: "Writer", headshotUrl: "/x" },
        { personId: "c", name: "Cy" },
        { personId: "a", name: "Ann", job: "Director" }
    ]
    merged = libraryCrewPeople(crew)
    assertEqual(merged.Count(), 3)
    assertEqual([merged[0].name, merged[0].job], ["Ann", "Director, Writer"])
    assertEqual([merged[1].name, merged[1].job], ["Bob", "Producer"])
    assertEqual([merged[2].name, merged[2].job], ["Cy", ""], "a credit without a job shows none")
    assertEqual(libraryCrewPeople([]), [])
end sub

sub testLibrariesOfSkipItemsWithoutOne()
    ids = libraryIdsOf([{ libraryId: "a" }, { id: "station" }, { libraryId: "b" }, { libraryId: "a" }])
    ids.Sort()
    assertEqual(ids, ["a", "b"])
    assertEqual(libraryIdsOf([{ id: "station" }]), [])
end sub

sub testTheGenreMenuListsTheGenresTheTitlesCarryOnce()
    items = [{ id: "1", genres: [{ id: "g2", name: "drama" }, { id: "g1", name: "Comedy" }] }, { id: "2" }, { id: "3", genres: [{ id: "g1", name: "Comedy" }, { id: "g3", name: "Action" }] }, { id: "4", genres: [] }]
    assertEqual(libraryGenres(items), [{ id: "g3", name: "Action" }, { id: "g1", name: "Comedy" }, { id: "g2", name: "drama" }], "by name, case aside; a title without genres adds none")
    assertEqual(libraryGenres([]), [])
    assertEqual(libraryGenres([{ genres: [{ id: "a", name: "10s" }, { id: "b", name: "2s" }] }]), [{ id: "b", name: "2s" }, { id: "a", name: "10s" }], "digit runs by value")
end sub

sub testAPickedGenreKeepsTheTitlesThatCarryIt()
    items = [{ id: "1", genres: [{ id: "g2", name: "Drama" }, { id: "g1", name: "Comedy" }] }, { id: "2" }, { id: "3", genres: [{ id: "g1", name: "Comedy" }] }, { id: "4", genres: [{ id: "g3", name: "Comedy" }] }]
    assertEqual(ids(libraryOfGenre(items, "g1")), ["1", "3"], "by the genre's id, in the list's order")
    assertEqual(ids(libraryOfGenre(items, "g9")), [])
end sub

sub testOnlyTheSpecsItemKindsAreKnown()
    for each kind in ["movie", "show", "season", "episode"]
        assertTrue(libraryKnownItemKind(kind), kind)
    end for
    assertTrue(not libraryKnownItemKind("short"), "a kind a later server adds")
end sub

' The audio list is the file's tracks, which the subtitle rule and the Audio row read.
sub testAFilesFactsAreItsAudioItsFirstVideoAndItsPickableSubtitles()
    tracks = [{ kind: "video", codec: "hevc", hdrFormat: "hdr10" }, { kind: "audio", language: "en" }, { kind: "video", codec: "h264" }, { kind: "audio", language: "fr" }]
    tracks.Append([{ kind: "subtitle", subtitleIsText: true, forced: false, id: 1 }, { kind: "subtitle", subtitleIsText: true, forced: true, id: 2 }, { kind: "subtitle", subtitleIsText: false, forced: false, id: 3 }])
    f = libraryFileFacts({ container: "mkv", chapters: [{ startMs: 0 }], tracks: tracks })
    assertEqual([f.container, f.chapters.Count()], ["mkv", 1])
    assertEqual(f.audio, [tracks[1], tracks[3]])
    assertEqual(f.source, { codec: "hevc", hdrFormat: "hdr10" })
    assertEqual(f.subtitles, [tracks[4]], "full text tracks only")
    assertEqual(libraryFileFacts({ tracks: [], segments: [{ id: uid(1), kind: "intro", startMs: 0, endMs: 60000 }] }).segments, [{ id: uid(1), kind: "intro", startMs: 0, endMs: 60000 }], "its intro and credits")
    assertEqual(libraryFileFacts({ tracks: [] }), { container: invalid, chapters: invalid, segments: invalid, source: {}, subtitles: [], audio: [] })
end sub

sub testEachTileKindOpensItsViewUnderTheParamItReads()
    x = { id: uid(1) }
    views = { albums: ["AlbumView", "album"], artists: ["ArtistView", "artist"], channels: ["ChannelView", "channel"], collections: ["CollectionView", "collection"], people: ["PersonView", "person"], playlists: ["PlaylistView", "list"], videos: ["VideoView", "video"] }
    for each k in views
        n = { to: "details", view: views[k][0] }
        n[views[k][1]] = x
        assertEqual(libraryTileRoute(k, x), n, k)
    end for
    assertEqual(libraryTileRoute("movies", x), { to: "details", item: x }, "a movie's details")
    assertEqual(libraryTileRoute("shows", x), { to: "details", item: x }, "a show's details")
    for each k in ["songs", "stations", "later"]
        assertEqual(libraryTileRoute(k, x), invalid, k)
    end for
end sub

sub testEachTileKindNamesItsNounAndMenu()
    tiles = libraryTileKinds()
    nouns = { albums: "album", artists: "artist", channels: "channel", collections: "collection", movies: "movie", people: "person", playlists: "playlist", shows: "show", songs: "song", stations: "station", videos: "video" }
    menus = { albums: "album", artists: "container", channels: "container", collections: "container", movies: "title", people: "", playlists: "container", shows: "title", songs: "song", stations: "", videos: "video" }
    assertEqual(tiles.Count(), nouns.Count())
    for each k in nouns
        assertEqual([tiles[k].noun, tiles[k].menu], [nouns[k], menus[k]], k)
    end for
end sub

sub testATrackIsForcedByForcedAlone()
    assertTrue(libraryTrackForced({ forced: true }))
    assertTrue(not libraryTrackForced({ forced: false, isForced: true }), "the deprecated name is not read")
    assertTrue(not libraryTrackForced({ isForced: true }))
    assertTrue(not libraryTrackForced({}), "neither")
end sub

sub testSubtitlesSkipAForcedTrack()
    tracks = [{ kind: "subtitle", subtitleIsText: true, forced: true, id: uid(1) }, { kind: "subtitle", subtitleIsText: true, forced: true, id: uid(2) }, { kind: "subtitle", subtitleIsText: true, forced: false, id: uid(3) }]
    assertEqual(playerSubtitleDefault("On", tracks, "eng"), uid(3))
    assertEqual(playerSubtitleByLanguage("eng", { language: "jpn" }, [{ id: uid(4), language: "eng", forced: true }], []), "off", "a forced track by the new name does not stand in")
end sub

sub testAPlaylistEntrysStepIsItsOwnElseItsTitles()
    states = { "1": { watched: true, positionMs: 0 }, "2": { watched: false, positionMs: 900 } }
    assertEqual(libraryEntryStep({ kind: "show", itemId: 7, item: { id: 7 }, watchStep: 45 }, states), 45, "a container's, from the server")
    assertEqual(libraryEntryStep({ kind: "movie", itemId: 1, item: { id: 1 }, watchStep: 0 }, states), 0, "the entry's over its title's state")
    assertEqual(libraryEntryStep({ kind: "movie", itemId: 1, item: { id: 1 } }, states), 100, "an older server: the movie's state")
    assertEqual(libraryEntryStep({ kind: "episode", itemId: 2, item: { id: 2 } }, states), 50, "an older server: the episode's state")
    assertEqual(libraryEntryStep({ kind: "video", itemId: 3, video: { id: 3, watched: false, positionMs: 0 } }, states), 0, "an older server: the video's own")
    assertEqual(libraryEntryStep({ kind: "show", itemId: 7, item: { id: 7 } }, states), -1, "an older server: no mark for a container")
    assertEqual(libraryEntryStep({ kind: "song", itemId: 8, song: { id: 8 } }, states), -1, "a song has none")
end sub

sub testATitleTileFollowsItsCaptionStepAndResumeBar()
    movie = { id: 1, kind: "movie", metadata: { runtimeMinutes: 60 } }
    states = { "1": { watched: false, positionMs: 1800000 } }
    marks = libraryTitleMarks(movie, states, {})
    assertEqual(marks.caption, libraryCaption(movie, {}), "the standard's subline")
    assertEqual(marks.watchStep, libraryTileStep(movie, states, {}), "the mark of its state")
    assertEqual(marks.progress, 0.5, "the resume bar of its state")
    show = { id: 2, kind: "show" }
    marks = libraryTitleMarks(show, states, { "2": { seasons: 3, watchStep: 40 } })
    assertEqual(marks.caption, "3 seasons", "a show counts the seasons its progress knows")
    assertEqual(marks.watchStep, 40)
    assertEqual(marks.progress, invalid, "a show has no resume bar")
end sub

sub testTwoResumeBarsAreTheSameWhenBothAreAbsentOrEqual()
    assertTrue(libraryFractionSame(invalid, invalid), "no bar either side")
    assertTrue(libraryFractionSame(0.5, 0.5))
    assertTrue(not libraryFractionSame(0.5, 0.25), "moved")
    assertTrue(not libraryFractionSame(invalid, 0.5), "one started")
    assertTrue(not libraryFractionSame(0.5, invalid), "one finished")
end sub
