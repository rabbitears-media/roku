' A profile's playlists and those shared with it as the TV plays them; TVs
' never edit them.

' 48 songs, 12 episodes, 3 movies: what the play order holds, and whose it
' is when someone else's.
function playlistCaption(p as object) as string
    noun = { music: "song", tv: "episode", movies: "movie", youtube: "video" }[p.kind]
    text = formatCountOf(p.itemCount, noun)
    if p.access <> invalid and p.access <> "owner" and p.ownerName <> invalid then text = text + " · Shared by " + p.ownerName
    return text
end function

' 3 movies: what a collection holds for this profile.
function collectionCaption(c as object) as string
    return formatCountOf(c.movieCount, "movie")
end function

' "" for an entry whose kind this build does not know.
function playlistEntryTitle(e as object) as string
    if e.collection <> invalid then return e.collection.name
    if e.artist <> invalid then return e.artist.name
    if e.album <> invalid then return e.album.title
    if e.song <> invalid then return e.song.title
    if e.video <> invalid then return e.video.title
    if e.channel <> invalid then return e.channel.title
    if e.item = invalid then return ""
    title = itemTitle(e.item)
    if e.editionName <> invalid then title = title + " · " + e.editionName
    return title
end function

' A container says what it stands for; a single thing gives its facts, as
' the subline standard orders them.
function playlistEntryCaption(e as object) as string
    if e.kind = enumKinds().movie then return formatMovie(e.item)
    if e.kind = enumKinds().show then return formatShow(e.item, invalid)
    if e.kind = enumKinds().season then return formatSeason(e.item, e.itemCount, invalid)
    if e.kind = enumKinds().episode
        showName = invalid
        if e.show <> invalid then showName = itemTitle(e.show)
        return formatEpisodeOut(e.item, showName)
    end if
    if e.kind = enumKinds().video then return formatParts([formatLength(e.video.durationMs), e.video.channelTitle])
    noun = { artist: "song", album: "song", collection: "movie", channel: "video" }[e.kind]
    if noun <> invalid then return formatParts([formatCountOf(e.itemCount, noun), formatDuration(e.durationMs)])
    if e.kind = enumKinds().song then return formatParts([e.song.artistName, formatClock(Int(e.durationMs / 1000))])
    return ""
end function

' A collection entry has no itemId; its own id only colors the placeholder.
function playlistEntryArtId(e as object) as string
    if e.collectionId <> invalid then return e.collectionId
    if e.song <> invalid then return e.song.albumId
    if e.video <> invalid then return e.video.id
    if e.channel <> invalid then return e.channel.id
    if e.itemId <> invalid then return e.itemId
    return e.id
end function

' The server-relative address of an entry's art, the posterUrl of the
' object its kind names.
function playlistEntryArtPath(e as object) as string
    if e.collectionId <> invalid then return apiArtPath(e.collection, "posterUrl")
    art = e.item
    if e.kind = enumKinds().artist or e.kind = enumKinds().album or e.kind = enumKinds().song or e.kind = enumKinds().video or e.kind = enumKinds().channel then art = e[e.kind]
    return apiArtPath(art, "posterUrl")
end function

' The page an entry opens; invalid for a song, which has none, and for a
' kind this build does not know.
function playlistEntryRoute(e as object) as dynamic
    if e.collection <> invalid then return { to: "details", view: "CollectionView", collection: e.collection }
    if e.artist <> invalid then return { to: "details", view: "ArtistView", artist: e.artist }
    if e.album <> invalid then return { to: "details", view: "AlbumView", album: e.album }
    if e.video <> invalid then return { to: "details", view: "VideoView", video: e.video }
    if e.channel <> invalid then return { to: "details", view: "ChannelView", channel: e.channel }
    if e.item <> invalid then return { to: "details", item: e.item }
    return invalid
end function

' The entries of a playlist read again, head, its first batch as read now,
' when drawn, those held, hold more of the playlist than head and begin with
' the same entries: head, then the later batches already loaded, as the
' same continuation pages on; invalid when there are none to keep.
function playlistReloaded(drawn as object, head as object) as dynamic
    if head.Count() = 0 or drawn.Count() <= head.Count() then return invalid
    for i = 0 to head.Count() - 1
        if drawn[i].id <> head[i].id then return invalid
    end for
    entries = []
    entries.Append(head)
    for i = head.Count() to drawn.Count() - 1
        entries.Push(drawn[i])
    end for
    return entries
end function

' What the play order plays, an item or a song per row carrying the row's
' editionId, and where an entry's place sits among them, as playlistEntryStart
' has it with states, the profile's watch states by item id: invalid for an
' entry that plays nothing; without an entry, the top.
function playOrderFrom(rows as object, entryId as dynamic, states = {} as object) as object
    playables = []
    own = []
    for each r in rows
        p = r.item
        if r.kind = enumKinds().song then p = r.song
        if r.kind = enumKinds().video then p = r.video
        if p <> invalid
            if r.editionId <> invalid then p.AddReplace("editionId", r.editionId)
            if entryId <> invalid and r.entryId = entryId then own.Push({ at: playables.Count(), row: r })
            playables.Push(p)
        end if
    end for
    index = 0
    if entryId <> invalid then index = playlistEntryStart(own, states)
    return { playables: playables, index: index }
end function

' Which of an entry's playing rows, each { at, row }, its Play starts, as the
' other clients start it: a show or season's by libraryNextEpisode, a
' collection's movie by libraryResumePoint, a channel's newest video in
' progress, else its newest; else the first. Gives at of that row; invalid
' for none.
function playlistEntryStart(own as object, states as object) as dynamic
    if own.Count() = 0 then return invalid
    items = []
    for each o in own
        items.Push(o.row.item)
    end for
    k = 0
    kind = own[0].row.kind
    if kind = enumKinds().episode
        k = libraryNextEpisode(items, states)
    else if kind = enumKinds().movie
        k = libraryResumePoint(items, states)
    else if kind = enumKinds().video
        k = playlistNewestVideo(own)
    end if
    if k < 0 then k = 0
    return own[k].at
end function

' Index of the video of own with the latest publishedOn among those in
' progress, else among all of them; the first of equals.
function playlistNewestVideo(own as object) as integer
    best = -1
    bestGoing = false
    bestAt = ""
    for i = 0 to own.Count() - 1
        v = own[i].row.video
        going = v.positionMs <> invalid and v.positionMs > 0
        at = ""
        if v.publishedOn <> invalid then at = v.publishedOn
        if best < 0 or (going and not bestGoing) or (going = bestGoing and at > bestAt)
            best = i
            bestGoing = going
            bestAt = at
        end if
    end for
    return best
end function

' What a queue starting at songs[index] takes from songs, as { songs, index,
' more }: with paged, the "list" load's args for the rows after songs, every
' song before it, for Previous and Repeat all, and up to 200 from it, more
' then naming the rows after those, as the command copies every song it
' carries; without, all of them. paged.total, when known, is how many rows
' the list holds; more is invalid once the window reaches them.
function musicWindow(songs as object, index as integer, paged as dynamic) as object
    if paged = invalid then return { songs: songs, index: index, more: invalid }
    last = index + 200
    if last > songs.Count() then last = songs.Count()
    part = []
    for i = 0 to last - 1
        part.Push(songs[i])
    end for
    after = {}
    after.Append(paged)
    after.offset = paged.offset - songs.Count() + last
    if paged.total <> invalid and after.offset >= paged.total then after = invalid
    return { songs: part, index: index, more: after }
end function

' The "list" load of the first 400 of an artist's songs, in the order its
' page's Play plays them.
function musicArtistLoad(artistId as string) as object
    return { op: "listMusicSongs", params: {}, query: { artistId: artistId, sort: "released" }, offset: 0, max: 400 }
end function

' The args musicWindow pages the rest of an artist's songs by, from r, the
' answer to musicArtistLoad's load; invalid when it loaded them all.
function musicArtistMore(r as object) as dynamic
    if r.rest = invalid then return invalid
    paged = {}
    paged.Append(r.rest)
    paged.total = r.total
    return paged
end function

' The "list" load's args for a music playlist's play order after rows, which
' are loaded whole and queued as songs, as musicWindow takes them; invalid
' when a row stood for no song, which would put rows and queue out of step.
function playOrderMore(profileId as dynamic, playlistId as dynamic, rows as object, songs as object) as dynamic
    if songs.Count() <> rows.Count() then return invalid
    return { op: "listPlaylistPlayOrder", params: { profileId: profileId, playlistId: playlistId }, query: {}, offset: rows.Count(), total: rows.Count() }
end function

' What adding a playlist to another adds: a music playlist's songs, else
' the items of its play order, rows.
function playlistAddIds(entries as object, rows as object, music as boolean) as object
    if not music then return controlsRowItemIds(rows)
    ids = []
    for each e in entries
        if e.song <> invalid then ids.Push(e.song.id)
    end for
    return ids
end function
