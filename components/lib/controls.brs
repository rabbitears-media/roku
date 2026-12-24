' The unified controls: the Play and Resume label, the span beside it, the
' progress of playlists and collections, and the menus every page and tile
' draws from one list of rows.

function controlsPlayLabel(resuming as boolean) as string
    if resuming then return "Resume"
    return "Play"
end function

' S4 E7 · Episode title
function controlsEpisodeSpan(episode as object) as string
    return formatEpisodeLine(episode)
end function

' 4 of 27 · Captain Marvel, for a row at index, counted from 0.
function controlsProgressSpan(index as integer, count as integer, title as string) as string
    return (index + 1).ToStr() + " of " + count.ToStr() + " · " + title
end function

' 4 of 27 in MCU Chronological, for Home and the Up next card.
function controlsContainerLine(index as integer, count as integer, name as string) as string
    return (index + 1).ToStr() + " of " + count.ToStr() + " in " + name
end function

' What an episode of a show or season starts, over the episodes in scope:
' { index, resuming, label, span }, invalid without episodes. A scope is
' resumed once one of its episodes is in progress, or some but not all are
' watched; a scope nothing was played in, or all watched, plays from where
' libraryNextEpisode starts it.
function controlsPlayTarget(episodes as object, states as object) as dynamic
    i = libraryNextEpisode(episodes, states)
    if i < 0 then return invalid
    watched = 0
    started = false
    for each e in episodes
        s = states[e.id.ToStr()]
        if s <> invalid
            if s.watched then watched = watched + 1
            if libraryInProgress(s) then started = true
        end if
    end for
    resuming = started or (watched > 0 and watched < episodes.Count())
    return { index: i, resuming: resuming, label: controlsPlayLabel(resuming), span: controlsEpisodeSpan(episodes[i]) }
end function

' The ids of a show, season or channel page's button row, in focus order:
' Play and Shuffle where it has them, then Watched, Favorite and More.
function controlsButtonIds(plays as boolean, shuffles as boolean) as object
    ids = []
    if plays then ids.Push("play")
    if shuffles then ids.Push("shuffle")
    ids.Append(["watched", "favorite", "more"])
    return ids
end function

' controlsButtonIds with Play on a line of its own, when it has one.
function controlsPlayRows(plays as boolean, shuffles as boolean) as object
    ids = controlsButtonIds(plays, shuffles)
    if not plays then return [ids]
    return [[ids.Shift()], ids]
end function

' The title a play-order row, or a collection's movie, names.
function controlsRowTitle(row as object) as string
    if row.video <> invalid then return row.video.title
    if row.song <> invalid then return row.song.title
    if row.item <> invalid then return itemTitle(row.item)
    return itemTitle(row)
end function

' Whether a playlist or collection's progress, as the server gives it, is
' under way: there, and not complete.
function controlsProgressOpen(progress as dynamic) as boolean
    return progress <> invalid and progress.status <> enumProgress().complete
end function

' What Play starts in a playlist or collection whose rows, in play order,
' are rows, given the profile's progress there, invalid for none: { resuming,
' index, span }. Progress that is not complete resumes at its row; otherwise
' the first row plays. invalid for no rows.
function controlsContainerPlay(progress as dynamic, rows as object) as dynamic
    if rows.Count() = 0 then return invalid
    resuming = controlsProgressOpen(progress)
    index = 0
    if resuming then index = progress.index
    if index >= rows.Count()
        index = 0
        resuming = false
    end if
    return { resuming: resuming, index: index, span: controlsProgressSpan(index, rows.Count(), controlsRowTitle(rows[index])) }
end function

' Whether a title's kind has a For: only a movie, a show and a YouTube channel
' are marked; a season, an episode and a video follow their own show or
' channel.
function controlsForKind(kind as string) as dynamic
    if kind = enumKinds().movie or kind = enumKinds().show or kind = enumKinds().season or kind = enumKinds().episode then return "title"
    if kind = enumKinds().channel or kind = enumKinds().video then return "channel"
    return invalid
end function

' The For section's rows: its heading, which is never chosen, then the
' options, the one in force checked. mark is the audience the title is
' marked for, invalid when it has no mark: a title then follows its rating,
' a channel is for adults.
function controlsForRows(forKind as string, mark as dynamic) as object
    rows = [{ id: "for", label: "For", heading: true, icon: "lucide-users.png" }]
    for each a in libraryAudiences()
        checked = false
        if mark <> invalid then checked = a.id = mark
        if mark = invalid and forKind = "channel" then checked = a.id = "adults"
        rows.Push({ id: "audience:" + a.id, label: a.text, indent: true, checked: checked })
    end for
    if forKind = "title" then rows.Push({ id: "audience:rating", label: "By rating", indent: true, checked: mark = invalid })
    return rows
end function

' A title's For as an adult sees it, from holder, the movie, show or
' channel it marks: { forKind, mark, markId }; a kid's has no forKind.
function controlsForOf(kind as string, holder as object, adult as boolean) as object
    forKind = controlsForKind(kind)
    if not adult then forKind = invalid
    return { forKind: forKind, mark: holder.audience, markId: holder.id }
end function

' A menu as { id, label } rows, whose sections are set apart by rule on the
' last row of each. t is a target:
'   kind       movie, episode, video, song, show, season, artist, album,
'              collection, playlist or channel.
'   top        the tile menu's own section, before More's: Play or Resume
'              (resuming; none with noPlay, a tile with nothing to play), Shuffle (shuffle), Mark watched or unwatched
'              (unwatched, the count Mark would mark; invalid for none to
'              mark, as a song) and Favorite (favorite, invalid unknown).
'   progress   a playlist or collection with progress: Start over, Skip to
'              next and Clear progress lead.
'   startOver, dismiss
'              an item in progress.
'   together   the rows of Watch together, as { id, label }, or true for
'              its one row.
'   details, show, season, artist, album, channel
'              where set, Go to details or Go to show and so on; a page
'              sets none of its own.
'   addable    Add to playlist and Add to station.
'   forKind, mark
'              an adult's For, as controlsForRows has it.
function controlsMenu(t as object) as object
    sections = []
    if t.top = true then sections.Push(controlsTop(t))
    if t.progress = true
        sections.Push([{ id: "progress-start", label: "Start over" }, { id: "progress-skip", label: "Skip to next" }, { id: "progress-clear", label: "Clear progress" }])
    end if
    first = []
    if t.startOver = true then first.Push({ id: "start", label: "Start over" })
    if t.dismiss = true then first.Push({ id: "dismiss", label: "Dismiss" })
    if Type(t.together) = "roArray"
        first.Append(t.together)
    else if t.together = true
        first.Push({ id: "together", label: "Watch Together" })
    end if
    sections.Push(first)
    second = []
    if t.details = true then second.Push({ id: "details", label: "Go to details" })
    for each go in ["show", "season", "artist", "album", "channel"]
        if t[go] <> invalid then second.Push({ id: go, label: "Go to " + go })
    end for
    if t.addable = true
        second.Push({ id: "playlist", label: "Add to playlist" })
        second.Push({ id: "station", label: "Add to station" })
    end if
    sections.Push(second)
    if t.forKind <> invalid then sections.Push(controlsForRows(t.forKind, t.mark))
    rows = []
    for each s in sections
        if s.Count() > 0
            if rows.Count() > 0 then rows.Peek().rule = true
            rows.Append(s)
        end if
    end for
    return rows
end function

function controlsTop(t as object) as object
    rows = []
    if t.noPlay <> true then rows.Push({ id: "play", label: controlsPlayLabel(t.resuming = true) })
    ' Shuffle, repeat and stop never have text labels.
    if t.shuffle = true then rows.Push({ id: "shuffle", label: "", icon: "lucide-shuffle.png" })
    if t.unwatched <> invalid
        all = ""
        if t.kind = enumKinds().show or t.kind = enumKinds().season or t.kind = enumKinds().collection or t.kind = enumKinds().playlist or t.kind = enumKinds().channel then all = "all "
        if t.unwatched > 0
            rows.Push({ id: "watched", label: "Mark " + all + "as watched" })
        else
            rows.Push({ id: "unwatched", label: "Mark " + all + "as unwatched" })
        end if
    end if
    if t.favorite = true then rows.Push({ id: "favorite", label: "Remove from Favorites" })
    if t.favorite = false then rows.Push({ id: "favorite", label: "Add to Favorites" })
    return rows
end function

' The audience a For row id chooses: "adults", "everyone" or "kids", or
' "rating", which clears the mark; invalid for any other row.
function controlsAudienceOf(id as string) as dynamic
    if Left(id, 9) <> "audience:" then return invalid
    return id.Mid(9)
end function

' The call a For row makes on the holder markId, as { op, params, body }:
' By rating clears its audience, the others set it; invalid for a row that
' is no For choice.
function controlsAudienceCall(id as string, markId as dynamic) as dynamic
    audience = controlsAudienceOf(id)
    if audience = invalid then return invalid
    if audience = "rating" then return { op: "clearAudience", params: { itemId: markId }, body: invalid }
    return { op: "setAudience", params: { itemId: markId }, body: { audience: audience } }
end function

' Where Play goes for a playlist of movies or tv whose play order is rows,
' from the row at index: the player plays that row inside the playlist, with
' the rows after it as its queue, and names the playlist for its Up next card.
function controlsPlaylistRoute(playlist as object, rows as object, index as integer) as dynamic
    order = playOrderFrom(rows, invalid)
    if index >= order.playables.Count() then return invalid
    first = order.playables[index]
    queue = []
    for i = index + 1 to order.playables.Count() - 1
        queue.Push(order.playables[i])
    end for
    return { to: "player", item: first, editionId: first.editionId, queue: queue, playlistId: playlist.id, index: index, containerName: playlist.name, containerCount: order.playables.Count() }
end function

' Where Play goes for a collection whose movies, in order, are movies, from
' the one at index, in the edition its place in states belongs to, which the
' server resumes only in that one. A collection's movies are not queued: the
' server says what follows, as the collection's progress has it.
function controlsCollectionRoute(collection as object, movies as object, index as integer, states as object) as dynamic
    if index >= movies.Count() then return invalid
    route = { to: "player", item: movies[index], collectionId: collection.id, index: index, containerName: collection.name, containerCount: movies.Count() }
    state = states[movies[index].id.ToStr()]
    if libraryInProgress(state) and state.editionId <> invalid then route.AddReplace("editionId", state.editionId)
    return route
end function

' Where a channel's Play goes: its video in progress, resume, else the
' newest of its videos, newest first as its page reads them; invalid for a
' channel with none.
function controlsChannelPlay(resume as dynamic, videos as object) as dynamic
    if resume <> invalid then return { to: "player", item: resume }
    if videos.Count() = 0 then return invalid
    return { to: "player", item: videos[0] }
end function

' What an artist's Play plays, from its songs as the server's album sort
' lists them, each album's together in disc and track order: the albums
' oldest to newest by their earliest year, those of one year as listed, and
' an album without a year last.
function controlsArtistSongs(songs as object) as object
    groups = []
    byAlbum = {}
    for each s in songs
        key = s.albumId.ToStr()
        g = byAlbum[key]
        if g = invalid
            g = { year: invalid, songs: [] }
            byAlbum[key] = g
            groups.Push(g)
        end if
        g.songs.Push(s)
        if s.year <> invalid and (g.year = invalid or s.year < g.year) then g.year = s.year
    end for
    ' An insertion sort, which keeps albums of one year as listed.
    for i = 1 to groups.Count() - 1
        g = groups[i]
        j = i - 1
        while j >= 0 and controlsYearAfter(groups[j].year, g.year)
            groups[j + 1] = groups[j]
            j = j - 1
        end while
        groups[j + 1] = g
    end for
    out = []
    for each g in groups
        out.Append(g.songs)
    end for
    return out
end function

' Whether year a plays after year b; no year plays after any.
function controlsYearAfter(a as dynamic, b as dynamic) as boolean
    if a = invalid then return b <> invalid
    if b = invalid then return false
    return a > b
end function

' Where a Home tile of a container's current item plays: the item inside the
' playlist or collection it belongs to, at the progress's row. invalid for
' an entry that has no container.
function controlsEntryRoute(e as object, editionId as dynamic) as dynamic
    if e.playlist <> invalid and e.playlistProgress <> invalid
        return { to: "player", item: e.item, editionId: editionId, queue: [], playlistId: e.playlist.id, index: e.playlistProgress.index, containerName: e.playlist.name, containerCount: e.playlistProgress.count }
    end if
    if e.collection <> invalid and e.collectionProgress <> invalid
        return { to: "player", item: e.item, editionId: editionId, collectionId: e.collection.id, index: e.collectionProgress.index, containerName: e.collection.name, containerCount: e.collectionProgress.count }
    end if
    return invalid
end function

' The progress of a Home entry's container, and its name; invalid without.
function controlsEntryContainer(e as object) as dynamic
    if e.playlist <> invalid and e.playlistProgress <> invalid then return { name: e.playlist.name, progress: e.playlistProgress }
    if e.collection <> invalid and e.collectionProgress <> invalid then return { name: e.collection.name, progress: e.collectionProgress }
    return invalid
end function

' The line a Home tile of a container carries: 4 of 27 in MCU Chronological;
' "" for an entry that has none.
function controlsEntryLine(e as object) as string
    c = controlsEntryContainer(e)
    if c = invalid then return ""
    return controlsContainerLine(c.progress.index, c.progress.count, c.name)
end function

' The body that moves a container's progress to a row of its play order, or
' one past the row with skip.
function controlsProgressBody(index as integer, itemId as string, restart as boolean, skip as boolean) as object
    body = { index: index, itemId: itemId }
    if restart then body.restart = true
    if skip then body.skip = true
    return body
end function

' The playback start the player sends: playlistId with its row's index, or
' collectionId alone, since index belongs to a playlist's play order.
function controlsPlaybackArgs(params as object, args as object) as object
    if params.playlistId <> invalid
        args.AddReplace("playlistId", params.playlistId)
        if params.index <> invalid then args.AddReplace("index", params.index)
    else if params.collectionId <> invalid
        args.AddReplace("collectionId", params.collectionId)
    end if
    return args
end function

' What a profile adds to: the playlists of kind it owns or may write, which
' no rules choose, or the stations it owns, each by the playlist the entry
' goes in; as { name, playlistId }. A station that plays another playlist
' takes entries through that one.
function controlsAddChoices(what as string, kind as dynamic, lists as object) as object
    out = []
    for each l in lists
        if l.kind = kind and l.smart <> true
            if what = "playlist" and (l.access = "owner" or l.access = "write")
                out.Push({ name: l.name, playlistId: l.id })
            else if what = "station" and l.mine = true
                out.Push({ name: l.name, playlistId: l.playlistId })
            end if
        end if
    end for
    return out
end function

' The body that adds target t, an item or a container, to a playlist; a title
' of several editions goes in as its default.
function controlsEntryBody(t as object) as object
    body = {}
    if t.kind = enumKinds().collection
        body.AddReplace("collectionId", t.item.id)
        return body
    end if
    body.AddReplace("itemId", t.item.id)
    if t.item.editions <> invalid and t.item.editions.Count() > 1
        body.AddReplace("editionId", libraryEdition(t.item.editions, invalid).id)
    end if
    return body
end function

' A channel's videos in one random order, each as the video itself, which
' the player plays as a video by its channelId. random(n) answers 0 to n - 1.
function controlsVideoShuffle(videos as object, random as function) as object
    rows = []
    for each v in videos
        rows.Push(v)
    end for
    for i = rows.Count() - 1 to 1 step -1
        j = random(i + 1)
        t = rows[i]
        rows[i] = rows[j]
        rows[j] = t
    end for
    return rows
end function

' A video playlist's rows in one random order, ready for libraryQueueNext:
' the videos themselves for YouTube, else { id, title }.
function controlsShufflePlayables(playables as object, random as function) as object
    if playables.Count() > 0 and playables[0].channelId <> invalid then return controlsVideoShuffle(playables, random)
    return libraryShuffle(playables, invalid, random)
end function

' The ids of the items a play order or a collection's movies hold, for the
' watch step of the whole from a server that sends none.
function controlsRowItemIds(rows as object) as object
    ids = []
    for each r in rows
        if r.item <> invalid
            ids.Push(r.item.id)
        else if r.video <> invalid
            ids.Push(r.video.id)
        else if r.song = invalid
            ids.Push(r.id)
        end if
    end for
    return ids
end function

' The step of a playlist or collection, holder, whose play order or movies
' are rows, as libraryChildrenStep has it.
function controlsRowsStep(holder as dynamic, rows as object, states as object) as integer
    return libraryChildrenStep(holder, controlsRowItemIds(rows), states)
end function

' Where id sits among ids, from 0; invalid for none.
function controlsIndexOf(ids as object, id as string) as dynamic
    for i = 0 to ids.Count() - 1
        if ids[i] = id then return i
    end for
    return invalid
end function

' The container line of an Up next card: where the answered row sits and in
' what, from the container the player was started in; "" for a title played
' outside any. A collection's index is found among its movies' ids.
function controlsUpNextLine(n as object, name as dynamic, count as dynamic, ids as dynamic) as string
    if name = invalid then return ""
    index = n.index
    if n.collectionId <> invalid and ids <> invalid then index = controlsIndexOf(ids, n.item.id)
    if index = invalid or count = invalid then return name
    return controlsContainerLine(index, count, name)
end function
