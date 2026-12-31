sub testPlaylistCaptionCountsItsKind()
    assertEqual(playlistCaption({ kind: "music", itemCount: 48 }), "48 songs")
    assertEqual(playlistCaption({ kind: "movies", itemCount: 1 }), "1 movie")
    assertEqual(playlistCaption({ kind: "tv", itemCount: 12 }), "12 episodes")
    assertEqual(playlistCaption({ kind: "tv", itemCount: 12, access: "read", ownerName: "Ana" }), "12 episodes · Shared by Ana")
    assertEqual(playlistCaption({ kind: "tv", itemCount: 1, access: "owner", ownerName: "Me" }), "1 episode")
end sub

' The sparkles icon marks a smart list; no caption says so in words.
sub testASmartListsCaptionIsItsCountAlone()
    assertEqual(playlistCaption({ kind: "movies", itemCount: 3, smart: true }), "3 movies")
    assertEqual(playlistCaption({ kind: "tv", itemCount: 12, smart: true, access: "read", ownerName: "Ana" }), "12 episodes · Shared by Ana")
end sub

sub testEntryTitleByKind()
    assertEqual(playlistEntryTitle({ kind: "movie", item: { parsedTitle: "dune part two", metadata: { title: "Dune: Part Two" } } }), "Dune: Part Two")
    assertEqual(playlistEntryTitle({ kind: "show", item: { parsedTitle: "Harbor Lights" } }), "Harbor Lights")
    assertEqual(playlistEntryTitle({ kind: "artist", artist: { name: "Velvet Anchor" } }), "Velvet Anchor")
    assertEqual(playlistEntryTitle({ kind: "album", album: { title: "Low Tide" } }), "Low Tide")
    assertEqual(playlistEntryTitle({ kind: "song", song: { title: "Reckoner" } }), "Reckoner")
end sub

sub testEntryCaptionNamesWhatAContainerStandsFor()
    show = { kind: "show", itemCount: 12, durationMs: 520 * 60000, item: { metadata: { runtimeMinutes: 44 } } }
    assertEqual(playlistEntryCaption(show), "44m", "a show's typical episode, its seasons unknown")
    season = { kind: "season", itemCount: 1, durationMs: 50 * 60000, item: { parsedYear: 2021, metadata: { runtimeMinutes: 50 } } }
    assertEqual(playlistEntryCaption(season), "50m · 1 episode · 2021")
    assertEqual(playlistEntryCaption({ kind: "artist", itemCount: 9, durationMs: 0 }), "9 songs")
    assertEqual(playlistEntryCaption({ kind: "album", itemCount: 10, durationMs: 41 * 60000 }), "10 songs · 41m")
end sub

sub testEntryCaptionOfAPlayableThing()
    movie = { kind: "movie", itemCount: 1, durationMs: 166 * 60000, item: { metadata: { runtimeMinutes: 166, releaseDate: "2024-03-01" } } }
    assertEqual(playlistEntryCaption(movie), "2h 46m · 2024")
    episode = { kind: "episode", itemCount: 1, durationMs: 50 * 60000, item: { seasonNumber: 2, episodeNumber: 4, metadata: { runtimeMinutes: 50 } }, show: { parsedTitle: "Harbor Lights" } }
    assertEqual(playlistEntryCaption(episode), "50m · Harbor Lights")
    bare = { kind: "episode", itemCount: 1, durationMs: 50 * 60000, item: { metadata: { runtimeMinutes: 50 }, showTitle: "Silicon Valley" } }
    assertEqual(playlistEntryCaption(bare), "50m · Silicon Valley", "an entry without its show takes the item's showTitle")
    song = { kind: "song", itemCount: 1, durationMs: 215000, song: { artistName: "Velvet Anchor" } }
    assertEqual(playlistEntryCaption(song), "Velvet Anchor · 3:35")
end sub

sub testEntryArtIsTheItemsExceptASongsAlbum()
    assertEqual(playlistEntryArtId({ itemId: uid(7), kind: "show" }), uid(7))
    assertEqual(playlistEntryArtId({ itemId: uid(8), kind: "song", song: { albumId: uid(3) } }), uid(3))
end sub

sub testEntryArtIsWhatItsKindNamesCarries()
    assertEqual(playlistEntryArtPath({ itemId: uid(7), kind: "season", item: { id: uid(7), posterUrl: "/api/v2/artwork/w500/s.jpg" }, show: { id: uid(6), posterUrl: "/api/v2/artwork/w500/x.jpg" } }), "/api/v2/artwork/w500/s.jpg")
    assertEqual(playlistEntryArtPath({ itemId: uid(8), kind: "song", song: { albumId: uid(3), posterUrl: "/api/v2/artwork/caa/a.jpg" } }), "/api/v2/artwork/caa/a.jpg")
    assertEqual(playlistEntryArtPath({ itemId: uid(9), kind: "artist", artist: { id: uid(9), posterUrl: "/api/v2/artwork/music/r.jpg" } }), "/api/v2/artwork/music/r.jpg")
    assertEqual(playlistEntryArtPath({ collectionId: uid(12), kind: "collection", collection: { id: uid(12), posterUrl: "/api/v2/artwork/w500/c.jpg" } }), "/api/v2/artwork/w500/c.jpg")
end sub

sub testEntryArtWithoutTheFieldIsNone()
    assertEqual(playlistEntryArtPath({ itemId: uid(7), kind: "show", item: { id: uid(7) } }), "")
    assertEqual(playlistEntryArtPath({ itemId: uid(8), kind: "song", song: { albumId: uid(3) } }), "", "a song's album")
    assertEqual(playlistEntryArtPath({ collectionId: uid(12), kind: "collection", collection: { id: uid(12) } }), "")
end sub

sub testPlayOrderStartsAtAnEntrysFirstRow()
    rows = [
        { entryId: 1, itemId: 11, kind: "episode", item: { id: 11 } }
        { entryId: 1, itemId: 12, kind: "episode", item: { id: 12 } }
        { entryId: 2, itemId: 41, kind: "movie", item: { id: 41 } }
        { entryId: 3, itemId: 11, kind: "episode", item: { id: 11 } }
    ]
    r = playOrderFrom(rows, 2)
    assertEqual(r.index, 2)
    assertEqual(r.playables.Count(), 4, "nothing is deduplicated")
    assertEqual(r.playables[2].id, 41)
    assertEqual(playOrderFrom(rows, invalid).index, 0)
    assertEqual(playOrderFrom(rows, 99).index, invalid, "an unknown entry plays nothing")
end sub

function showRows() as object
    return [
        { entryId: 1, itemId: 5, kind: "movie", item: { id: 5 } }
        { entryId: 2, itemId: 11, kind: "episode", item: { id: 11, seasonNumber: 1 } }
        { entryId: 2, itemId: 12, kind: "episode", item: { id: 12, seasonNumber: 1 } }
        { entryId: 2, itemId: 13, kind: "episode", item: { id: 13, seasonNumber: 1 } }
    ]
end function

sub testAShowEntryPlaysAtItsResumePoint()
    states = { "12": { positionMs: 5000, watched: false, lastPlayedAt: "2025-01-02T00:00:00Z" } }
    assertEqual(playOrderFrom(showRows(), 2, states).index, 2, "the episode in progress")
    states = { "11": { positionMs: 0, watched: true, lastPlayedAt: "2025-01-02T00:00:00Z" } }
    assertEqual(playOrderFrom(showRows(), 2, states).index, 2, "the episode after the last watched")
    assertEqual(playOrderFrom(showRows(), 2, {}).index, 1, "nothing played: the first")
    assertEqual(playOrderFrom(showRows(), 2).index, 1, "no states: the first")
    states = { "11": { positionMs: 0, watched: true, lastPlayedAt: "a" }, "12": { positionMs: 0, watched: true, lastPlayedAt: "b" }, "13": { positionMs: 0, watched: true, lastPlayedAt: "c" } }
    assertEqual(playOrderFrom(showRows(), 2, states).index, 1, "all watched: the first")
end sub

sub testAnEntryOfNoPlayingRowsPlaysNothing()
    rows = [{ entryId: 1, itemId: 5, kind: "movie", item: { id: 5 } }, { entryId: 2, itemId: 6, kind: "podcast" }]
    assertEqual(playOrderFrom(rows, 2, {}).index, invalid, "its row plays nothing")
    assertEqual(playOrderFrom(rows, 3, {}).index, invalid, "it has no row")
    assertEqual(playOrderFrom(rows, invalid, {}).index, 0, "the whole order starts at the top")
end sub

sub testACollectionEntryPlaysItsMovieInProgressElseAfterTheLastWatched()
    rows = [
        { entryId: 1, itemId: 41, kind: "movie", item: { id: 41 } }
        { entryId: 1, itemId: 42, kind: "movie", item: { id: 42 } }
        { entryId: 1, itemId: 43, kind: "movie", item: { id: 43 } }
        { entryId: 2, itemId: 51, kind: "movie", item: { id: 51 } }
    ]
    states = { "42": { positionMs: 9000, watched: false, lastPlayedAt: "2025-01-02T00:00:00Z" } }
    assertEqual(playOrderFrom(rows, 1, states).index, 1, "in progress")
    states = { "41": { positionMs: 0, watched: true, lastPlayedAt: "2025-01-02T00:00:00Z" } }
    assertEqual(playOrderFrom(rows, 1, states).index, 1, "after the last watched")
    states = { "41": { positionMs: 0, watched: true, lastPlayedAt: "a" }, "43": { positionMs: 0, watched: true, lastPlayedAt: "b" } }
    assertEqual(playOrderFrom(rows, 1, states).index, 0, "the last watched is the last: the first, not the first unwatched")
    assertEqual(playOrderFrom(rows, 1, {}).index, 0, "nothing played: the first")
end sub

sub testAChannelEntryPlaysItsNewestVideoInProgressElseItsNewest()
    rows = [
        { entryId: "a", itemId: "v1", kind: "video", video: { id: "v1", publishedOn: "2025-01-01", positionMs: 0 } }
        { entryId: "a", itemId: "v2", kind: "video", video: { id: "v2", publishedOn: "2025-03-01", positionMs: 0 } }
        { entryId: "a", itemId: "v3", kind: "video", video: { id: "v3", publishedOn: "2025-02-01", positionMs: 4000 } }
        { entryId: "a", itemId: "v4", kind: "video", video: { id: "v4", publishedOn: "2024-12-01", positionMs: 8000 } }
    ]
    assertEqual(playOrderFrom(rows, "a", {}).index, 2, "the newest in progress")
    rows[2].video.positionMs = 0
    rows[3].video.positionMs = 0
    assertEqual(playOrderFrom(rows, "a", {}).index, 1, "none in progress: the newest")
end sub

sub testPlayOrderOfSongsIsTheirSongObjects()
    rows = [{ entryId: 5, itemId: 11, kind: "song", song: { id: 11, title: "Nude" } }, { entryId: 6, itemId: 12, kind: "song" }, { entryId: 7, itemId: 13, kind: "song", song: { id: 13, title: "Reckoner" } }]
    r = playOrderFrom(rows, 7)
    assertEqual(r.playables.Count(), 2, "a row without its song is left out")
    assertEqual(r.index, 1, "the index counts only what plays")
    assertEqual(r.playables[1].title, "Reckoner")
end sub

sub testAMusicPlaylistsQueueIsPagedFromItsPlayOrder()
    rows = [
        { entryId: 5, itemId: 11, kind: "song", song: { id: 11 } }
        { entryId: 6, itemId: 12, kind: "song", song: { id: 12 } }
        { entryId: 7, itemId: 13, kind: "song", song: { id: 13 } }
    ]
    songs = playOrderFrom(rows, invalid).playables
    expected = { op: "listPlaylistPlayOrder", params: { profileId: "p1", playlistId: "pl1" }, query: {}, offset: 3, total: 3 }
    assertEqual(playOrderMore("p1", "pl1", rows, songs), expected, "after the rows loaded")
    rows[1].song = invalid
    songs = playOrderFrom(rows, invalid).playables
    assertEqual(playOrderMore("p1", "pl1", rows, songs), invalid, "a row left out would put the rows and the queue out of step")
end sub

sub testCollectionCaptionCountsMovies()
    assertEqual(collectionCaption({ movieCount: 3 }), "3 movies")
    assertEqual(collectionCaption({ movieCount: 1 }), "1 movie")
end sub

sub testCollectionEntryHasNoItem()
    e = { id: 6, kind: "collection", collectionId: uid(12), itemCount: 3, durationMs: 330 * 60000, collection: { id: uid(12), name: "Harbor Lights Saga", movieCount: 3 } }
    assertEqual(playlistEntryTitle(e), "Harbor Lights Saga")
    assertEqual(playlistEntryCaption(e), "3 movies · 5h 30m")
    assertEqual(playlistEntryArtId(e), uid(12))
end sub

sub testPlayOrderStartsAtACollectionsFirstMovie()
    rows = [
        { entryId: 1, itemId: 31, kind: "movie", item: { id: 31 } }
        { entryId: 2, itemId: 41, kind: "movie", item: { id: 41 } }
        { entryId: 2, itemId: 42, kind: "movie", item: { id: 42 } }
        { entryId: 2, itemId: 43, kind: "movie", item: { id: 43 } }
    ]
    r = playOrderFrom(rows, 2)
    assertEqual(r.index, 1)
    assertEqual(r.playables[r.index].id, 41)
end sub

sub testEntryTitleNamesTheEditionWhenTheTitleHasSeveral()
    movie = { kind: "movie", editionId: 32, item: { parsedTitle: "Glass Orchard" } }
    assertEqual(playlistEntryTitle(movie), "Glass Orchard", "one edition: no name")
    movie.editionName = "Extended"
    assertEqual(playlistEntryTitle(movie), "Glass Orchard · Extended")
end sub

sub testPlayOrderRowsCarryTheirEdition()
    rows = [{ entryId: 2, itemId: 41, kind: "movie", editionId: 32, editionName: "Extended", item: { id: 41 } }, { entryId: 3, itemId: 11, kind: "episode", item: { id: 11 } }]
    r = playOrderFrom(rows, invalid)
    assertEqual(r.playables[0].editionId, 32, "the row's edition plays")
    assertEqual(r.playables[1].editionId, invalid, "none named: the server's default")
end sub

sub testAYouTubePlaylistCountsVideosAndNamesItsRows()
    assertEqual(playlistCaption({ kind: "youtube", itemCount: 3 }), "3 videos")
    assertEqual(playlistEntryTitle({ kind: "video", video: { title: "A talk" } }), "A talk")
    assertEqual(playlistEntryTitle({ kind: "channel", channel: { title: "Quiet Channel" } }), "Quiet Channel")
    assertEqual(playlistEntryCaption({ kind: "video", video: { channelTitle: "Quiet Channel", durationMs: 600000 }, itemCount: 1, durationMs: 600000 }), "10m · Quiet Channel")
    assertEqual(playlistEntryCaption({ kind: "channel", itemCount: 12, durationMs: 3600000 }), "12 videos · 1h")
    assertEqual(playlistEntryArtPath({ kind: "video", video: { posterUrl: "/api/v2/artwork/yt/v.jpg" } }), "/api/v2/artwork/yt/v.jpg")
    assertEqual(playlistEntryArtPath({ kind: "channel", channel: { posterUrl: "/api/v2/artwork/yt/c.jpg" } }), "/api/v2/artwork/yt/c.jpg")
end sub

sub testAYouTubeRowPlaysItsVideo()
    rows = [{ entryId: "a", kind: "video", itemId: "v1", video: { id: "v1", title: "One" } }, { entryId: "b", kind: "video", itemId: "v2", video: { id: "v2", title: "Two" } }]
    r = playOrderFrom(rows, "b")
    assertEqual([r.playables.Count(), r.playables[0].id, r.index], [2, "v1", 1])
end sub

' A kind a later server adds is a row with no title and the placeholder.
sub testAnEntryOfAnUnknownKindShowsNeutrally()
    e = { id: uid(9), playlistId: uid(1), position: 0, kind: "podcast", itemCount: 1, durationMs: 60000 }
    assertEqual(playlistEntryTitle(e), "")
    assertEqual(playlistEntryCaption(e), "")
    assertEqual(playlistEntryArtId(e), uid(9))
    assertEqual(playlistEntryArtPath(e), "")
    assertEqual(playOrderFrom([e], uid(9)), { playables: [], index: invalid })
end sub

' OK on a row opens what the row is; a song has no page and plays instead.
sub testAnEntryOpensThePageOfWhatItIs()
    movie = { id: uid(1), kind: "movie" }
    assertEqual(playlistEntryRoute({ kind: "movie", item: movie }), { to: "details", item: movie })
    season = { id: uid(2), kind: "season" }
    assertEqual(playlistEntryRoute({ kind: "season", item: season }), { to: "details", item: season }, "the router picks SeasonView by the kind")
    collection = { id: uid(3), name: "Saga" }
    assertEqual(playlistEntryRoute({ kind: "collection", collectionId: uid(3), collection: collection }), { to: "details", view: "CollectionView", collection: collection })
    video = { id: uid(4), title: "Clip" }
    assertEqual(playlistEntryRoute({ kind: "video", video: video }), { to: "details", view: "VideoView", video: video })
    channel = { id: uid(5), title: "Chan" }
    assertEqual(playlistEntryRoute({ kind: "channel", channel: channel }), { to: "details", view: "ChannelView", channel: channel })
    album = { id: uid(6), title: "Low Tide" }
    assertEqual(playlistEntryRoute({ kind: "album", album: album }), { to: "details", view: "AlbumView", album: album })
    artist = { id: uid(7), name: "Velvet Anchor" }
    assertEqual(playlistEntryRoute({ kind: "artist", artist: artist }), { to: "details", view: "ArtistView", artist: artist })
    assertEqual(playlistEntryRoute({ kind: "song", song: { id: uid(8) } }), invalid, "a song plays")
    assertEqual(playlistEntryRoute({ kind: "podcast", id: uid(9) }), invalid, "an unknown kind")
end sub

sub testAPlaylistAddsItsSongsOrItsPlayOrder()
    entries = [{ song: { id: uid(1) } }, { album: { id: uid(2) } }, { song: { id: uid(3) } }]
    assertEqual(playlistAddIds(entries, [], true), [uid(1), uid(3)], "a music playlist's songs")
    rows = [{ item: { id: uid(4) } }, { video: { id: uid(5) } }]
    assertEqual(playlistAddIds([{ item: { id: uid(9) } }], rows, false), [uid(4), uid(5)], "another's play order")
end sub

function entryIds(ids as object) as object
    out = []
    for each id in ids
        out.Push({ id: id })
    end for
    return out
end function

sub testAReloadKeepsTheBatchesLoadedPastItsHead()
    got = playlistReloaded(entryIds([1, 2, 3, 4, 5]), entryIds([1, 2, 3]))
    assertEqual(got.Count(), 5, "the later batches stay")
    assertEqual([got[0].id, got[2].id, got[3].id, got[4].id], [1, 3, 4, 5])
end sub

sub testAReloadTakesTheHeadAsItIsNow()
    head = entryIds([1, 2, 3])
    head[1].title = "new"
    got = playlistReloaded(entryIds([1, 2, 3, 4]), head)
    assertEqual(got[1].title, "new", "the head is the new read's")
    assertEqual(got.Count(), 4)
end sub

sub testAReloadWithNothingLoadedPastItsHeadHasNothingToKeep()
    assertEqual(playlistReloaded(entryIds([1, 2, 3]), entryIds([1, 2, 3])), invalid, "one batch: start paging afresh")
    assertEqual(playlistReloaded(entryIds([1, 2]), entryIds([1, 2, 3])), invalid, "an entry added")
end sub

sub testAReloadWhoseHeadMovedKeepsNothing()
    assertEqual(playlistReloaded(entryIds([1, 2, 3, 4]), entryIds([1, 3, 2])), invalid, "another order")
    assertEqual(playlistReloaded(entryIds([1, 2, 3, 4]), entryIds([1, 2, 9])), invalid, "another entry")
    assertEqual(playlistReloaded(entryIds([1, 2, 3, 4]), []), invalid, "emptied")
end sub
