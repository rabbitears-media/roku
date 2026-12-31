' What the browse screens show, from items and the profile's watch state.

function libraryInProgress(state as dynamic) as boolean
    return state <> invalid and state.positionMs > 0
end function

' In minutes; invalid when unknown, as a video without a probed duration.
function libraryRuntimeOf(e as object) as dynamic
    if e.video
        if e.item.durationMs = invalid then return invalid
        return Int(e.item.durationMs / 60000)
    end if
    if e.item.metadata <> invalid then return e.item.metadata.runtimeMinutes
    return invalid
end function

' S2 E4 · Woe's Hollow · 23m left in progress; a next episode not yet
' started reads S4 E1 · 49m, a video Channel · 12m left.
function libraryProgressLine(e as object) as string
    runtime = libraryRuntimeOf(e)
    if e.video
        left = formatLeft(runtime, e.state.positionMs)
        if left = "" then return e.item.channelTitle
        return e.item.channelTitle + " · " + left
    end if
    if not libraryInProgress(e.state)
        line = formatEpisodeCode(e.item)
        if formatRuntime(runtime) <> "" then line = line + " · " + formatRuntime(runtime)
        return line
    end if
    left = formatLeft(runtime, e.state.positionMs)
    if e.item.kind <> enumKinds().episode then return left
    line = formatEpisodeLine(e.item)
    if left <> "" then line = line + " · " + left
    return line
end function

' Index of the episode Play or Resume starts, among the regular episodes
' unless there are only specials: libraryResumePoint's, else the first
' unwatched, else the first; -1 without episodes. states is keyed by item id.
function libraryNextEpisode(episodes as object, states as object) as integer
    regular = []
    for i = 0 to episodes.Count() - 1
        n = episodes[i].seasonNumber
        if n = invalid or n <> 0 then regular.Push(i)
    end for
    if regular.Count() = 0
        for i = 0 to episodes.Count() - 1
            regular.Push(i)
        end for
    end if
    if regular.Count() = 0 then return -1
    items = []
    for each i in regular
        items.Push(episodes[i])
    end for
    k = libraryResumePoint(items, states)
    if k >= 0 then return regular[k]
    for k = 0 to regular.Count() - 1
        w = states[episodes[regular[k]].id.ToStr()]
        if w = invalid or not w.watched then return regular[k]
    end for
    return regular[0]
end function

' Index of the item of items, in play order, in progress and played latest,
' else the one right after the latest watched, watched or not; -1 for
' neither. states is keyed by item id.
function libraryResumePoint(items as object, states as object) as integer
    started = -1
    startedAt = ""
    watched = -1
    watchedAt = ""
    for k = 0 to items.Count() - 1
        w = states[items[k].id.ToStr()]
        if w <> invalid
            at = ""
            if w.lastPlayedAt <> invalid then at = w.lastPlayedAt
            if libraryInProgress(w) and (started < 0 or at > startedAt)
                started = k
                startedAt = at
            end if
            if w.watched and (watched < 0 or at > watchedAt)
                watched = k
                watchedAt = at
            end if
        end if
    end for
    if started >= 0 then return started
    if watched >= 0 and watched + 1 < items.Count() then return watched + 1
    return -1
end function

' The episode after itemId among its season's episodes, in order; invalid
' after the season finale.
function libraryEpisodeAfter(siblings as object, itemId as string) as dynamic
    for i = 0 to siblings.Count() - 2
        if siblings[i].id = itemId then return siblings[i + 1]
    end for
    return invalid
end function

' The season whose first episode follows a finale of seasonNumber: the
' lowest numbered after it, never the specials, season 0; invalid after the
' series finale.
function libraryNextSeason(seasons as object, seasonNumber as integer) as dynamic
    pick = invalid
    for each s in seasons
        if s.seasonNumber > seasonNumber and s.seasonNumber > 0 and (pick = invalid or s.seasonNumber < pick.seasonNumber) then pick = s
    end for
    return pick
end function

' A show's seasons in play order: as listed, with the specials, season 0,
' last.
function librarySpecialsLast(seasons as object) as object
    out = []
    specials = []
    for each s in seasons
        if s.seasonNumber = 0 then specials.Push(s) else out.Push(s)
    end for
    out.Append(specials)
    return out
end function

' Home as the server assembled it, for drawing: hero, the first of Continue
' watching, and rows in the server's order, each { title, tiles, entries,
' occasion } with tiles progress, next, station, title or video. A progress
' or next entry is { item, state, show, video }, video true when item is a
' YouTube video, which is its own state; the others are the station, item
' or video itself. states, keyed by item id, and progress, ShowProgress
' keyed by show id, are what the title tiles read.
function libraryHome(home as object) as object
    model = { hero: invalid, rows: [], states: {}, progress: {} }
    kinds = {
        continue_watching: { title: "Also in progress", tiles: "progress" }
        next_up: { title: "Next up", tiles: "next" }
        on_now: { title: "On now", tiles: "station" }
        occasion: { title: "", tiles: "title" }
        recently_added: { title: "Recently added", tiles: "title" }
        new_videos: { title: "New from your channels", tiles: "video" }
    }
    for each r in home.rows
        kind = kinds[r.kind]
        if kind <> invalid and r.entries.Count() > 0
            row = { title: kind.title, tiles: kind.tiles, entries: [], occasion: r.occasion }
            if r.occasion <> invalid
                row.title = r.occasion.name
                h = r.occasion.headline
                if h <> invalid and GetInterface(h, "ifString") <> invalid and h.Trim() <> "" then row.title = h
            end if
            for each e in r.entries
                if e.watchState <> invalid then model.states[e.watchState.itemId.ToStr()] = e.watchState
                if e.showProgress <> invalid then model.progress[e.showProgress.showId.ToStr()] = e.showProgress
                if e.station <> invalid
                    row.entries.Push(e.station)
                else if row.tiles = "video"
                    row.entries.Push(e.video)
                else if row.tiles = "title"
                    row.entries.Push(e.item)
                else if e.video <> invalid
                    row.entries.Push({ item: e.video, state: e.video, show: invalid, video: true, playlist: e.playlist, playlistProgress: e.playlistProgress })
                else
                    row.entries.Push({ item: e.item, state: e.watchState, show: e.show, video: false, playlist: e.playlist, playlistProgress: e.playlistProgress, collection: e.collection, collectionProgress: e.collectionProgress })
                end if
            end for
            if r.kind = "continue_watching"
                model.hero = row.entries.Shift()
                if row.entries.Count() > 0 then model.rows.Push(row)
            else
                model.rows.Push(row)
            end if
        end if
    end for
    return model
end function

function libraryHomeEmpty(model as object) as boolean
    return model.hero = invalid and model.rows.Count() = 0
end function

' What Home says in place of its rows, from getHome's answer r and its
' model: why it failed, that it has nothing yet, or "" to draw the rows.
function libraryHomeNotice(r as object, model as dynamic) as string
    if not r.ok then return "Couldn't load Home: " + r.message
    if libraryHomeEmpty(model) then return "Nothing here yet."
    return ""
end function

' The row kinds Home reads again for what it owes, as owe names it: the
' watch rows for watch changes, On now alone for a station's, and invalid,
' every row, for anything else.
function libraryHomeKinds(owed as object) as dynamic
    kinds = ["on_now"]
    for each what in owed
        if what = "watch"
            kinds = ["continue_watching", "next_up", "on_now"]
        else if what <> "stationVersion"
            return invalid
        end if
    end for
    return kinds
end function

' The row kinds of two reads of Home, a and b, together; invalid when either
' reads every row.
function libraryHomeUnion(a as dynamic, b as dynamic) as dynamic
    if a = invalid or b = invalid then return invalid
    kinds = []
    seen = {}
    for each k in a
        kinds.Push(k)
        seen[k] = true
    end for
    for each k in b
        if not seen.DoesExist(k) then kinds.Push(k)
    end for
    return kinds
end function

' Home's answer home with each row of kinds as fresh, getHome's answer for
' those kinds alone, has it: replaced, added where homeRows, the profile's
' Account.homeRows, places its kind, or gone when fresh has none.
function libraryHomePatched(home as object, fresh as object, kinds as object, homeRows as dynamic) as object
    order = ["continue_watching"]
    if homeRows <> invalid
        for each r in homeRows
            order.Push(r.kind)
        end for
    end if
    order.Append(["next_up", "on_now", "occasion", "recently_added", "new_videos"])
    place = {}
    for i = 0 to order.Count() - 1
        if not place.DoesExist(order[i]) then place[order[i]] = i
    end for
    read = {}
    for each k in kinds
        read[k] = true
    end for
    rows = []
    for each r in home.rows
        if not read.DoesExist(r.kind) then rows.Push(r)
    end for
    for each f in fresh.rows
        if read.DoesExist(f.kind)
            out = []
            for each r in rows
                if f <> invalid and place[r.kind] <> invalid and place[r.kind] > place[f.kind]
                    out.Push(f)
                    f = invalid
                end if
                out.Push(r)
            end for
            if f <> invalid then out.Push(f)
            rows = out
        end if
    end for
    return { rows: rows }
end function

' What each row of model draws, for libraryHomeStaleRows: the row, and for a
' title row the marks its tiles read from the model.
function libraryHomeRowSigs(model as object) as object
    sigs = []
    for each group in model.rows
        sig = FormatJson(group)
        if group.tiles = "title"
            for each item in group.entries
                id = item.id.ToStr()
                sig += FormatJson([model.states[id], model.progress[id]])
            end for
        end if
        sigs.Push({ tiles: group.tiles, sig: sig })
    end for
    return sigs
end function

' The places of the rows whose sigs differ from the drawn ones, or invalid
' when a row appeared, went or changed kind, which shifts the rest. A sig
' FormatJson could not write always differs.
function libraryHomeStaleRows(drawn as dynamic, sigs as object) as dynamic
    if drawn = invalid or drawn.Count() <> sigs.Count() then return invalid
    stale = []
    for i = 0 to sigs.Count() - 1
        if drawn[i].tiles <> sigs[i].tiles then return invalid
        if sigs[i].sig = "" or drawn[i].sig <> sigs[i].sig then stale.Push(i)
    end for
    return stale
end function

' A details page's occasion rows, as libraryRelated's shelves: each active
' occasion's titles but itemId, titled with the occasion's name; one left
' with no title has no row.
function libraryOccasionRelated(active as object, lists as object, itemId as string) as object
    rows = []
    for i = 0 to active.Count() - 1
        items = []
        for each t in lists[i]
            if t.id <> itemId then items.Push(t)
        end for
        if items.Count() > 0 then rows.Push({ collection: { name: active[i].name }, items: items })
    end for
    return rows
end function

' An occasion's wash, as OccasionWash in the spec draws it on this 1920 x
' 1080 screen: one glow per color, color 2 last so it lies over the
' corners', each image a white spot of side 2 x radius centered on x, y,
' tinted with color, a Poster blend color, at opacity. The spot's falloff
' is drawn for sharpness 0, 35 or 70; a wash takes the nearest. None unless
' there are exactly three valid #RRGGBB colors.
function libraryWash(colors as dynamic, settings as object) as object
    if colors = invalid or colors.Count() <> 3 then return []
    for each c in colors
        if GetInterface(c, "ifString") = invalid or Len(c) <> 7 or Left(c, 1) <> "#" then return []
        for i = 2 to 7
            if Instr(1, "0123456789abcdef", LCase(Mid(c, i, 1))) = 0 then return []
        end for
    end for
    hex = "0123456789ABCDEF"
    b = settings.brightness
    radius = (1536 * settings.reach + 50) \ 100
    image = "glow" + (((settings.sharpness + 17) \ 35) * 35).ToStr() + ".png"
    centers = [[0, 0], [960, 1080], [1920, 0]]
    bases = [0.24, 0.3, 0.24]
    glows = []
    for each i in [0, 2, 1]
        color = "0x"
        for p = 2 to 6 step 2
            v = (Val(Mid(colors[i], p, 2), 16) * (100 - b) + 255 * b + 50) \ 100
            color = color + Mid(hex, v \ 16 + 1, 1) + Mid(hex, v mod 16 + 1, 1)
        end for
        opacity = bases[i] * settings.strength / 100
        if opacity > 1 then opacity = 1
        glows.Push({ color: color + "FF", opacity: opacity, radius: radius, x: centers[i][0], y: centers[i][1], image: image })
    end for
    return glows
end function

function librarySorts() as object
    return ["added", "title", "year", "watched"]
end function

' Music's and YouTube's sorts of a view as [value, name], first the
' default; [] for none. Videos have no Oldest: it is Newest reversed.
function libraryMediaSorts(view as string) as object
    sorts = {
        albums: [["added", "Recently added"], ["title", "Title"], ["artist", "Artist"], ["year", "Year"]]
        songs: [["title", "Title"], ["artist", "Artist"], ["album", "Album"], ["added", "Recently added"], ["popular", "Popular"]]
        videos: [["newest", "Newest"], ["title", "Title"], ["channel", "Channel"], ["length", "Length"], ["played", "Recently played"]]
        channels: [["title", "Title"], ["latest", "Latest video"]]
    }[view]
    if sorts = invalid then return []
    return sorts
end function

' The Sort menu's rows: the sorts as [value, name], the one in force,
' sorted, checked, then Reverse order, boxed while reversed.
function librarySortOptions(sorts as object, sorted as string, reversed as boolean) as object
    options = []
    for each s in sorts
        options.Push({ label: s[1], value: s[0], checked: s[0] = sorted, disabled: false })
    end for
    options.Peek().rule = true
    options.Push({ label: "Reverse order", id: "reverse", box: reversed, checked: false, disabled: false })
    return options
end function

' The sort and direction after choosing a row of librarySortOptions:
' Reverse order turns the sort in force around; another sort starts in its
' default direction, as on tvOS, and the same one keeps its direction.
function librarySortChoice(option as object, sorted as string, reversed as boolean) as object
    if option.id = "reverse" then return { sort: sorted, reversed: not reversed }
    return { sort: option.value, reversed: option.value = sorted and reversed }
end function

' A grid's remembered sort, while the grid still offers it; else "added".
function libraryStoredSort(stored as string) as string
    for each s in librarySorts()
        if s = stored then return s
    end for
    return "added"
end function

' "added" and "year" sort newest first, "title" A to Z by sortTitle, else
' the title, and "watched" most recently played first, as on Apple: ties
' fall to the newest added, then the greater id, but a title's to the
' lesser id; reversed runs each the other way, whole. Unplayed and undated
' items go last either way.
function librarySort(items as object, by as string, states = {} as object, progress = {} as object, reversed = false as boolean) as object
    list = []
    lacking = []
    for each i in items
        ' Chr(1) sorts before any text, so a shorter key sorts before its extensions.
        tie = Chr(1) + apiText(i.addedAt) + Chr(1) + apiText(i.id)
        key = invalid
        if by = "title"
            key = i.sortTitle
            if key = invalid then key = itemTitle(i)
            tie = Chr(1) + apiText(i.id)
            key = libraryTitleKey(key)
        else if by = "year"
            year = libraryYear(i)
            if year > 0 then key = Right("000" + year.ToStr(), 4)
        else if by = "watched"
            key = libraryStanding(i, states, progress).lastPlayedAt
            if key = "" then key = invalid
        else
            key = ""
        end if
        if key = invalid then lacking.Push({ key: tie, item: i }) else list.Push({ key: key + tie, item: i })
    end for
    out = []
    for each part in [list, lacking]
        if (by = "title") <> reversed then part.SortBy("key") else part.SortBy("key", "r")
        for each e in part
            out.Push(e.item)
        end for
    end for
    return out
end function

' An item's year, as its caption shows it; 0 for none.
function libraryYear(item as object) as integer
    return Int(Val(formatYear(item)))
end function

' A title's sort key: lowercase, each digit run left-padded to 20 digits so
' keys compare it by value, as Apple's localized standard compare does.
function libraryTitleKey(text as string) as string
    low = LCase(text)
    if m.libraryDigits = invalid then m.libraryDigits = CreateObject("roRegex", "[0-9]", "")
    if not m.libraryDigits.IsMatch(low) then return low
    out = ""
    digits = ""
    for i = 1 to Len(low)
        c = Mid(low, i, 1)
        if c >= "0" and c <= "9"
            digits += c
        else
            if digits <> "" then out += string(20 - Len(digits), "0") + digits
            digits = ""
            out += c
        end if
    end for
    if digits <> "" then out += string(20 - Len(digits), "0") + digits
    return out
end function

' A list in the server's order of sort, backwards, but the rows lacking the
' sort's value, which the server puts last, stay last in their order.
function libraryReversed(items as object, sort as string) as object
    field = { played: "lastPlayedAt", length: "durationMs", year: "year", latest: "lastVideoOn" }[sort]
    out = []
    lacking = []
    for i = items.Count() - 1 to 0 step -1
        if field <> invalid and items[i][field] = invalid then lacking.Push(items[i]) else out.Push(items[i])
    end for
    for i = lacking.Count() - 1 to 0 step -1
        out.Push(lacking[i])
    end for
    return out
end function

' A Music or YouTube listing's query from its sort, whether it is reversed
' and the filters on: { query, reversed, max }. reversed is whether the
' rows still need reversing here, and max how many rows load before the
' rest page in, 0 for all of them. keep, the row a reload keeps in focus,
' loads with them. served is { order, favorite }, whether the server takes
' a direction and a Favorites filter for this listing, as ApiTask's
' mediaServes gives them.
' shortcut: where the server takes no direction the server sorts one way
' only, so a reversed list loads whole, as one filtered to favorites does
' where it takes no favorite parameter; slow on a very large library.
function libraryMediaQuery(sort as dynamic, reversed as boolean, on as object, keep = invalid as dynamic, served = {} as object) as object
    q = {}
    if sort <> invalid then q.sort = sort
    ' Videos' Newest reversed is the server's Oldest, which pages.
    if reversed and sort = "newest"
        q.sort = "oldest"
        reversed = false
    else if reversed and sort <> invalid and served.order = true
        q.order = libraryReverseOrder(sort)
        reversed = false
    end if
    favorites = on.DoesExist("favorites")
    if favorites and served.favorite = true then q.favorite = true
    ' Two server pages; scrolling near their end loads the rest.
    max = limitRowsTo(400, keep)
    if (favorites and served.favorite <> true) or reversed then max = 0
    return { query: q, reversed: reversed, max: max }
end function

' The direction opposite a sort's own, which is desc for the sorts that list
' the largest first.
function libraryReverseOrder(sort as string) as string
    largestFirst = { year: true, added: true, popular: true, latest: true, length: true, played: true }
    if largestFirst.DoesExist(sort) then return "asc"
    return "desc"
end function

' Every video is some channel's.
function libraryVideoCount(channels as object) as integer
    n = 0
    for each c in channels
        n = n + c.videoCount
    end for
    return n
end function

' query with YouTube's video filters on, by listYouTubeVideos' names, and
' the channel picked, filterId, invalid for any.
function libraryVideoQuery(query as object, on as object, filterId as dynamic) as object
    ' AddReplace keeps a key's case; dot assignment would lowercase it.
    if filterId <> invalid then query.AddReplace("channelId", filterId)
    if on.DoesExist("unwatched") then query.AddReplace("unwatched", true)
    return query
end function

' The FavoriteKind a Music or YouTube view's Favorites filter keeps.
function libraryFavoriteKind(view as string) as dynamic
    return { albums: "album", artists: "artist", songs: "song", channels: "channel", videos: "video" }[view]
end function

' How many of the ids the profile has not watched: a show's "N new".
function libraryUnwatched(ids as object, states as object) as integer
    n = 0
    for each id in ids
        w = states[id.ToStr()]
        if w = invalid or not w.watched then n = n + 1
    end for
    return n
end function

' What the grid reads of an item: a movie's own state or a show's
' ShowProgress, from progress keyed by show id, as { unwatched, inProgress,
' lastPlayedAt }. unwatched counts episodes, or 1 for an unwatched movie;
' lastPlayedAt is "" when nothing was played. A show without progress
' counts for nothing.
function libraryStanding(item as object, states as object, progress as object) as object
    out = { unwatched: 0, inProgress: false, lastPlayedAt: "" }
    if item.kind = enumKinds().show
        p = progress[item.id.ToStr()]
        if p = invalid then return out
        out.unwatched = p.unwatched
        out.inProgress = p.inProgress
    else
        p = states[item.id.ToStr()]
        out.inProgress = libraryInProgress(p)
        if p = invalid or not p.watched then out.unwatched = 1
        if p = invalid then return out
    end if
    if p.lastPlayedAt <> invalid then out.lastPlayedAt = p.lastPlayedAt
    return out
end function

' A title tile's subline by the standard, as formatMovie, formatShow and
' formatEpisodeOut give it. progress is ShowProgress keyed by show id; show
' is an episode's show name, or invalid when unknown.
function libraryCaption(item as object, progress as object, showName = invalid as dynamic) as string
    if item.kind = enumKinds().episode then return formatEpisodeOut(item, showName)
    if item.kind = enumKinds().show
        seasons = invalid
        p = progress[item.id.ToStr()]
        if p <> invalid then seasons = p.seasons
        return formatShow(item, seasons)
    end if
    return formatMovie(item)
end function

' A Next up tile's subline: the standard's, then Xm left once started.
function libraryNextUpLine(e as object, progress as object, today as string) as string
    left = ""
    if libraryInProgress(e.state) then left = formatLeft(libraryRuntimeOf(e), e.state.positionMs)
    if e.video then return formatParts([formatVideoSubline(e.item, today, true), left])
    showName = invalid
    if e.show <> invalid then showName = itemTitle(e.show)
    return formatParts([libraryCaption(e.item, progress, showName), left])
end function

' Whether something is UNWATCHED, PARTIAL or WATCHED, from its count of
' titles, how many are watched, and whether any has a resume position. A
' single title is a count of 1. All watched, or nothing to watch, is
' WATCHED; none watched and none started, UNWATCHED; else PARTIAL.
function watchStatus(total as integer, watched as integer, started as boolean) as string
    if watched >= total then return "WATCHED"
    if watched = 0 and not started then return "UNWATCHED"
    return "PARTIAL"
end function

' A movie, episode or video's status from its watch state, invalid or one
' lacking the fields for a title never played.
function libraryStateStatus(state as dynamic) as string
    watched = 0
    if state <> invalid and state.watched = true then watched = 1
    return watchStatus(1, watched, libraryInProgress(state))
end function

' A container's status from the watch states, keyed by id, of the ids of
' every title under it.
function libraryChildrenStatus(ids as object, states as object) as string
    watched = 0
    started = false
    for each id in ids
        w = states[id.ToStr()]
        if w <> invalid and w.watched = true then watched = watched + 1
        if libraryInProgress(w) then started = true
    end for
    return watchStatus(ids.Count(), watched, started)
end function

' A collection's status from its counts for the active profile.
function libraryCollectionStatus(c as object) as string
    if c.movieCount = invalid or c.unwatchedCount = invalid then return ""
    started = c.inProgress = true
    return watchStatus(c.movieCount, c.movieCount - c.unwatchedCount, started)
end function

' A YouTube channel's status; its counts say nothing of a resume position.
function libraryChannelStatus(channel as object) as string
    return watchStatus(channel.videoCount, channel.videoCount - channel.unwatchedCount, false)
end function

' Watch steps, the spec's WatchStep: 0 unwatched, 5 to 95 partly watched,
' 100 watched, and -1 for no mark. A server older than 0.59.0 sends no
' watchStep; each step then falls back to the status above, as
' libraryStatusStep maps it.

' The step a server older than 0.59.0 stands for by status: 0, 50 or 100,
' and -1 for "".
function libraryStatusStep(status as string) as integer
    if status = "UNWATCHED" then return 0
    if status = "PARTIAL" then return 50
    if status = "WATCHED" then return 100
    return -1
end function

' A movie, episode or video's step from its watch state, or a YouTube video
' itself; 0 for no state.
function libraryStateStep(state as dynamic) as integer
    if state <> invalid and state.watchStep <> invalid then return state.watchStep
    return libraryStatusStep(libraryStateStatus(state))
end function

' A container's step: holder's, a ShowProgress, SeasonProgress, Playlist or
' Collection, else, from a server that sends none, the status of the titles
' ids by their states, which are counted only then.
function libraryChildrenStep(holder as dynamic, ids as object, states as object) as integer
    if holder <> invalid and holder.watchStep <> invalid then return holder.watchStep
    return libraryStatusStep(libraryChildrenStatus(ids, states))
end function

' A show's step from its ShowProgress; -1 for a show the progress lacks.
function libraryShowStep(p as dynamic) as integer
    if p = invalid then return -1
    if p.watchStep <> invalid then return p.watchStep
    return libraryStatusStep(watchStatus(p.episodes, p.episodes - p.unwatched, p.inProgress))
end function

' A collection's step; -1 while its counts are unknown.
function libraryCollectionStep(c as object) as integer
    if c.watchStep <> invalid then return c.watchStep
    return libraryStatusStep(libraryCollectionStatus(c))
end function

function libraryChannelStep(channel as object) as integer
    if channel.watchStep <> invalid then return channel.watchStep
    return libraryStatusStep(libraryChannelStatus(channel))
end function

' A title tile's step; -1 for a kind with none and a show whose progress is
' unknown.
function libraryTileStep(item as object, states as object, progress as object) as integer
    if item.kind = enumKinds().show then return libraryShowStep(progress[item.id.ToStr()])
    if item.kind <> enumKinds().movie and item.kind <> enumKinds().episode then return -1
    return libraryStateStep(states[item.id.ToStr()])
end function

' What of a title tile follows the profile's watch state: its caption, its
' step and its resume bar's fill (invalid for none).
function libraryTitleMarks(item as object, states as object, progress as object) as object
    return { caption: libraryCaption(item, progress), watchStep: libraryTileStep(item, states, progress), progress: libraryResumeFraction({ item: item, state: states[item.id.ToStr()], video: false }) }
end function

' Whether two resume bars' fills, as libraryResumeFraction gives them,
' draw the same.
function libraryFractionSame(a as dynamic, b as dynamic) as boolean
    if a = invalid or b = invalid then return a = invalid and b = invalid
    return a = b
end function

' A playlist entry's step: its own, else, from a server older than 0.59.0,
' a movie or episode's by its state in states and a video's by itself; -1
' for a container's and a song's.
function libraryEntryStep(e as object, states as object) as integer
    if e.watchStep <> invalid then return e.watchStep
    if e.video <> invalid then return libraryStateStep(e.video)
    if e.item <> invalid and (e.kind = enumKinds().movie or e.kind = enumKinds().episode) then return libraryStateStep(states[e.itemId.ToStr()])
    return -1
end function

' The SeasonProgress of seasonId in progress, a ShowProgress from
' getShowProgress; invalid for none, as from a server older than 0.59.0.
function librarySeasonProgress(progress as dynamic, seasonId as string) as dynamic
    if progress = invalid or progress.seasonProgress = invalid then return invalid
    for each s in progress.seasonProgress
        if s.seasonId = seasonId then return s
    end for
    return invalid
end function

' The details button that marks an item watched or unwatched: its step's
' icon alone, amber until watched, then the ring in the plain foreground.
function watchedButton(watchStep as integer) as object
    kind = "a"
    if watchStep >= 100 then kind = "s"
    return { text: "", kind: kind, icon: formatWatchIcon(watchStep) }
end function

' What a browse tab of kind shows in place of an empty view's tiles, with
' filtered whether a filter is on; "" for a view that shows nothing.
function libraryEmptyText(kind as string, view as string, filtered = false as boolean) as string
    if view = "library" then return "No " + kind + "s match."
    if filtered and view <> "collections" and view <> "playlists" and view <> "stations" then return "No " + view + " match."
    text = { collections: "No collections yet.", playlists: "No playlists yet.", stations: "No stations yet.", videos: "No videos yet." }[view]
    if text <> invalid then return text
    return ""
end function

function libraryTrackForced(t as object) as boolean
    return t.forced = true
end function

' Whether kind is one of the spec's ItemKind values this build shows.
function libraryKnownItemKind(kind as string) as boolean
    return kind = enumKinds().movie or kind = enumKinds().show or kind = enumKinds().season or kind = enumKinds().episode
end function

' Each kind of tile a listing view or a Search section shows: view and
' param, the details view it opens and the navigate param that view reads
' ("" view for a title's details); menu, the builder itemMenuOf opens on
' the options key ("" for none); noun, what its count names. A kind with
' no param plays or tunes in instead.
function libraryTileKinds() as object
    return {
        albums: { view: "AlbumView", param: "album", menu: "album", noun: "album" }
        artists: { view: "ArtistView", param: "artist", menu: "container", noun: "artist" }
        channels: { view: "ChannelView", param: "channel", menu: "container", noun: "channel" }
        collections: { view: "CollectionView", param: "collection", menu: "container", noun: "collection" }
        movies: { view: "", param: "item", menu: "title", noun: "movie" }
        people: { view: "PersonView", param: "person", menu: "", noun: "person" }
        playlists: { view: "PlaylistView", param: "list", menu: "container", noun: "playlist" }
        shows: { view: "", param: "item", menu: "title", noun: "show" }
        songs: { view: "", param: "", menu: "song", noun: "song" }
        stations: { view: "", param: "", menu: "", noun: "station" }
        videos: { view: "VideoView", param: "video", menu: "video", noun: "video" }
    }
end function

' Where a tile x of kind, as libraryTileKinds names it, navigates; invalid
' for one that opens no view.
function libraryTileRoute(kind as string, x as object) as dynamic
    entry = libraryTileKinds()[kind]
    if entry = invalid or entry.param = "" then return invalid
    n = { to: "details" }
    if entry.view <> "" then n.view = entry.view
    n[entry.param] = x
    return n
end function

' The browse tabs' ids, which formatTabName names: home and search always,
' and each library kind, tv, movies, music and youtube, when kinds, the
' kinds of the server's libraries, has its own; every one while kinds is
' invalid, as before the server has answered.
function libraryTabs(kinds as dynamic) as object
    tabs = ["home"]
    for each kind in ["tv", "movies", "music", "youtube"]
        if kinds = invalid or libraryHasKind(kinds, kind) then tabs.Push(kind)
    end for
    tabs.Push("search")
    return tabs
end function

' The view a browse tab of libraryTabs shows and the kind its params name:
' Music and YouTube take their library kind, TV and Movies the item kind
' they list, Home and Search none.
function libraryTabView(id as string) as object
    if id = "home" then return { view: "HomeView", kind: invalid }
    if id = "search" then return { view: "SearchView", kind: invalid }
    if id = enumLibraries().music or id = enumLibraries().youtube then return { view: "MediaView", kind: id }
    for each kind in ["movie", "show"]
        if libraryKindOf(kind) = id then return { view: "GridView", kind: kind }
    end for
    return invalid
end function

' The library kind, as PlaylistKind spells it too, of an item or container
' of kind; invalid for one no library holds.
function libraryKindOf(kind as string) as dynamic
    return { movie: "movies", collection: "movies", show: "tv", season: "tv", episode: "tv", artist: "music", album: "music", song: "music", video: "youtube", channel: "youtube" }[kind]
end function

function libraryHasKind(kinds as object, kind as string) as boolean
    for each k in kinds
        if k = kind then return true
    end for
    return false
end function

' A browse screen's view tabs, the one view shows, and its controls:
' filters, the Filter menu's toggles as [{ id, text }], and pick, "genre"
' or "channel" for the one-value filter it offers, else "". screen is
' movie, show, music or youtube, and audience, whether it offers the For
' choice. For is an adult's, as a kid's library is already filtered; a
' kid's Playlists holds those shared with them, so a
' kid has it only once shared is true. Collections, playlists and
' stations, whose order is their content, have none.
function libraryBar(screen as string, adult as boolean, view as string, shared = false as boolean) as object
    unwatched = { id: "unwatched", text: "Unwatched" }
    favorites = { id: "favorites", text: "Favorites" }
    filters = []
    pick = ""
    audience = false
    if screen = enumLibraries().music
        views = [{ id: "albums", text: "Albums" }, { id: "artists", text: "Artists" }, { id: "songs", text: "Songs" }]
        if adult or shared then views.Push({ id: "playlists", text: "Playlists" })
        views.Push({ id: "stations", text: "Stations" })
        if view = "albums" or view = "artists" or view = "songs"
            filters = [favorites]
            pick = "genre"
        end if
    else if screen = enumLibraries().youtube
        views = [{ id: "videos", text: "Videos" }, { id: "channels", text: "Channels" }]
        if adult or shared then views.Push({ id: "playlists", text: "Playlists" })
        views.Push({ id: "stations", text: "Stations" })
        if view = "videos"
            filters = [unwatched, favorites]
            pick = "channel"
        end if
        if view = "channels" then filters = [unwatched, favorites]
    else
        views = [{ id: "library", text: { movie: "Movies", show: "Shows" }[screen] }]
        if screen = enumKinds().movie then views.Push({ id: "collections", text: "Collections" })
        if adult or shared then views.Push({ id: "playlists", text: "Playlists" })
        views.Push({ id: "stations", text: "Stations" })
        if view = "library"
            filters = [unwatched, favorites]
            audience = adult
            pick = "genre"
        end if
    end if
    return { views: views, view: view, filters: filters, pick: pick, audience: audience }
end function

' A tab's remembered view while its bar still offers it, else its first;
' playlists is whether it offers Playlists. Movies and TV always open on
' their library.
function libraryStoredView(screen as string, stored as string, playlists = true as boolean) as string
    views = libraryBar(screen, playlists, "").views
    if screen = enumLibraries().music or screen = enumLibraries().youtube
        for each v in views
            if v.id = stored then return stored
        end for
    end if
    return views[0].id
end function

' The For choice's values, as shownAudience spells them, and their names.
function libraryAudiences() as object
    return [{ id: "adults", text: "Adults" }, { id: "everyone", text: "Everyone" }, { id: "kids", text: "Kids" }]
end function

' The Filter button's label: the filters on, in the menu's order, then the
' For choice and the pick's name; "None" without any.
function libraryFilterText(filters as object, on as object, pickName as dynamic) as string
    parts = []
    for each f in filters
        if on.DoesExist(f.id) then parts.Push(f.text)
    end for
    for each a in libraryAudiences()
        if on.audience = a.id then parts.Push(a.text)
    end for
    if pickName <> invalid then parts.Push(pickName)
    if parts.Count() = 0 then return "None"
    return parts.Join(" · ")
end function

' The titles every filter on keeps: on is a set of "unwatched" and
' "favorites", and "audience", one of libraryAudiences' ids.
' Favorites keeps the ids in favorites, as libraryFavoriteIds gives them;
' audience keeps what the server shows that audience, a title's override or
' its rating.
function libraryFilter(items as object, on as object, states as object, progress as object, favorites = {} as object) as object
    out = []
    for each item in items
        standing = libraryStanding(item, states, progress)
        keep = true
        if on.DoesExist("unwatched") and standing.unwatched = 0 then keep = false
        if on.DoesExist("audience") and item.shownAudience <> on.audience then keep = false
        if on.DoesExist("favorites") and not favorites.DoesExist(item.id.ToStr()) then keep = false
        if keep then out.Push(item)
    end for
    return out
end function

' The genres the titles carry, once each by id, by name.
function libraryGenres(items as object) as object
    byId = {}
    out = []
    for each item in items
        if item.genres <> invalid
            for each g in item.genres
                if not byId.DoesExist(g.id)
                    byId[g.id] = true
                    out.Push(g)
                end if
            end for
        end if
    end for
    keyed = []
    for each g in out
        keyed.Push({ key: libraryTitleKey(g.name), genre: g })
    end for
    keyed.SortBy("key")
    out = []
    for each k in keyed
        out.Push(k.genre)
    end for
    return out
end function

' The titles that carry the genre of genreId, in their order.
function libraryOfGenre(items as object, genreId as string) as object
    out = []
    for each item in items
        if item.genres <> invalid
            for each g in item.genres
                if g.id = genreId
                    out.Push(item)
                    exit for
                end if
            end for
        end if
    end for
    return out
end function

' Whether the For choice loads its titles from the server: an adult who
' hides kids' content has none of Kids in the unfiltered listing.
function libraryKidsOnly(on as object, hides as boolean) as boolean
    return on.audience = "kids" and hides
end function

' The edition with this id, else the default; invalid without editions.
function libraryEdition(editions as dynamic, id as dynamic) as dynamic
    if editions = invalid or editions.Count() = 0 then return invalid
    found = editions[0]
    for each e in editions
        if id <> invalid and e.id = id then return e
        if e.isDefault and not found.isDefault then found = e
    end for
    return found
end function

' The edition the saved position belongs to, else the default.
function libraryPreselectedEdition(editions as dynamic, state as dynamic) as dynamic
    id = invalid
    if libraryInProgress(state) then id = state.editionId
    return libraryEdition(editions, id)
end function

' Resume is offered only on the edition the position belongs to; a
' position naming none belongs to the default. Without a chosen edition
' it is the title's own progress.
function libraryResumes(state as dynamic, edition as dynamic) as boolean
    if not libraryInProgress(state) then return false
    if edition = invalid then return true
    if state.editionId = invalid then return edition.isDefault
    return state.editionId = edition.id
end function

' A resume bar's fill, 0 to 1, for e as libraryRuntimeOf reads it: invalid
' unless playing it, in edition when one is chosen, resumes, or when its
' runtime is unknown. Only a movie, episode or video has one; a container
' resumes a title under it, never itself.
function libraryResumeFraction(e as object, edition = invalid as dynamic) as dynamic
    if not libraryResumes(e.state, edition) then return invalid
    ms = invalid
    if e.video
        ms = e.item.durationMs
    else if e.item.kind <> enumKinds().movie and e.item.kind <> enumKinds().episode
        return invalid
    else if edition <> invalid and edition.runtimeMs <> invalid
        ms = edition.runtimeMs
    else if e.item.metadata <> invalid and e.item.metadata.runtimeMinutes <> invalid
        ms = e.item.metadata.runtimeMinutes * 60000
    end if
    if ms = invalid or ms <= 0 then return invalid
    if e.state.positionMs >= ms then return 1
    return e.state.positionMs / ms
end function

' Extended · 3h 48m · 4K, 1080p: the cut, its runtime and its copies.
function libraryEditionLabel(edition as object) as string
    parts = [edition.name]
    if edition.runtimeMs <> invalid then parts.Push(formatDuration(edition.runtimeMs))
    qualities = []
    seen = {}
    for each c in edition.copies
        if c.quality <> invalid and not seen.DoesExist(c.quality)
            seen.AddReplace(c.quality, true)
            qualities.Push(c.quality)
        end if
    end for
    parts.Push(qualities.Join(", "))
    return formatParts(parts)
end function

' The file whose tracks details and the player describe: the one a stream
' names as playing, since the server picks the copy; before a stream, the
' chosen edition's first copy, else the item's first file.
function libraryEditionFile(files as object, edition as dynamic, playing = invalid as dynamic) as dynamic
    if files.Count() = 0 then return invalid
    ids = []
    if playing <> invalid then ids.Push(playing)
    if edition <> invalid and edition.copies.Count() > 0 then ids.Push(edition.copies[0].mediaFileId)
    for each id in ids
        for each f in files
            if f.id = id then return f
        end for
    end for
    return files[0]
end function

' The player's facts of a file: its container, chapters and segments, its
' audio tracks, which the subtitle rule and the Audio row read, the first
' video track's codec and HDR format as source, and the full text subtitles
' a viewer may pick.
function libraryFileFacts(file as object) as object
    f = { container: file.container, chapters: file.chapters, segments: file.segments, source: {}, subtitles: [], audio: [] }
    for each t in file.tracks
        if t.kind = "audio" then f.audio.Push(t)
        if t.kind = "video" and f.source.codec = invalid then f.source = { codec: t.codec, hdrFormat: t.hdrFormat }
        if t.kind = "subtitle" and t.subtitleIsText = true and not libraryTrackForced(t) then f.subtitles.Push(t)
    end for
    return f
end function

' Search's sections for SearchResult's non-empty lists, as { title, kind,
' items }; kind names the list. Shows and episodes share one section.
function searchSections(r as object) as object
    out = []
    shows = []
    shows.Append(r.episodes)
    shows.Append(r.shows)
    ' Movies, TV, music, YouTube, then people; within each, the most specific kind first.
    for each s in [["Movies", "movies", r.movies], ["TV", "shows", shows], ["Songs", "songs", r.songs], ["Albums", "albums", r.albums], ["Artists", "artists", r.artists], ["Videos", "videos", r.videos], ["Channels", "channels", r.channels], ["People", "people", r.people]]
        if s[2].Count() > 0 then out.Push({ title: s[0], kind: s[1], items: s[2] })
    end for
    return out
end function

function libraryFavoriteIds(favorites as object) as object
    out = {}
    for each f in favorites
        out[f.itemId.ToStr()] = true
    end for
    return out
end function

' The shelves of an ItemRelated, one { collection, items } per collection
' in order. None while the answer is still to come or after it failed
' (invalid).
function libraryRelated(related as dynamic) as object
    if related = invalid then return []
    return related.collections
end function

' The neighbors of an ItemRelated or a YouTubeVideoRelated, next first,
' as the cards a details page draws; navigate replaces the page, so Back
' skips it. A YouTube video is the item without a kind.
function libraryNeighbors(related as dynamic, today as string) as object
    out = []
    if related = invalid then return out
    for each side in [["next", "Next"], ["previous", "Previous"]]
        item = related[side[0]]
        if item <> invalid
            n = { id: side[0], item: item, artWidth: 240, text: "", navigate: { to: "details", item: item, replace: true } }
            if item.kind = invalid
                n.heading = side[1] + " video"
                n.title = item.title
                n.line = formatVideoSubline(item, today, false)
                if item.overview <> invalid then n.text = item.overview
                n.navigate = { to: "details", view: "VideoView", video: item, replace: true }
            else
                n.title = itemTitle(item)
                if item.metadata <> invalid and item.metadata.overview <> invalid then n.text = item.metadata.overview
                if item.kind = enumKinds().movie
                    n.heading = side[1] + " film"
                    n.line = formatMovie(item)
                    n.artWidth = 90
                else
                    n.heading = side[1] + " episode"
                    n.line = formatEpisodeIn(item)
                end if
            end if
            out.Push(n)
        end if
    end for
    return out
end function

' The audio tracks of a details page's file, none without a file.
function libraryAudioTracks(file as dynamic) as object
    tracks = []
    if file = invalid then return tracks
    for each t in file.tracks
        if t.kind = "audio" then tracks.Push(t)
    end for
    return tracks
end function

' Whether a details fact row opens a menu: Edition, and Audio of a file
' with more than one track.
function libraryFactMenu(label as string, audioCount as integer) as boolean
    return (label = "Audio" and audioCount > 1) or label = "Edition"
end function

' The Audio menu's rows, one per track, the one playing checked.
function libraryAudioOptions(tracks as object, playing as dynamic) as object
    options = []
    for each t in tracks
        options.Push({ label: formatAudio(t), checked: playing <> invalid and t.id = playing.id, disabled: false })
    end for
    return options
end function

' An episode's first three cast as its Guest stars line; none without cast.
function libraryGuestLines(cast as object) as object
    if cast.Count() = 0 then return []
    guests = []
    for i = 0 to cast.Count() - 1
        if i = 3 then exit for
        guests.Push(cast[i].name)
    end for
    return [["Guest stars", guests.Join(", ")]]
end function

' The crew as people, in the server's order: someone credited for several
' jobs appears once, at their first credit, with the jobs joined; a credit
' without a job leaves job empty.
function libraryCrewPeople(crew as object) as object
    people = []
    at = {}
    for each c in crew
        job = ""
        if c.job <> invalid then job = c.job
        if not at.DoesExist(c.personId)
            p = {}
            p.Append(c)
            p.job = ""
            p.jobs = []
            at[c.personId] = people.Count()
            people.Push(p)
        end if
        p = people[at[c.personId]]
        if job <> "" and not libraryHas(p.jobs, job)
            p.jobs.Push(job)
            p.job = p.jobs.Join(", ")
        end if
    end for
    return people
end function

function libraryHas(list as object, value as string) as boolean
    for each v in list
        if v = value then return true
    end for
    return false
end function

' A show's seasons as its caption counts them: Specials are no season.
function libraryRegularSeasons(seasons as object) as integer
    n = 0
    for each s in seasons
        if s.seasonNumber <> 0 then n = n + 1
    end for
    return n
end function

' Where Play on a Next up entry goes: an episode plays, in the edition it
' left off in; a video opens its details; either plays in its container, a
' playlist or collection, when it belongs to one.
function libraryNextUpRoute(e as object) as object
    editionId = invalid
    if e.state <> invalid then editionId = e.state.editionId
    ' A container's current item plays inside the container, so that
    ' finishing it moves the container on.
    inside = controlsEntryRoute(e, editionId)
    if inside <> invalid then return inside
    if e.video then return { to: "details", view: "VideoView", video: e.item }
    return { to: "player", item: e.item, editionId: editionId }
end function

' The details page of a progress entry's own title: an episode's, never its
' show's.
function libraryDetailsRoute(e as object) as object
    if e.video then return { to: "details", view: "VideoView", video: e.item }
    return { to: "details", item: e.item }
end function

' Whether Shuffle is offered for items: one of them has a file.
function libraryShuffles(items as object) as boolean
    for each item in items
        if item.unavailable = invalid or not item.unavailable then return true
    end for
    return false
end function

' Shuffle's rows for items, the episodes of the show series or of one of
' its seasons, or with series invalid a collection's movies: every title
' whose files are not all missing, watched or not, as { id, title } in one
' random order, title what the Up next card names. random(n) answers 0 to
' n - 1.
function libraryShuffle(items as object, series as dynamic, random as function) as object
    rows = []
    for each item in items
        if item.unavailable = invalid or not item.unavailable
            title = itemTitle(item)
            if series <> invalid then title = itemTitle(series) + " · " + formatEpisodeLine(item)
            rows.Push({ id: item.id, title: title })
        end if
    end for
    libraryDeal(rows, random)
    return rows
end function

' Puts items in one random order, in place. random(n) answers 0 to n - 1.
sub libraryDeal(items as object, random as function)
    for i = items.Count() - 1 to 1 step -1
        j = random(i + 1)
        t = items[i]
        items[i] = items[j]
        items[j] = t
    end for
end sub

function libraryDraw(n as integer) as integer
    return Rnd(n) - 1
end function

' The player's params for the first of a Shuffle's rows, with up to 200 of
' the rest queued after it, as the params copy the queue on each navigate;
' invalid with none. Every row plays from its start, which positionMs 0
' asks of startPlayback, where an absent one resumes.
function libraryQueueNext(rows as object) as dynamic
    if rows.Count() = 0 then return invalid
    last = rows.Count() - 1
    if last > 200 then last = 200
    rest = []
    for i = 1 to last
        rest.Push(rows[i])
    end for
    return { item: rows[0], title: rows[0].title, queue: rest, shuffle: true, positionMs: 0 }
end function

' The distinct libraries the items are in; a station or a playlist is in none.
function libraryIdsOf(items as object) as object
    ids = {}
    for each i in items
        if i.libraryId <> invalid then ids[i.libraryId.ToStr()] = true
    end for
    return ids.Keys()
end function
