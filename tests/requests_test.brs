' Requests' readers and rules, over the answers the spec gives.

function reqTitle(n as integer, kind = "movie" as string, extra = {} as object) as object
    t = { kind: kind, tmdbId: n, title: "Title " + n.ToStr(), releaseDate: "2026-11-21" }
    t.Append(extra)
    return t
end function

function reqRequest(status as string, extra = {} as object) as object
    r = { id: uid(70), kind: "movie", tmdbId: 1, title: "Title 1", releaseDate: "2026-11-21", status: status, seasons: [], mine: true }
    r.Append(extra)
    return r
end function

function reqDetails(kind as string, extra = {} as object) as object
    d = reqTitle(5, kind, { overview: "A lighthouse keeper's daughter returns.", runtimeMinutes: 124, genres: ["Drama", "Mystery"], seasons: [] })
    d.Append(extra)
    return requestsDetails(d)
end function

function reqSeason(n as integer, extra = {} as object) as object
    s = { number: n, name: "Season " + n.ToStr(), episodes: 8, airDate: (2020 + n).ToStr() + "-01-01", available: false, requested: false }
    s.Append(extra)
    return s
end function

function reqIds(rows as object) as object
    out = []
    for each r in rows
        out.Push(r.id)
    end for
    return out
end function

sub testRequestsShowOnlyWhileMeAllowsThemAndTheServerTakesAWithdrawal()
    assertTrue(requestsOn({ requests: true }, true), "both")
    assertTrue(not requestsOn({ requests: true }, false), "a server before request-withdraw")
    assertTrue(not requestsOn({ requests: false }, true), "Me says off")
    assertTrue(not requestsOn({}, true), "Me without the field")
    assertTrue(not requestsOn(invalid, true), "no Me")
    assertTrue(requestsMe({ requests: true }), "Me alone is what keeps the screens")
    assertTrue(not requestsMe({ requests: false }), "Me turned off")
    assertTrue(serverFeatures().DoesExist("request-withdraw"), "declared")
    assertEqual(serverFeatures()["request-withdraw"], "0.64.0")
    assertTrue(serverHas({ features: ["request-withdraw"] }, "request-withdraw"), "listed")
    assertTrue(not serverHas({ features: [] }, "request-withdraw"), "not listed")
end sub

sub testRequestEventsAreFollowedOnlyWhileAScreenShows()
    assertEqual(liveQuery("3.2"), { kinds: ["library", "household", "progress"], after: "3.2" })
    assertEqual(liveQuery("3.2", true), { kinds: ["library", "household", "progress", "request"], after: "3.2" })
    assertEqual(liveQuery("", true), { kinds: ["library", "household", "progress", "request"] })
    assertEqual(apiRequest("listEvents", {}, liveQuery("3.2", true)).path, "/api/v2/events?after=3.2&kinds=library&kinds=household&kinds=progress&kinds=request")
    assertTrue(apiStopsDropped({ op: "listEvents", params: {}, query: {} }), "a poll asked again is stopped")
end sub

sub testAnyRequestEventOrAResyncReadsAgain()
    assertTrue(requestsHeard([{ kind: "request", requestId: uid(1), change: "pending" }]), "a status")
    assertTrue(requestsHeard([{ kind: "request", requestId: uid(1), change: "withdrawn" }]), "withdrawn")
    assertTrue(requestsHeard([{ kind: "request", requestId: uid(1), change: "deleted" }]), "deleted")
    assertTrue(requestsHeard([{ kind: "request", requestId: uid(1), change: "a status this build never saw" }]), "any value")
    assertTrue(requestsHeard([]), "a resync")
    assertTrue(not requestsHeard([{ kind: "library", libraryId: uid(2) }]), "another kind")
end sub

sub testRequestsCallsAreLiveAndNeverKeptNorQueued()
    for each op in ["getDiscover", "searchDiscover", "getDiscoverMovie", "getDiscoverShow", "listRequests", "getRequest"]
        assertTrue(cacheAsked().DoesExist(LCase(op)), op + " is never kept")
    end for
    for each op in ["createRequest", "deleteRequest"]
        assertTrue(not queueOps().DoesExist(op), op + " is sent now, never queued")
        assertTrue(not cacheMarks(op, 200), op + " expires nothing kept")
    end for
end sub

sub testTheCallsAreTheSpecsInTheSpecsSpelling()
    assertEqual(apiRequest("getDiscover").path, "/api/v2/discover")
    assertEqual(apiRequest("searchDiscover", {}, { q: "Sea & Sky" }).path, "/api/v2/discover/search?q=Sea%20%26%20Sky")
    assertEqual(apiRequest("getDiscoverMovie", { tmdbId: 5 }).path, "/api/v2/discover/movies/5")
    assertEqual(apiRequest("getDiscoverShow", { tmdbId: 7 }).path, "/api/v2/discover/shows/7")
    assertEqual(apiRequest("listRequests", {}, { mine: true }).path, "/api/v2/requests?mine=true")
    assertEqual(apiRequest("getRequest", { requestId: uid(3) }).path, "/api/v2/requests/" + uid(3))
    withdraw = apiRequest("deleteRequest", { requestId: uid(3) }, { withdraw: true })
    assertEqual(withdraw.method, "DELETE")
    assertEqual(withdraw.path, "/api/v2/requests/" + uid(3) + "?withdraw=true")
    show = apiRequest("createRequest", {}, {}, { kind: "show", tmdbId: 7, seasons: [1, 3] })
    assertEqual(show.method, "POST")
    assertEqual(ParseJson(show.body), { kind: "show", tmdbId: 7, seasons: [1, 3] })
    assertTrue(Instr(1, show.body, """tmdbId"":7") > 0, "spelled as the spec spells it")
end sub

sub testStatusesAreWordedAndColoredAsTheWebClientDoesAndAnUnknownOneIsNeither()
    assertEqual(requestsStatusLabel("pending"), "Requested")
    assertEqual(requestsStatusLabel("approved"), "Approved")
    assertEqual(requestsStatusLabel("processing"), "Processing")
    assertEqual(requestsStatusLabel("failed"), "Failed")
    assertEqual(requestsStatusLabel("declined"), "Declined")
    assertEqual(requestsStatusLabel("available"), "Available")
    assertEqual(requestsStatusLabel("archived"), "", "a status a later server adds")
    assertEqual(requestsStatusLabel(invalid), "")
    assertEqual([requestsStatusTone("pending"), requestsStatusTone("approved"), requestsStatusTone("processing"), requestsStatusTone("failed"), requestsStatusTone("declined"), requestsStatusTone("available")], ["accent", "text", "info", "bad", "dim", "ok"])
    assertEqual(requestsStatusTone("archived"), "dim")
    for each status in enumRequestStatuses()
        assertTrue(requestsStatusLabel(status) <> "", status)
    end for
end sub

sub testTheFiveRowsKeepTheirOrderAndLeaveOutTheEmptyOnes()
    data = {
        rows: [
            { id: "trending", titles: [reqTitle(1)] }
            { id: "popular_movies", titles: [] }
            { id: "popular_shows", titles: [reqTitle(2, "show")] }
            { id: "upcoming_movies", titles: [reqTitle(3)] }
            { id: "upcoming_shows", titles: [reqTitle(4, "show")] }
            { id: "staff_picks", titles: [reqTitle(5)] }
        ]
    }
    r = requestsRows(data)
    assertTrue(r.ok, "read")
    assertEqual(reqIds(r.rows), ["trending", "popular_shows", "upcoming_movies", "upcoming_shows", "staff_picks"])
    assertEqual(labels(r.rows), ["Trending", "Popular shows", "Upcoming movies", "Upcoming shows", "staff_picks"])
    assertEqual(r.bad, 0)
end sub

sub testATitleThatCannotBeReadIsLeftOutAndCounted()
    data = { rows: [{ id: "trending", titles: [reqTitle(1), { kind: "movie", title: "No id" }, "text", reqTitle(2)] }, { titles: [] }, 7] }
    r = requestsRows(data)
    assertEqual(r.rows[0].titles.Count(), 2)
    assertEqual(r.bad, 4, "two titles and two rows")
    assertTrue(not requestsRows({ rows: "none" }).ok, "not a list of rows")
    assertTrue(not requestsRows(invalid).ok, "no answer")
end sub

sub testATitleIsMarkedByTheLibraryElseItsRequest()
    plain = requestsTitle(reqTitle(1))
    assertEqual([plain.state, plain.year, plain.itemId, plain.posterUrl], ["", "2026", "", ""])
    asked = requestsTitle(reqTitle(1, "movie", { request: { id: uid(5), status: "approved", mine: true } }))
    assertEqual([asked.state, asked.requestId, asked.requested], ["approved", uid(5), true])
    home = requestsTitle(reqTitle(1, "movie", { itemId: uid(9), request: { id: uid(5), status: "declined", mine: false } }))
    assertEqual(home.state, "available", "the library wins over a request")
    later = requestsTitle(reqTitle(1, "movie", { request: { id: uid(5), status: "archived", mine: true } }))
    assertEqual([later.state, requestsStatusLabel(later.state)], ["archived", ""], "a status this build doesn't know marks nothing")
end sub

sub testACaptionIsItsKindAndYear()
    assertEqual(requestsCaption(requestsTitle(reqTitle(1))), "Movie · 2026")
    assertEqual(requestsCaption(requestsTitle(reqTitle(1, "show"))), "TV · 2026")
    assertEqual(requestsCaption(requestsTitle(reqTitle(1, "show", { releaseDate: "" }))), "TV")
    assertEqual(requestsTint(7), "07")
    assertEqual(requestsTint(1234), "1234")
end sub

sub testSearchGroupsMoviesThenTvAndSaysWhenNothingMatches()
    found = requestsFound({ titles: [reqTitle(1, "show"), reqTitle(2), reqTitle(3, "show"), reqTitle(4)], page: 1, pages: 1 }, "sea")
    assertTrue(found.ok, "read")
    assertEqual(labels(found.rows), ["Movies", "TV"])
    assertEqual([found.rows[0].titles.Count(), found.rows[0].titles[0].tmdbId, found.rows[1].titles[0].tmdbId], [2, 2, 1])
    assertEqual(found.none, "")
    assertEqual(labels(requestsFound({ titles: [reqTitle(1, "show")] }, "x").rows), ["TV"], "a group with no title is left out")
    none = requestsFound({ titles: [], page: 1, pages: 0 }, "zzz")
    assertEqual(none.rows, [])
    assertEqual(none.none, "Nothing matches “zzz”.")
    assertTrue(not requestsFound({ nope: 1 }, "x").ok, "an answer that is not a page")
end sub

sub testASlowerAnswerNeverReplacesANewerOne()
    assertTrue(requestsStale("sea", "seas"), "typed on")
    assertTrue(requestsStale("sea", ""), "cleared")
    assertTrue(not requestsStale("seas", "seas"), "the query asked")
end sub

sub testSearchSaysWhenTmdbCannotBeAsked()
    down = apiResult(503, FormatJson({ code: "upstream_unavailable", message: "TMDB is down." }))
    assertTrue(requestsUnavailable(down), "upstream_unavailable")
    assertEqual(requestsSearchDown(), "Search is unavailable right now. Try again in a moment.")
    assertTrue(not requestsUnavailable(apiResult(500, FormatJson({ code: "internal", message: "Oops." }))), "any other failure")
    assertTrue(not requestsUnavailable(apiResult(0, "")), "no answer")
end sub

sub testRequestsOffIsKnownFromItsCode()
    assertTrue(requestsOffReply(apiResult(403, FormatJson({ code: "requests_off", message: "Requests are off." }))), "requests_off")
    assertTrue(not requestsOffReply(apiResult(403, FormatJson({ code: "forbidden", message: "No." }))), "another 403")
end sub

sub testAMovieOffersRequestUnlessTheLibraryOrARequestHoldsIt()
    assertEqual(requestsLead(reqDetails("movie")), "ask")
    assertEqual(requestsLead(reqDetails("movie", { itemId: uid(9) })), "library")
    for each status in ["pending", "approved", "processing", "failed", "declined"]
        d = reqDetails("movie", { request: { id: uid(5), status: status, mine: true } })
        assertEqual([status, requestsLead(d), requestsBadge(d)], [status, "badge", status])
    end for
    gone = reqDetails("movie", { request: { id: uid(5), status: "available", mine: true } })
    assertEqual([requestsLead(gone), requestsBadge(gone)], ["ask", ""], "available without the item: it left the library")
    odd = reqDetails("movie", { request: { id: uid(5), status: "archived", mine: true } })
    assertEqual(requestsLead(odd), "none", "a status this build doesn't know offers nothing to press")
end sub

sub testAShowShowsOnlyADeadEndAsABadge()
    assertEqual(requestsLead(reqDetails("show")), "none")
    assertEqual(requestsLead(reqDetails("show", { itemId: uid(9) })), "library")
    for each status in ["failed", "declined"]
        assertEqual(requestsLead(reqDetails("show", { request: { id: uid(5), status: status, mine: true } })), "badge", status)
    end for
    for each status in ["pending", "approved", "processing", "available"]
        assertEqual(requestsLead(reqDetails("show", { request: { id: uid(5), status: status, mine: true } })), "none", status)
    end for
end sub

sub testASeasonIsLockedWhenTheLibraryOrARequestHoldsIt()
    d = reqDetails("show", { request: { id: uid(5), status: "approved", mine: true }, seasons: [reqSeason(1, { available: true }), reqSeason(2, { requested: true }), reqSeason(3)] })
    rows = requestsSeasonRows(d, { "3": true })
    assertEqual(reqIds(rows), ["1", "2", "3"])
    assertEqual([rows[0].state, rows[0].locked, rows[0].checked], ["available", true, true])
    assertEqual([rows[1].state, rows[1].locked, rows[1].checked], ["approved", true, true], "a requested season wears its request's status")
    assertEqual([rows[2].state, rows[2].locked, rows[2].checked], ["", false, true], "a picked one")
    assertEqual(rows[2].line, "8 episodes · 2023")
    assertEqual(requestsOpenSeasons(d), ["3"])
    assertEqual(requestsPicked(["3"], { "3": true, "9": true }), ["3"], "a pick of a season that is held is dropped")
    assertEqual(requestsSeasonRows(reqDetails("show", { seasons: [reqSeason(4, { name: "" })] }), {})[0].title, "Season 4")
end sub

sub testADeclinedRequestClosesTheList()
    d = reqDetails("show", { request: { id: uid(5), status: "declined", mine: true }, seasons: [reqSeason(1, { available: true }), reqSeason(2)] })
    assertTrue(requestsClosed(d), "closed")
    rows = requestsSeasonRows(d, {})
    assertEqual([rows[0].locked, rows[1].locked, rows[1].checked], [true, true, false], "every row locked, the open one unticked")
end sub

sub testSelectAllTicksEveryOpenRowAndNoneClears()
    open = ["2", "3"]
    assertEqual(requestsPickSet(open, true), { "2": true, "3": true })
    assertEqual(requestsPickSet(open, false), {})
    assertEqual(requestsSelected(0, "season", "Nothing new to request"), "Nothing new to request")
    assertEqual(requestsSelected(1, "season", "Nothing new to request"), "1 season selected")
    assertEqual(requestsSelected(2, "movie", "Nothing selected"), "2 movies selected")
end sub

sub testACollectionListsItsMoviesTheLibraryOrARequestHolds()
    parts = [reqTitle(5), reqTitle(6, "movie", { itemId: uid(9) }), reqTitle(7, "movie", { request: { id: uid(5), status: "pending", mine: true } }), reqTitle(8, "movie", { request: { id: uid(6), status: "available", mine: true } })]
    d = reqDetails("movie", { collection: { id: 1, name: "Lighthouse", parts: parts } })
    assertEqual(d.collectionName, "Lighthouse")
    rows = requestsPartRows(d, { "8": true })
    assertEqual(reqIds(rows), ["5", "6", "7", "8"])
    assertEqual([rows[0].line, rows[0].state, rows[0].locked], ["This movie · 2026", "", false])
    assertEqual([rows[1].state, rows[1].locked, rows[1].checked], ["available", true, true])
    assertEqual([rows[2].state, rows[2].locked], ["pending", true])
    assertEqual([rows[3].state, rows[3].locked, rows[3].checked], ["", false, true], "a request that left the library is open again")
    assertEqual(requestsOpenParts(d), ["5", "8"])
end sub

sub testARequestIsPutOnThePageItsSeasonsAndItsCollectionRow()
    parts = [reqTitle(5), reqTitle(6)]
    d = reqDetails("show", { seasons: [reqSeason(1), reqSeason(2), reqSeason(3)], collection: { id: 1, name: "C", parts: parts } })
    d = requestsRecord(d, { id: uid(5), kind: "show", tmdbId: 5, status: "pending", seasons: [{ number: 1, available: false }, { number: 3, available: false }], mine: true })
    assertEqual([d.requested, d.requestId, d.requestStatus], [true, uid(5), "pending"])
    assertEqual([d.seasons[0].requested, d.seasons[1].requested, d.seasons[2].requested], [true, false, true])
    assertEqual([d.parts[0].requestStatus, d.parts[1].requested], ["pending", false], "only the row it asks for")
    d = requestsRecord(d, { id: uid(6), kind: "movie", tmdbId: 6, status: "approved", seasons: [], mine: true })
    assertEqual([d.parts[1].requestStatus, d.requestStatus], ["approved", "pending"], "another movie leaves the page's own request")
    assertEqual(requestsRecord(d, invalid).requestStatus, "pending", "an answer that is not a request changes nothing")
end sub

sub testTheReasonOfADeclinedOrFailedRequestIsAskedFor()
    assertEqual(requestsReasonOf(reqDetails("movie", { request: { id: uid(5), status: "declined", mine: true } })), uid(5))
    assertEqual(requestsReasonOf(reqDetails("movie", { request: { id: uid(5), status: "failed", mine: true } })), uid(5))
    assertEqual(requestsReasonOf(reqDetails("movie", { request: { id: uid(5), status: "pending", mine: true } })), "")
    assertEqual(requestsReasonOf(reqDetails("movie")), "")
end sub

sub testAnAvailableOrDeclinedRefusalReadsAsTheWebClientSaysIt()
    assertEqual(requestsError(apiResult(409, FormatJson({ code: "available", message: "Nothing to ask for." }))), "This title is already in the library.")
    assertEqual(requestsError(apiResult(409, FormatJson({ code: "request_declined", message: "Declined." }))), "This title’s request was declined.")
    assertEqual(requestsError(apiResult(503, FormatJson({ code: "upstream_unavailable", message: "TMDB is down." }))), "TMDB is down.")
    assertEqual(requestsError(apiResult(0, "")), "Can't reach the server.", "offline")
    assertTrue(requestsConflict(apiResult(409, FormatJson({ code: "conflict", message: "Changed." }))), "a 409 reads the page again")
    assertTrue(not requestsConflict(apiResult(503, FormatJson({ code: "upstream_unavailable", message: "x" }))), "another failure")
end sub

sub testEveryPickedMovieIsTriedAndTheFirstFailureIsTheOneSaid()
    ok = { ok: true, status: 201, data: reqRequest("pending") }
    first = apiResult(409, FormatJson({ code: "available", message: "Nothing to ask for." }))
    second = apiResult(409, FormatJson({ code: "request_declined", message: "Declined." }))
    b = requestsBatch(["5", "6", "7", "8"])
    b = requestsBatchStep(b, ok)
    assertEqual([b.at, b.done, b.failed], [1, false, invalid])
    b = requestsBatchStep(b, first)
    assertEqual([b.at, b.done, b.failed.code], [2, false, "available"])
    b = requestsBatchStep(b, ok)
    assertTrue(not b.done, "a failure stops nothing")
    b = requestsBatchStep(b, second)
    assertEqual([b.at, b.done, b.failed.code], [4, true, "available"], "all tried, the first failure kept")
    done = requestsBatchStep(requestsBatch(["5"]), ok)
    assertEqual([done.done, done.failed], [true, invalid], "all well")
end sub

sub testMyRequestsKeepTheServersOrderAndSayHowManySeasonsAreIn()
    data = {
        items: [
            reqRequest("available", { id: uid(1), itemId: uid(9), kind: "show", tmdbId: 7, title: "Show", seasons: [{ number: 1, available: true }, { number: 2, available: false }, { number: 3, available: true }] })
            reqRequest("declined", { id: uid(2), tmdbId: 8, reason: "Not for us." })
            { id: uid(3), kind: "movie" }
            reqRequest("pending", { id: uid(4), tmdbId: 9 })
        ]
    }
    mine = requestsMine(data)
    assertTrue(mine.ok, "read")
    assertEqual(reqIds(mine.items), [uid(1), uid(2), uid(4)])
    assertEqual(mine.bad, 1)
    assertEqual(requestsSeasonsLine(mine.items[0]), "2 of 3 seasons available")
    assertEqual(requestsSeasonsLine(mine.items[1]), "", "a movie has none")
    assertEqual(mine.items[1].reason, "Not for us.")
    one = requestsMine({ items: [reqRequest("pending", { kind: "show", seasons: [{ number: 1, available: false }] })] }).items[0]
    assertEqual(requestsSeasonsLine(one), "0 of 1 season available")
    assertEqual(requestsEntryTarget(mine.items[0]), "library", "available, with its item")
    assertEqual(requestsEntryTarget(reqEntry("available", "")), "page", "available, not in the library yet")
    assertEqual(requestsEntryTarget(reqEntry("declined", uid(9))), "page", "only an available one opens the library")
    assertEqual(requestsMine({ items: [] }).items, [], "nothing asked for")
    assertTrue(not requestsMine({ nope: 1 }).ok, "not a list")
end sub

function reqEntry(status as string, itemId as string) as object
    return requestsMine({ items: [reqRequest(status, { itemId: itemId })] }).items[0]
end function

sub testAWithdrawnRequestLeavesTheList()
    items = requestsMine({ items: [reqRequest("pending", { id: uid(1) }), reqRequest("approved", { id: uid(2), tmdbId: 2 })] }).items
    assertEqual(reqIds(requestsWithout(items, uid(1))), [uid(2)])
    assertEqual(reqIds(requestsWithout(items, uid(9))), [uid(1), uid(2)], "one already gone")
end sub

sub testAPageReadsWhatItCanAndSkipsWhatItCannot()
    assertEqual(requestsDetails({ kind: "movie" }), invalid, "no id")
    assertEqual(requestsDetails("nope"), invalid)
    d = requestsDetails(reqTitle(5, "show", { genres: ["Drama", 7], seasons: [reqSeason(1), "x", { name: "no number" }], runtimeMinutes: "long" }))
    assertEqual([d.genres, d.seasons.Count(), d.runtimeMinutes, d.overview, d.parts], [["Drama"], 1, invalid, "", []])
    assertEqual(requestsDetails(reqTitle(5, "movie", { collection: { id: 1, name: "C", parts: [reqTitle(6), { kind: "movie" }] } })).parts.Count(), 1, "a movie of the collection that cannot be read")
end sub
