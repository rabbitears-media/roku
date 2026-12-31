' Sets response to an apiResult. A composite load runs its requests in
' order and answers with the first failure, or with its parts as data.
sub init()
    m.top.functionName = "work"
end sub

' An error raised while answering, as a reply that lacks what the code
' reads, is reported and answers as an unreadable reply.
sub work()
    try
        r = m.top.request
        if apiAnswersAgain(r) then m.replies = {}
        m.top.response = answer(r)
        ' The second answer reads what the refresh just kept, and takes the
        ' rest as the first had it.
        if cacheRefresh(m.cache) and apiAnswersAgain(r) then m.top.response = answer(r)
    catch e
        reportError(e.message, reportTrace(e))
        if m.top.response = invalid or m.top.response.Count() = 0 then m.top.response = apiUnreadable(200)
    end try
    cacheSlotEnd()
end sub

' Hands the scene an error to report, with the load or operation asked as
' its context.
sub reportError(message as dynamic, detail as string)
    context = m.top.request.load
    if context = invalid then context = m.top.request.op
    m.global.clientError = { context: context, message: message, detail: detail }
end sub

function answer(r as object) as object
    ' shortcut: cachefs: is RAM the system shares, evicts when another app
    ' needs it, and empties at reboot, so a launch after one waits on the
    ' server; no other Roku store holds more than the registry's 32 KB.
    m.cache = cacheContext("cachefs:/", cacheSlot, deliver, m.global.cacheExpired, m.replies)
    if r.load = invalid then return send(r.op, r.params, r.query, r.body)
    a = r.args
    if r.load = "grid"
        result = loadGrid(a)
    else if r.load = "gridStates"
        result = loadGridStates(a)
    else if r.load = "details"
        result = loadDetails(a)
    else if r.load = "play"
        result = loadPlay(a)
    else if r.load = "nextEpisode"
        result = loadNextEpisode(a)
    else if r.load = "update"
        result = loadUpdate(a)
    else if r.load = "markAll"
        result = loadMarkAll(a)
    else if r.load = "bif"
        result = loadBif(a)
    else if r.load = "dropBif"
        result = dropBif(a)
    else if r.load = "probe"
        result = loadProbe(a)
    else if r.load = "publics"
        result = loadPublics(a)
    else if r.load = "trust"
        result = loadTrust(a)
    else if r.load = "checked"
        result = loadChecked(a)
    else if r.load = "list"
        result = loadList(a)
    else if r.load = "decor"
        result = loadDecor(a)
    else if r.load = "rest"
        result = sendAll(a.op, a.params, a.query, 0, a.offset)
    else if r.load = "playOrder"
        result = sendAll("listPlaylistPlayOrder", { profileId: a.profileId, playlistId: a.playlistId }, {})
    else if r.load = "media"
        result = loadMedia(a)
    else if r.load = "artist"
        result = loadArtist(a)
    else if r.load = "album"
        result = loadAlbum(a)
    else if r.load = "channel"
        result = loadChannel(a)
    else if r.load = "channelPlay"
        result = loadChannelPlay(a)
    else if r.load = "video"
        result = loadVideo(a)
    else if r.load = "song"
        result = loadSong(a)
    else if r.load = "station"
        result = loadStation(a)
    else if r.load = "favorite"
        result = done({ on: favoriteOf(a.profileId, a.itemId) })
    else if r.load = "container"
        result = loadContainer(a)
    else if r.load = "containerPlay"
        result = loadContainerPlay(a)
    else if r.load = "cacheSize"
        result = loadCacheSize()
    else if r.load = "cacheClear"
        result = loadCacheClear()
    else
        reportError("No load is named " + r.load + ".", "")
        result = apiUnsupported()
    end if
    return result
end function

' Whether a.base is a Rabbit Ears server, asked before the address is
' chosen, for no longer than 5 seconds, in a.trust's mode, the stock
' certificates when none is given.
function loadProbe(a as object) as object
    mode = enumTrustModes().stock
    if a.trust <> invalid then mode = a.trust
    return trustHealth(a.base, mode, limitWaitMs("probe"))
end function

' Whether a.base presents a.key's certificate and is its server: the
' certificate becomes the one every pinned request trusts, then health
' there, with it, must name the key's server.
function loadTrust(a as object) as object
    WriteAsciiFile(trustFile(), a.key.certificate)
    r = loadProbe({ base: a.base, trust: enumTrustModes().pin })
    if trustSame(r, a.key.serverId) then return done({})
    return trustUnconfirmed(r.status)
end function

' a.op's reply, unless the server answered it with what a.reads, as
' lib/mismatch.brs names it, can't use: then what its Health says of that.
function loadChecked(a as object) as object
    r = send(a.op, a.params, a.query, a.body)
    if not mismatchAsks(a.reads, r) then return r
    h = loadProbe({ base: m.global.server, trust: m.global.trust })
    return mismatchFrom(r, h, serverShown(m.global.server))
end function

' { publics }: serverPublics of a.addresses, asking only health, as by
' loadProbe.
function loadPublics(a as object) as object
    return done({ publics: serverPublics(a.addresses, probeHealth) })
end function

function probeHealth(base as string) as object
    return loadProbe({ base: base })
end function

' Watch states keyed by item id; with a parentId only those of the episodes
' and seasons under that show or season. Without one, a server that lists
' watch-state-filters sends only those of kinds, as the songs a profile
' played are states too; any other sends every one.
function statesById(profileId as string, parentId = invalid as dynamic, kinds = invalid as dynamic) as object
    queries = [{}]
    if parentId <> invalid
        queries[0].AddReplace("parentId", parentId)
    else if kinds <> invalid and serverHas(m.global.health, "watch-state-filters")
        queries = []
        for each kind in kinds
            queries.Push({ kind: kind })
        end for
    end if
    byId = {}
    for each query in queries
        r = sendAll("listWatchStates", { profileId: profileId }, query)
        if not r.ok then return r
        for each w in r.data
            byId[w.itemId.ToStr()] = w
        end for
    end for
    return { ok: true, data: byId }
end function

' Watch states that only decorate a screen, as its resume bars: none when
' they fail. Only a movie's and an episode's mark a title.
function decorStates(profileId as string, parentId = invalid as dynamic) as object
    r = statesById(profileId, parentId, [enumKinds().movie, enumKinds().episode])
    if r.ok then return r.data
    return {}
end function

' The states of the titles played last, one page, for the resume bars of a
' details page's shelves: a title in progress is one played lately; none
' when they fail.
' shortcut: a shelf title in progress but not among the 200 played last
' shows no bar; read each shelf title's state if that comes up.
function recentStates(profileId as string) as object
    byId = {}
    r = send("listWatchStates", { profileId: profileId }, { limit: 200 })
    if not r.ok then return byId
    for each w in r.data.items
        byId[w.itemId.ToStr()] = w
    end for
    return byId
end function

' The profile's ShowProgress of showId with its seasons', invalid from a
' server older than 0.59.0, which lacks the operation, or when it fails.
function showProgressOf(profileId as string, showId as string) as dynamic
    r = send("getShowProgress", { profileId: profileId, showId: showId })
    if r.ok then return r.data
    return invalid
end function

' Show progress that only decorates a screen, as its badges: none when it fails.
function decorProgress(profileId as string) as object
    r = progressById(profileId)
    if r.ok then return r.data
    return {}
end function

' The profile's watch states and each show's progress that decorate a
' screen, every one, or with a.items and a.shows, as liveDecorAsk gives
' them, only those titles' states and those shows' progress, named back as
' items and shows for liveMerged.
function loadDecor(a as object) as object
    if not a.DoesExist("items") then return done({ states: decorStates(a.profileId), progress: decorProgress(a.profileId), items: invalid, shows: invalid })
    d = { states: {}, progress: {}, items: a.items, shows: a.shows }
    ' A 404 is a title with none yet; any other failure keeps what is shown.
    for each id in a.items
        r = send("getWatchState", { profileId: a.profileId, itemId: id })
        if r.ok then d.states[id] = r.data else if r.status <> 404 then return r
    end for
    for each id in a.shows
        r = send("getShowProgress", { profileId: a.profileId, showId: id })
        if r.ok then d.progress[id] = r.data else if r.status <> 404 then return r
    end for
    return done(d)
end function

function done(data as object) as object
    return { ok: true, status: 200, data: data, code: "", message: "" }
end function

' Whether itemId is among the profile's favorites; a 404, or any failure,
' shows it as not one.
function favoriteOf(profileId as string, itemId as string) as boolean
    return send("getFavorite", { profileId: profileId, itemId: itemId }).ok
end function

' A 404 means the profile has no watch state for the item yet.
function stateOf(profileId as string, itemId as string) as dynamic
    r = send("getWatchState", { profileId: profileId, itemId: itemId })
    if r.ok then return r.data
    return invalid
end function

function progressById(profileId as string) as object
    r = sendAll("listShowProgress", { profileId: profileId }, {})
    if not r.ok then return r
    byId = {}
    for each p in r.data
        byId[p.showId.ToStr()] = p
    end for
    return { ok: true, data: byId }
end function

' A library's titles with what its filters, badges and captions read: watch
' states, each show's progress, and the genres the titles carry. With
' kidsOnly, the titles are only kids' content, which an adult who hides it
' is otherwise not listed.
function loadGrid(a as object) as object
    q = { kind: a.kind }
    if a.kidsOnly = true then q.AddReplace("kidsContent", true)
    items = sendAll("listItems", {}, q)
    if not items.ok then return items
    r = loadGridStates(a)
    if not r.ok then return r
    data = r.data
    data.items = items.data
    data.genres = libraryGenres(items.data)
    return done(data)
end function

' What a watch state or a favorite moves in a grid: the profile's states,
' each show's progress and the favorites of the kind.
function loadGridStates(a as object) as object
    states = statesById(a.profileId, invalid, [a.kind])
    if not states.ok then return states
    data = { states: states.data, progress: {}, favorites: {} }
    ' Favorites only feed their filter; failing them leaves it empty.
    favorites = sendAll("listFavorites", { profileId: a.profileId }, { kind: a.kind })
    if favorites.ok then data.favorites = libraryFavoriteIds(favorites.data)
    if a.kind = enumKinds().show
        progress = progressById(a.profileId)
        if not progress.ok then return progress
        data.progress = progress.data
    end if
    return done(data)
end function

' The genres of the items' libraries by name. Genres only fill the Genre
' select; failing them leaves it out.
function genresOf(items as object) as object
    genres = []
    seen = {}
    for each libraryId in libraryIdsOf(items)
        r = sendAll("listGenres", {}, { libraryId: libraryId })
        if r.ok
            for each g in r.data
                if not seen.DoesExist(g.name)
                    seen[g.name] = true
                    genres.Push(g)
                end if
            end for
        end if
    end for
    genres.SortBy("name")
    return genres
end function

' Every edition's files of the item; empty when they fail to load.
function filesOf(itemId as string) as object
    r = send("listMediaFiles", {}, { itemId: itemId })
    if r.ok then return r.data.items
    return []
end function

function firstFile(itemId as string, edition = invalid as dynamic, playing = invalid as dynamic) as dynamic
    return libraryEditionFile(filesOf(itemId), edition, playing)
end function

' The occasions in season the title is in, each with its other titles, as a
' details page's rows; a failure leaves the rows out.
function occasionsOf(a as object, item as object) as object
    r = send("listActiveOccasions", { profileId: a.profileId }, { date: formatToday(), itemId: item.id })
    if not r.ok then return []
    active = []
    lists = []
    for each o in r.data.items
        l = send("listItems", {}, { occasionId: o.id, limit: 21 })
        if not l.ok then return []
        active.Push(o)
        lists.Push(l.data.items)
    end for
    return libraryOccasionRelated(active, lists, item.id)
end function

' Credits, the file, the verdict and what relates only decorate details;
' failing them leaves the screen without those lines.
sub decorate(d as object, item as object)
    credits = send("getItemCredits", { itemId: item.id })
    if credits.ok then d.credits = credits.data
    related = send("getItemRelated", { itemId: item.id })
    if related.ok then d.related = related.data
    d.files = filesOf(item.id)
    d.file = libraryEditionFile(d.files, invalid)
    verdict = send("checkPlayability", { itemId: item.id }, {}, checkedSnapshot({ auto: true }))
    if verdict.ok then d.playability = verdict.data
end sub

' The first episode of the season after a finale of season, never the
' specials; invalid after the series finale or when a lookup fails.
function nextSeasonPremiere(season as object) as dynamic
    seasons = sendAll("listItems", {}, { parentId: season.parentId })
    if not seasons.ok then return invalid
    later = libraryNextSeason(seasons.data, season.seasonNumber)
    if later = invalid then return invalid
    eps = send("listItems", {}, { parentId: later.id, limit: 1 })
    if eps.ok and eps.data.items.Count() > 0 then return eps.data.items[0]
    return invalid
end function

' A read with kept set, for watch changes alone, holds only the states and
' progress, kept: true; the page keeps the rest as it drew it.
function loadDetails(a as object) as object
    r = send("getItem", { itemId: a.itemId })
    if not r.ok then return r
    item = r.data
    if not libraryKnownItemKind(item.kind) then return apiUnsupported()
    k = enumKinds()
    d = { item: item }
    showId = item.id
    if item.kind = k.season then showId = item.parentId
    if item.kind = k.episode
        season = send("getItem", { itemId: item.parentId })
        if not season.ok then return season
        d.season = season.data
        showId = season.data.parentId
    end if
    failed = detailStates(d, a, item, showId)
    if failed <> invalid then return failed
    if a.kept = true
        d.kept = true
        return done(d)
    end if
    d.credits = { cast: [], crew: [] }
    d.favorite = favoriteOf(a.profileId, item.id)
    if item.kind = k.movie or item.kind = k.show then d.occasions = occasionsOf(a, item)
    if item.kind = k.movie
        decorate(d, item)
    else if item.kind = k.episode
        show = send("getItem", { itemId: showId })
        if not show.ok then return show
        d.show = show.data
        decorate(d, item)
    else
        if item.kind = k.season
            show = send("getItem", { itemId: showId })
            if not show.ok then return show
            d.show = show.data
            d.seasons = [item]
        else
            credits = send("getItemCredits", { itemId: item.id })
            if credits.ok then d.credits = credits.data
            seasons = sendAll("listItems", {}, { parentId: item.id })
            if not seasons.ok then return seasons
            d.seasons = librarySpecialsLast(seasons.data)
        end if
        d.episodes = {}
        for each s in d.seasons
            eps = sendAll("listItems", {}, { parentId: s.id })
            if not eps.ok then return eps
            d.episodes[s.id.ToStr()] = eps.data
        end for
    end if
    return done(d)
end function

' { episode }, the one a show's or season's Play plays, as loadDetails reads
' it from the episodes and their states; invalid for none. a.show is whether
' a.itemId is a show, else a season.
function loadNextEpisode(a as object) as object
    seasons = [{ id: a.itemId }]
    if a.show
        r = sendAll("listItems", {}, { parentId: a.itemId })
        if not r.ok then return r
        seasons = librarySpecialsLast(r.data)
    end if
    all = []
    for each s in seasons
        eps = sendAll("listItems", {}, { parentId: s.id })
        if not eps.ok then return eps
        all.Append(eps.data)
    end for
    states = statesById(a.profileId, a.itemId)
    if not states.ok then return states
    n = libraryNextEpisode(all, states.data)
    if n < 0 then return done({ episode: invalid })
    return done({ episode: all[n] })
end function

' The watch states a details page reads, and a movie's or an episode's own
' state or a show's or a season's progress, into d; a failure's answer,
' else invalid.
function detailStates(d as object, a as object, item as object, showId as string) as dynamic
    k = enumKinds()
    if item.kind = k.movie or item.kind = k.episode
        if item.kind = k.movie then d.states = recentStates(a.profileId) else d.states = decorStates(a.profileId, showId)
        d.state = stateOf(a.profileId, item.id)
        return invalid
    end if
    states = statesById(a.profileId, item.id)
    if not states.ok then return states
    d.states = states.data
    ' A show's occasion shelves hold titles outside it.
    if item.kind = k.show then d.states.Append(recentStates(a.profileId))
    d.progress = showProgressOf(a.profileId, showId)
    return invalid
end function

' Starts the session with a fresh snapshot, and gathers what the player
' shows around the stream: titles, the file's facts and the next episode.
function loadPlay(a as object) as object
    ' Item operations serve only movies and TV; a YouTube video has its own.
    if a.video
        r = send("getYouTubeVideo", { videoId: a.itemId })
    else
        r = send("getItem", { itemId: a.itemId })
    end if
    if not r.ok then return r
    item = r.data
    p = { item: item, title: "", subtitle: "", nextId: invalid, source: {}, subtitles: [], chapters: [], audio: [] }
    if a.video
        p.title = item.title
        p.subtitle = item.channelTitle
    else
        p.title = itemTitle(item)
    end if
    ' A video has no kind to compare.
    if not a.video and item.kind = enumKinds().episode
        if item.showTitle <> invalid then p.title = item.showTitle
        p.subtitle = formatEpisodeLine(item)
        siblings = sendAll("listItems", {}, { parentId: item.parentId })
        nextUp = invalid
        if siblings.ok then nextUp = libraryEpisodeAfter(siblings.data, item.id)
        if siblings.ok and nextUp = invalid
            ' The episode names its show and, as scanned, its season's number.
            season = { ok: true, data: { parentId: item.showId, seasonNumber: item.seasonNumber } }
            if item.showId = invalid or item.seasonNumber = invalid then season = send("getItem", { itemId: item.parentId })
            if season.ok then nextUp = nextSeasonPremiere(season.data)
        end if
        if nextUp <> invalid then p.nextId = nextUp.id
    end if
    s = send("startPlayback", {}, {}, apiPlaybackBody(a, checkedSnapshot(a.quality)))
    if not s.ok then return s
    p.stream = s.data
    describeFile(p, item, a.editionId, s.data.mediaFileId)
    return done(p)
end function

' The player's facts of the file in play, the stream's mediaFileId:
' container, chapters, the video codec and the subtitles the viewer may
' pick. A stream that names no file is taken to play the edition's first.
sub describeFile(p as object, item as object, editionId as dynamic, playing as dynamic)
    edition = invalid
    if editionId <> invalid then edition = libraryEdition(item.editions, editionId)
    file = firstFile(item.id, edition, playing)
    if file = invalid then return
    p.Append(libraryFileFacts(file))
end sub

' Tunes in with a fresh snapshot: the stream and what is on, with a video
' program's file facts; or, answered off_air, what the station is doing and
' resumesAt. A song needs no facts.
function loadStation(a as object) as object
    r = send("startStationPlayback", { stationId: a.stationId }, {}, apiStationBody(a, checkedSnapshot(a.quality)))
    if r.ok
        p = { stream: r.data.stream, onAir: r.data.onAir, source: {}, subtitles: [], chapters: [], audio: [] }
        now = r.data.onAir.now
        if now.item <> invalid
            ' Only getItem names the editions.
            item = send("getItem", { itemId: now.itemId })
            if item.ok then describeFile(p, item.data, now.editionId, p.stream.mediaFileId) else describeFile(p, now.item, invalid, p.stream.mediaFileId)
        end if
        return done(p)
    end if
    if r.code <> enumErrors().offAir then return r
    s = send("getStation", { stationId: a.stationId })
    if not s.ok then return s
    return done({ onAir: s.data.onAir, resumesAt: r.data.resumesAt })
end function

' A mid-playback change: the position first, since group updates carry
' none and the server resumes a restarted stream from it, then each
' { op, body } in order. The last update carries the stream to play.
function loadUpdate(a as object) as object
    path = { sessionId: a.sessionId }
    send("reportPlaybackPosition", path, {}, { positionMs: a.positionMs, paused: a.paused = true })
    r = invalid
    for each u in a.updates
        r = send(u.op, path, {}, u.body)
        if not r.ok then return r
    end for
    return r
end function

' A batch of a listing from a.offset, up to a.max rows, with the load for the next. A play
' order's rows come as the playables they stand for.
function loadList(a as object) as object
    offset = 0
    if a.offset <> invalid then offset = a.offset
    max = 2000
    if a.max <> invalid then max = a.max
    result = sendAll(a.op, a.params, a.query, max, offset)
    result.rest = apiNextBatch(a.op, a.params, a.query, result.nextOffset)
    if a.op = "listPlaylistPlayOrder" and result.ok then result.data = playOrderFrom(result.data, invalid).playables
    ' The profile's states cover every later batch too.
    if a.statesFor <> invalid and result.ok then result.states = decorStates(a.statesFor)
    if a.progressFor <> invalid and result.ok then result.progress = decorProgress(a.progressFor)
    return result
end function

function loadMarkAll(a as object) as object
    ' One request, so the server publishes one event and nothing is half marked.
    return send("putWatchStates", { profileId: a.profileId }, {}, { itemIds: a.itemIds, watched: a.watched })
end function

' Fetches the stream's BIF to tmp: and cuts every frame to its
' bifFrameFile, which the player shows as it is. The render thread may not
' touch files, so this task does all of it; the BIF itself goes once cut.
function loadBif(a as object) as object
    file = bifFile(a.sessionId)
    xfer = transfer(a.url)
    reply = finish(xfer, xfer.AsyncGetToFile(file), limitWaitMs("request"))
    if reply.code <> 200 then return apiResult(reply.code, "")
    head = CreateObject("roByteArray")
    head.ReadFile(file, 0, 64)
    if head.Count() < 64 then return apiResult(0, "")
    bytes = CreateObject("roByteArray")
    bytes.ReadFile(file, 0, bifHeaderBytes(head))
    index = bifIndex(bytes)
    if index = invalid
        reportError("The previews could not be read.", "bif " + bytes.Count().ToStr() + " bytes")
        return apiResult(0, "")
    end if
    for n = 0 to index.frames.Count() - 1
        frame = index.frames[n]
        bytes.ReadFile(file, frame.offset, frame.length)
        bytes.WriteFile(bifFrameFile(a.sessionId, n))
    end for
    DeleteFile(file)
    return done({ index: index })
end function

' { library, art }: the bytes of the answers and artwork kept. The render
' thread may not touch files, so this task measures and clears them.
function loadCacheSize() as object
    return done({ library: cacheSize("cachefs:/"), art: cacheSize(artDir()) })
end function

' Deletes what is kept, then answers as loadCacheSize; the artwork loader
' forgets the files that went.
function loadCacheClear() as object
    cacheClear("cachefs:/")
    cacheClear(artDir())
    m.global.art.forget = true
    return loadCacheSize()
end function

' Deletes a session's BIF and frames from tmp:, which outlives the player.
function dropBif(a as object) as object
    fs = CreateObject("roFileSystem")
    for each pattern in bifPatterns(a.sessionId)
        for each name in fs.Match("tmp:/", pattern)
            fs.Delete("tmp:/" + name)
        end for
    end for
    return done({})
end function

' A Music or YouTube tab's view: its listing in the chosen sort with the
' filters in a.on and a.filterId, the Genre menu's genres for Music, and
' every channel for YouTube's Channel menu and captions. total is the
' rows that match, when known, and all, while a filter is on, those that
' match none. list, for a Songs list that pages, is the load of its rows
' whether or not any remain; invalid for one loaded whole by Favorites or
' reversal.
' shortcut: Favorites of artists and channels, and of any list on a server
' without favorites-filter, loads every page and keeps the profile's
' favorites; slow on a very large library.
function loadMedia(a as object) as object
    on = a.on
    if on = invalid then on = {}
    served = mediaServes(a.chip)
    favoritesServed = served.favorite and on.DoesExist("favorites")
    listing = libraryMediaQuery(a.sort, a.reversed = true, on, a.keep, served)
    ' AddReplace keeps a key's case; dot assignment would lowercase it.
    q = listing.query
    reversed = listing.reversed
    max = listing.max
    rest = invalid
    list = invalid
    if a.kind = enumLibraries().music
        if a.filterId <> invalid then q.AddReplace("genreId", a.filterId)
        ops = { albums: "listMusicAlbums", artists: "listMusicArtists", songs: "listMusicSongs" }
        if a.chip = "playlists"
            r = sendAll("listPlaylists", { profileId: a.profileId }, { kind: enumLibraries().music })
        else if a.chip = "stations"
            r = sendAll("listStations", {}, { kind: enumLibraries().music })
        else
            r = sendAll(ops[a.chip], {}, q, max)
            rest = apiNextBatch(ops[a.chip], {}, q, r.nextOffset)
            if a.chip = "songs" and max > 0 then list = { op: ops.songs, params: {}, query: q }
        end if
        if not r.ok then return r
        data = { items: r.data, rest: rest, list: list, genres: [], channels: [], total: r.total, all: r.total }
        if a.genres = true then data.genres = genresOf(r.data)
        if a.filterId <> invalid or favoritesServed
            whole = send(ops[a.chip], {}, { limit: 1 })
            data.all = invalid
            if whole.ok then data.all = whole.data.total
        end if
        if on.DoesExist("favorites") and not favoritesServed
            kept = favoritesOnly(r.data, a.profileId, libraryFavoriteKind(a.chip))
            if not kept.ok then return kept
            data.items = kept.data
            data.total = kept.data.Count()
        end if
        if reversed then data.items = libraryReversed(data.items, a.sort)
        return done(data)
    end if
    if a.chip = "playlists" or a.chip = "stations"
        if a.chip = "playlists" then r = sendAll("listPlaylists", { profileId: a.profileId }, { kind: enumLibraries().youtube }) else r = sendAll("listStations", {}, { kind: enumLibraries().youtube })
        if not r.ok then return r
        return done({ items: r.data, rest: invalid, genres: [], channels: [], total: r.total, all: r.total })
    end if
    data = { items: [], rest: invalid, genres: [], channels: [], total: invalid, all: invalid }
    if a.chip = "channels"
        r = sendAll("listYouTubeChannels", {}, q)
        if not r.ok then return r
        data.items = r.data
        if on.DoesExist("unwatched")
            data.all = r.data.Count()
            data.items = []
            for each c in r.data
                if c.unwatchedCount > 0 then data.items.Push(c)
            end for
            data.total = data.items.Count()
        end if
        if on.DoesExist("favorites")
            data.all = r.data.Count()
            kept = favoritesOnly(data.items, a.profileId, libraryFavoriteKind(a.chip))
            if not kept.ok then return kept
            data.items = kept.data
            data.total = kept.data.Count()
        end if
        if reversed then data.items = libraryReversed(data.items, a.sort)
        return done(data)
    end if
    ' Videos' channel picks, which the view keeps once it has them.
    if a.channels = true
        channels = sendAll("listYouTubeChannels", {}, { sort: "title" })
        if not channels.ok then return channels
        data.channels = channels.data
    end if
    q = libraryVideoQuery(q, on, a.filterId)
    r = sendAll("listYouTubeVideos", {}, q, max)
    if not r.ok then return r
    data.items = r.data
    data.rest = apiNextBatch("listYouTubeVideos", {}, q, r.nextOffset)
    if favoritesServed then data.total = r.total
    if on.DoesExist("favorites") and not favoritesServed
        kept = favoritesOnly(r.data, a.profileId, libraryFavoriteKind(a.chip))
        if not kept.ok then return kept
        data.items = kept.data
        data.total = kept.data.Count()
    end if
    if reversed then data.items = libraryReversed(data.items, a.sort)
    return done(data)
end function

' What a server that lists list-order and favorites-filter takes over of
' the chip's listing: { order, favorite }. Artists have neither; channels
' only a direction.
function mediaServes(chip as string) as object
    health = m.global.health
    return {
        order: serverHas(health, "list-order") and (chip = "albums" or chip = "songs" or chip = "channels" or chip = "videos")
        favorite: serverHas(health, "favorites-filter") and (chip = "albums" or chip = "songs" or chip = "videos")
    }
end function

' items that the profile favorited as kind, in their order.
function favoritesOnly(items as object, profileId as string, kind as string) as object
    r = sendAll("listFavorites", { profileId: profileId }, { kind: kind })
    if not r.ok then return r
    return done(libraryFilter(items, { favorites: true }, {}, {}, libraryFavoriteIds(r.data)))
end function

' Artist details: the artist, Popular's five and the albums newest first.
function loadArtist(a as object) as object
    artist = send("getMusicArtist", { artistId: a.artistId })
    if not artist.ok then return artist
    popular = send("listMusicSongs", {}, { artistId: a.artistId, sort: "popular", limit: 5 })
    if not popular.ok then return popular
    albums = sendAll("listMusicAlbums", {}, { artistId: a.artistId, sort: "year" })
    if not albums.ok then return albums
    return done({ artist: artist.data, popular: popular.data.items, albums: albums.data, favorite: favoriteOf(a.profileId, a.artistId), songFavorites: songFavoriteIds(a.profileId, { artistId: a.artistId }) })
end function

' Album details: the album and its songs in disc then track order.
function loadAlbum(a as object) as object
    album = send("getMusicAlbum", { albumId: a.albumId })
    if not album.ok then return album
    songs = sendAll("listMusicSongs", {}, { albumId: a.albumId })
    if not songs.ok then return songs
    return done({ album: album.data, songs: songs.data, favorite: favoriteOf(a.profileId, a.albumId), songFavorites: songFavoriteIds(a.profileId, { albumId: a.albumId }) })
end function

' The songs the profile starred, keyed by id, among those owner, { albumId }
' or { artistId }, names; a server without favorites-filter has every
' starred song paged in. None when the list fails.
function songFavoriteIds(profileId as string, owner as object) as object
    if serverHas(m.global.health, "favorites-filter")
        q = { favorite: true }
        q.Append(owner)
        r = sendAll("listMusicSongs", {}, q)
        out = {}
        if r.ok
            for each s in r.data
                out[s.id.ToStr()] = true
            end for
        end if
        return out
    end if
    r = sendAll("listFavorites", { profileId: profileId }, { kind: enumKinds().song })
    if r.ok then return libraryFavoriteIds(r.data)
    return {}
end function

' A playlist's or collection's place for the profile: its rows in play order,
' none for a music playlist, which keeps no place, the progress through them,
' invalid for none, its star, the profile's watch states, none for a music
' playlist, whose rows show none, and holder, the playlist or collection as
' it stands now for its watch step, invalid for a music playlist or when it
' fails. With a.entries, a playlist's entries too, the first batch, or more
' to reach entry a.keep, and rest, the batch after it.
function loadContainer(a as object) as object
    rows = { ok: true, data: [] }
    progress = invalid
    holder = { ok: false }
    if a.kind = enumKinds().playlist
        if not a.music
            rows = sendAll("listPlaylistPlayOrder", { profileId: a.profileId, playlistId: a.id }, {})
            p = send("getPlaylistProgress", { profileId: a.profileId, playlistId: a.id })
            if p.ok then progress = p.data
            holder = send("getPlaylist", { profileId: a.profileId, playlistId: a.id })
        end if
    else
        rows = sendAll("listCollectionMovies", { collectionId: a.id }, {})
        p = send("getCollectionProgress", { profileId: a.profileId, collectionId: a.id })
        if p.ok then progress = p.data
        holder = send("getCollection", { collectionId: a.id })
    end if
    if not rows.ok then return rows
    d = { rows: rows.data, progress: progress, favorite: favoriteOf(a.profileId, a.id), states: {}, holder: invalid }
    if not a.music then d.states = decorStates(a.profileId)
    if holder.ok then d.holder = holder.data
    if a.entries = true
        params = { profileId: a.profileId, playlistId: a.id }
        entries = sendAll("listPlaylistEntries", params, {}, limitRowsTo(2000, a.keep))
        if not entries.ok then return entries
        d.entries = entries.data
        d.rest = apiNextBatch("listPlaylistEntries", params, {}, entries.nextOffset)
    end if
    return done(d)
end function

' What containerPlay plays from: the rows and progress of a playlist of
' movies, tv or YouTube or of a collection, as loadContainer reads them, and
' states, the watch state of the movie a collection's Play starts, at its
' place or with a.restart its first, whose edition it resumes in.
function loadContainerPlay(a as object) as object
    if a.kind = enumKinds().playlist
        rows = sendAll("listPlaylistPlayOrder", { profileId: a.profileId, playlistId: a.id }, {})
        p = send("getPlaylistProgress", { profileId: a.profileId, playlistId: a.id })
    else
        rows = sendAll("listCollectionMovies", { collectionId: a.id }, {})
        p = send("getCollectionProgress", { profileId: a.profileId, collectionId: a.id })
    end if
    if not rows.ok then return rows
    d = { rows: rows.data, progress: invalid, states: {} }
    if p.ok then d.progress = p.data
    place = controlsContainerPlay(d.progress, d.rows)
    if a.kind = enumKinds().collection and place <> invalid
        movie = d.rows[place.index]
        if a.restart then movie = d.rows[0]
        state = stateOf(a.profileId, movie.id)
        if state <> invalid then d.states[movie.id.ToStr()] = state
    end if
    return done(d)
end function

' Channel details: the channel, resume, the newest of its videos in
' progress, which its Play resumes, invalid for none, its star and its
' videos newest first, the first batch, or more to reach video a.keep, with
' rest, the batch after it; or with a.videoIds, those videos alone as they
' stand now.
function loadChannel(a as object) as object
    r = send("getYouTubeChannel", { channelId: a.channelId })
    if not r.ok then return r
    going = send("listYouTubeVideos", {}, { channelId: a.channelId, inProgress: true, sort: "newest", limit: 1 })
    if not going.ok then return going
    d = { channel: r.data, resume: invalid, favorite: favoriteOf(a.profileId, a.channelId), videos: [], rest: invalid }
    if going.data.items.Count() > 0 then d.resume = going.data.items[0]
    if a.videoIds <> invalid
        for each id in a.videoIds
            v = send("getYouTubeVideo", { videoId: id })
            if not v.ok then return v
            d.videos.Push(v.data)
        end for
        return done(d)
    end if
    q = { channelId: a.channelId, sort: "newest" }
    videos = sendAll("listYouTubeVideos", {}, q, limitRowsTo(400, a.keep))
    if not videos.ok then return videos
    d.videos = videos.data
    d.rest = apiNextBatch("listYouTubeVideos", {}, q, videos.nextOffset)
    return done(d)
end function

' What a channel's Play plays, as loadChannel would answer it with no more
' than that: resume, else videos, its newest alone, none for no videos.
function loadChannelPlay(a as object) as object
    going = send("listYouTubeVideos", {}, { channelId: a.channelId, inProgress: true, sort: "newest", limit: 1 })
    if not going.ok then return going
    if going.data.items.Count() > 0 then return done({ resume: going.data.items[0], videos: [] })
    newest = send("listYouTubeVideos", {}, { channelId: a.channelId, sort: "newest", limit: 1 })
    if not newest.ok then return newest
    return done({ resume: invalid, videos: newest.data.items })
end function

' Video details: the video, its file and this device's verdict, its
' neighbors in its channel and four more from it.
function loadVideo(a as object) as object
    r = send("getYouTubeVideo", { videoId: a.videoId })
    if not r.ok then return r
    d = { video: r.data, file: firstFile(a.videoId), playability: invalid, related: invalid, more: [], channel: invalid, favorite: favoriteOf(a.profileId, a.videoId) }
    ' The channel's audience is what For names; without it More has none.
    channel = send("getYouTubeChannel", { channelId: r.data.channelId })
    if channel.ok then d.channel = channel.data
    verdict = send("checkPlayability", { itemId: a.videoId }, {}, checkedSnapshot({ auto: true }))
    if verdict.ok then d.playability = verdict.data
    related = send("getYouTubeVideoRelated", { videoId: a.videoId })
    if related.ok then d.related = related.data
    more = send("listYouTubeVideos", {}, { channelId: r.data.channelId, sort: "newest", limit: 5 })
    if more.ok
        for each v in more.data.items
            if v.id <> a.videoId and d.more.Count() < 4 then d.more.Push(v)
        end for
    end if
    return done(d)
end function

' An audio-only session for one song from its start, or from positionMs
' for a song held when a station stopped; playlistId stamps the playlist as
' recently played.
function loadSong(a as object) as object
    body = { profileId: a.profileId, itemId: a.songId, positionMs: 0, snapshot: checkedSnapshot({}) }
    if a.positionMs <> invalid then body.AddReplace("positionMs", a.positionMs)
    if a.playlistId <> invalid then body.AddReplace("playlistId", a.playlistId)
    return send("startPlayback", {}, {}, body)
end function
