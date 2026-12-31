' The menu of a tile, on the options key, and of a More button: rows from
' controlsMenu over a target. A view calls itemMenuKey first in its
' onKeyEvent and itemMenu with a target from itemMenuTitle, itemMenuVideo,
' itemMenuAlbum or itemMenuSeason, which carry what controlsMenu reads
' beside item, kind, play and open, navigations; favorite is whether the
' item is starred, invalid to ask the server, and top is true for a tile's
' menu, which leads with Play, Mark and Favorite, and absent for More's.
' show, season, artist, album and channel are navigations, set where the
' view is not already on that page. Whatever the menu changes, the views that
' show watch state read it again.

sub itemMenu(target as object)
    itemMenuClose()
    m.menuTarget = target
    itemMenuStep()
end sub

' What the menu needs from the server before it draws, one request at a
' time: the show or channel a For marks, then the star.
sub itemMenuStep()
    t = m.menuTarget
    if t.holderLoad <> invalid
        h = t.holderLoad
        t.holderLoad = invalid
        netCall(h.op, h.params, {}, invalid, "onItemMenuHolder")
        return
    end if
    if t.top = true and t.favorite = invalid and favoriteCall(t.kind, m.global.profileId, t.item.id, true) <> invalid
        netLoad("favorite", { profileId: m.global.profileId, itemId: t.item.id }, "onItemMenuFavorite")
        return
    end if
    itemMenuShow()
end sub

' A failed answer leaves For out rather than guess it.
sub onItemMenuHolder(event as object)
    r = event.getData()
    if r.ok
        itemMenuFor(m.menuTarget, r.data)
    else
        m.menuTarget.forKind = invalid
    end if
    itemMenuStep()
end sub

' A failed answer leaves the star out rather than guess it.
sub onItemMenuFavorite(event as object)
    r = event.getData()
    if r.ok then m.menuTarget.favorite = r.data.on
    itemMenuShow()
end sub

sub itemMenuShow()
    ' Focus stays in the view while the menu loads; gone, the viewer moved on.
    if not m.top.isInFocusChain()
        m.menuTarget = invalid
        return
    end if
    t = m.menuTarget
    m.menuRows = controlsMenu(t)
    if m.menuRows.Count() = 0 then return
    options = []
    for each row in m.menuRows
        o = { checked: false, disabled: false }
        o.Append(row)
        options.Push(o)
    end for
    title = "More"
    if t.top = true
        title = t.item.title
        if t.kind <> enumKinds().video and t.kind <> enumKinds().album and t.kind <> enumKinds().channel and t.kind <> enumKinds().playlist and t.kind <> enumKinds().collection and t.kind <> enumKinds().artist then title = itemTitle(t.item)
        if t.kind = enumKinds().playlist or t.kind = enumKinds().collection or t.kind = enumKinds().artist then title = t.item.name
    end if
    m.menuNode = m.top.CreateChild("OptionMenu")
    m.menuNode.heading = title
    m.menuNode.maxHeight = 880
    m.menuNode.start = 0
    m.menuNode.options = options
    ' A details page may have risen; the menu stays where the screen shows it.
    m.menuNode.translation = [(uiScreenWidth() - 660) \ 2, 100 - m.top.translation[1]]
    m.menuNode.observeFieldScoped("chosen", "onItemMenuChosen")
    m.menuNode.observeFieldScoped("cancelled", "itemMenuClose")
    m.menuNode.setFocus(true)
end sub

' The options key closes the menu it opened; true while the menu has the key.
' A redraw that cleared the view took the menu with it.
function itemMenuKey(key as string) as boolean
    if m.menuNode <> invalid and m.menuNode.getParent() = invalid then m.menuNode = invalid
    if m.menuNode = invalid then return false
    if key = "options" then itemMenuClose()
    return true
end function

sub itemMenuClose()
    if m.menuNode = invalid then return
    m.top.removeChild(m.menuNode)
    m.menuNode = invalid
    if m.current <> invalid then uiFocus(m.current)
end sub

sub onItemMenuChosen(event as object)
    id = m.menuRows[event.getData()].id
    t = m.menuTarget
    itemMenuClose()
    ' Called as t.act(id), the page's handler would run with t as its m.
    act = t.act
    if act <> invalid and act(id) then return
    menuAct(id, t)
end sub

' The remote's Play on a tile does what its menu's Play or Resume row does;
' false for an invalid target or a menu without one, so Play goes on to the
' music.
function itemMenuPlay(t as dynamic) as boolean
    if t = invalid then return false
    ' A channel's menu has no Play, but its page does: read the one video
    ' that Play plays and play it.
    if t.kind = enumKinds().channel
        m.menuAlone = t.alone = true
        netLoad("channelPlay", { channelId: t.item.id }, "onItemMenuChannel")
        return true
    end if
    for each row in controlsMenu(t)
        if row.id = "play"
            menuAct("play", t)
            return true
        end if
    end for
    return false
end function

' Does what a menu row says for target t; false for a row it does not know,
' which the view that added it handles.
function menuAct(id as string, t as object) as boolean
    profileId = m.global.profileId
    itemId = t.item.id
    audience = controlsAudienceCall(id, t.markId)
    if audience <> invalid
        netCall(audience.op, audience.params, {}, audience.body, "onItemMenuDone")
    else if id = "play" and t.container <> invalid
        containerPlay(t.container, false)
    else if id = "play" and t.kind = enumKinds().song
        from = t.from
        if from = invalid then from = t.item.albumTitle
        m.global.music.command = { op: "play", songs: [t.item], index: 0, from: from, shuffle: false, playlistId: invalid, more: invalid }
    else if id = "play" and t.kind = enumKinds().album
        menuAlbum(t, false)
    else if id = "play" and t.kind = enumKinds().artist
        m.menuFrom = t.item.name
        netLoad("rest", { op: "listMusicSongs", params: {}, query: { artistId: itemId, sort: "released" }, offset: 0 }, "onItemMenuSongs")
    else if id = "play" and t.episodes = true
        m.menuAlone = t.alone = true
        netLoad("nextEpisode", { itemId: itemId, profileId: profileId, show: t.kind = enumKinds().show }, "onItemMenuEpisodes")
    else if id = "play" and t.kind = enumKinds().playlist
        m.menuFrom = t.item.name
        m.menuPlaylistId = itemId
        netLoad("playOrder", { profileId: profileId, playlistId: itemId }, "onItemMenuOrder")
    else if id = "shuffle"
        menuAlbum(t, true)
    else if id = "play"
        m.top.navigate = t.play
    else if id = "start"
        n = {}
        n.Append(t.play)
        n.positionMs = 0
        m.top.navigate = n
    else if id = "details"
        m.top.navigate = t.open
    else if id = "show" and t.show.id <> invalid
        m.top.navigate = { to: "details", item: t.show }
    else if id = "show"
        netCall("getItem", { itemId: t.show.seasonId }, {}, invalid, "onItemMenuSeason")
    else if id = "season" or id = "artist" or id = "album" or id = "channel"
        m.top.navigate = t[id]
    else if id = "together"
        menuTogether(t)
    else if id = "playlist" or id = "station"
        addOpen(t, id)
    else if Left(id, 9) = "progress-"
        containerProgress(t.container, id.Mid(9))
    else if (id = "watched" or id = "unwatched") and t.kind = enumKinds().channel
        netCall("putYouTubeChannelWatchState", { profileId: profileId, channelId: itemId }, {}, { watched: id = "watched" }, "onItemMenuDone")
    else if (id = "watched" or id = "unwatched") and (t.kind = enumKinds().show or t.kind = enumKinds().season or t.kind = enumKinds().collection or t.kind = enumKinds().playlist)
        netLoad("markAll", { profileId: profileId, itemIds: [itemId], watched: id = "watched" }, "onItemMenuDone")
    else if id = "watched" or id = "unwatched"
        netCall("putWatchState", { profileId: profileId, itemId: itemId }, {}, { watched: id = "watched", positionMs: 0 }, "onItemMenuDone")
    else if id = "dismiss"
        netCall("dismissWatchState", { profileId: profileId, itemId: itemId }, {}, invalid, "onItemMenuDone")
    else if id = "favorite"
        c = favoriteCall(t.kind, profileId, itemId, t.favorite <> true)
        netCall(c.op, c.params, {}, invalid, "onItemMenuDone")
    else
        return false
    end if
    return true
end function

' Opens a Watch together on the item the container, show or season plays
' now, and shows its page, which lists the lobby.
sub menuTogether(t as object)
    m.togetherTarget = t.togetherItem
    if m.togetherTarget = invalid then m.togetherTarget = t.item
    netCall("openWatchTogether", {}, {}, { itemId: m.togetherTarget.id }, "onMenuTogether")
end sub

sub onMenuTogether(event as object)
    r = event.getData()
    if not r.ok
        menuNotice("Watch Together", r.message)
        return
    end if
    ti = m.togetherTarget
    if ti.channelId <> invalid
        m.top.navigate = { to: "details", view: "VideoView", video: ti }
    else
        m.top.navigate = { to: "details", item: ti }
    end if
end sub

' A For the adult has names the audience of holder, the movie or show a title
' follows, or the channel; choosing marks that, and By rating clears it.
sub itemMenuFor(t as object, holder as object)
    t.Append(controlsForOf(t.kind, holder, profileIsAdult(m.global.me.profiles, m.global.profileId)))
    t.holderLoad = invalid
end sub

sub onItemMenuDone(event as object)
    netWrote(event)
end sub

sub onItemMenuSeason(event as object)
    r = event.getData()
    if r.ok and r.data.parentId <> invalid then m.top.navigate = { to: "details", item: { id: r.data.parentId, kind: enumKinds().show } }
end sub

' Reads album t's songs, in disc then track order, to play.
sub menuAlbum(t as object, shuffled as boolean)
    m.menuFrom = t.item.title
    m.menuShuffle = shuffled
    netLoad("rest", { op: "listMusicSongs", params: {}, query: { albumId: t.item.id }, offset: 0 }, "onItemMenuAlbum")
end sub

' An album plays from its first song, or shuffled from a random one.
sub onItemMenuAlbum(event as object)
    r = event.getData()
    if not r.ok or r.data.Count() = 0 then return
    songs = r.data
    index = 0
    if m.menuShuffle then index = Rnd(songs.Count()) - 1
    m.global.music.command = { op: "play", songs: songs, index: index, from: m.menuFrom, shuffle: m.menuShuffle, playlistId: invalid, more: invalid }
end sub

' An artist's songs play from the first, in the order its page's Play
' plays them.
sub onItemMenuSongs(event as object)
    r = event.getData()
    if not r.ok or r.data.Count() = 0 then return
    m.global.music.command = { op: "play", songs: r.data, index: 0, from: m.menuFrom, shuffle: false, playlistId: invalid, more: invalid }
end sub

' A show or season plays the episode its page's Play plays.
sub onItemMenuEpisodes(event as object)
    r = event.getData()
    if not r.ok or r.data.episode = invalid then return
    route = { to: "player", item: r.data.episode }
    if m.menuAlone = true then route.AddReplace("alone", true)
    m.top.navigate = route
end sub

sub onItemMenuChannel(event as object)
    r = event.getData()
    if not r.ok then return
    route = controlsChannelPlay(r.data.resume, r.data.videos)
    if route = invalid then return
    if m.menuAlone = true then route.AddReplace("alone", true)
    m.top.navigate = route
end sub

' A music playlist plays from its top, as its page's Play does.
sub onItemMenuOrder(event as object)
    r = event.getData()
    if not r.ok then return
    songs = playOrderFrom(r.data, invalid).playables
    if songs.Count() = 0 then return
    w = musicWindow(songs, 0, playOrderMore(m.global.profileId, m.menuPlaylistId, r.data, songs))
    m.global.music.command = { op: "play", songs: w.songs, index: 0, from: m.menuFrom, shuffle: false, playlistId: m.menuPlaylistId, more: w.more }
end sub

' What a title's For marks: itself for a movie or show, the show it belongs
' to for a season or episode, which the menu asks for unless the view gives
' it with itemMenuFor; a video's is its channel's.
sub itemMenuHolderOf(t as object)
    kind = controlsForKind(t.kind)
    if kind = invalid or not profileIsAdult(m.global.me.profiles, m.global.profileId) then return
    if t.kind = enumKinds().movie or t.kind = enumKinds().show
        itemMenuFor(t, t.item)
    else if t.kind = enumKinds().season or t.kind = enumKinds().episode
        t.forKind = kind
        if t.item.showId <> invalid then t.holderLoad = { op: "getItem", params: { itemId: t.item.showId } }
    else if t.kind = enumKinds().video
        t.forKind = kind
        t.holderLoad = { op: "getYouTubeChannel", params: { channelId: t.item.channelId } }
    else if t.kind = enumKinds().channel
        itemMenuFor(t, t.item)
    end if
end sub

' A movie, show, season or episode's target, from states keyed by item id
' and progress keyed by show id. A show plays the next episode its progress
' names; without one, and for a season, Play reads the episode to play.
function itemMenuTitle(item as object, states as object, progress as object, favorite = invalid as dynamic) as object
    toDetails = { to: "details", item: item }
    toPlayer = { to: "player", item: item }
    togetherItem = invalid
    if item.kind = enumKinds().show
        p = progress[item.id.ToStr()]
        toPlayer = toDetails
        if p <> invalid and p.nextEpisodeId <> invalid
            toPlayer = { to: "player", item: { id: p.nextEpisodeId } }
            togetherItem = { id: p.nextEpisodeId, kind: enumKinds().episode }
        end if
    else if item.kind = enumKinds().season
        toPlayer = toDetails
    end if
    standing = libraryStanding(item, states, progress)
    ' A show the progress lacks has had nothing played: all of it is unwatched.
    if item.kind = enumKinds().show and progress[item.id.ToStr()] = invalid then standing.unwatched = 1
    inProgress = item.kind <> enumKinds().show and item.kind <> enumKinds().season and standing.inProgress
    ' A movie resumes in the edition its place belongs to, as its page preselects.
    state = states[item.id.ToStr()]
    if item.kind = enumKinds().movie and inProgress and state.editionId <> invalid then toPlayer.AddReplace("editionId", state.editionId)
    resuming = inProgress
    p = progress[item.id.ToStr()]
    if item.kind = enumKinds().show and p <> invalid then resuming = p.inProgress or (p.unwatched > 0 and p.unwatched < p.episodes)
    toShow = invalid
    toSeason = invalid
    if item.kind = enumKinds().episode
        if item.showId <> invalid then toShow = { id: item.showId, kind: enumKinds().show }
        if toShow = invalid and item.parentId <> invalid then toShow = { seasonId: item.parentId }
        if item.parentId <> invalid then toSeason = { to: "details", item: { id: item.parentId, kind: enumKinds().season } }
    else if item.kind = enumKinds().season and item.showId <> invalid
        toShow = { id: item.showId, kind: enumKinds().show }
    end if
    ' episodes: Play reads the episode to play of a season, or of a show whose
    ' progress names none, as its page reads it.
    t = { item: item, kind: item.kind, top: true, unwatched: standing.unwatched, resuming: resuming, startOver: inProgress, dismiss: inProgress, together: true, togetherItem: togetherItem, addable: itemMenuAdds(), play: toPlayer, open: toDetails, favorite: favorite, show: toShow, season: toSeason, episodes: toPlayer.to = "details" }
    itemMenuHolderOf(t)
    return t
end function

' The target of a tile x of kind, by the menu libraryTileKinds names for
' it; invalid for a kind with none. A title's reads states, progress and
' favorite.
function itemMenuOf(kind as string, x as object, states = {} as object, progress = {} as object, favorite = invalid as dynamic) as dynamic
    entry = libraryTileKinds()[kind]
    if entry = invalid then return invalid
    if entry.menu = "video" then return itemMenuVideo(x)
    if entry.menu = "album" then return itemMenuAlbum(x)
    if entry.menu = "song" then return itemMenuSong(x, invalid)
    if entry.menu = "title" then return itemMenuTitle(x, states, progress, favorite)
    if entry.menu = "container" then return itemMenuContainer(x, entry.noun)
    return invalid
end function

' A YouTube video's target; it carries its own watch state.
function itemMenuVideo(v as object, favorite = invalid as dynamic) as object
    unwatched = 1
    if v.watched then unwatched = 0
    channel = { to: "details", view: "ChannelView", channel: { id: v.channelId, title: v.channelTitle } }
    started = v.positionMs > 0
    t = { item: v, kind: enumKinds().video, top: true, unwatched: unwatched, resuming: started, startOver: started, dismiss: started, together: true, addable: itemMenuAdds(), details: false, play: { to: "player", item: v }, open: { to: "details", view: "VideoView", video: v }, favorite: favorite, channel: channel }
    itemMenuHolderOf(t)
    return t
end function

' A playlist, collection, artist or channel tile's target. A playlist of
' movies, tv or YouTube and a collection play from the profile's place, a
' music playlist from its top and an artist its songs; a channel has
' nothing to play here and opens its page.
function itemMenuContainer(x as object, kind as string, favorite = invalid as dynamic) as object
    t = { item: x, kind: kind, top: true, noPlay: true, details: true, favorite: favorite, addable: false }
    if kind = enumKinds().playlist
        t.open = { to: "details", view: "PlaylistView", list: x }
        t.noPlay = false
        if x.kind <> enumLibraries().music
            t.container = { kind: enumKinds().playlist, id: x.id, name: x.name, progress: invalid }
            t.unwatched = x.unwatchedCount
        end if
    else if kind = enumKinds().collection
        t.open = { to: "details", view: "CollectionView", collection: x }
        t.addable = itemMenuAdds()
        t.noPlay = false
        t.container = { kind: enumKinds().collection, id: x.id, name: x.name, progress: invalid }
        t.unwatched = x.unwatchedCount
    else if kind = enumKinds().artist
        t.open = { to: "details", view: "ArtistView", artist: x }
        t.addable = itemMenuAdds()
        t.noPlay = false
    else
        t.open = { to: "details", view: "ChannelView", channel: x }
        t.addable = itemMenuAdds()
        t.unwatched = x.unwatchedCount
        itemMenuHolderOf(t)
    end if
    return t
end function

function itemMenuAlbum(album as object, favorite = invalid as dynamic) as object
    artist = { to: "details", view: "ArtistView", artist: { id: album.artistId, name: album.artistName } }
    return { item: album, kind: enumKinds().album, top: true, shuffle: true, addable: itemMenuAdds(), details: false, favorite: favorite, artist: artist }
end function

' A song's target; its page names the one it is on by clearing artist or album.
function itemMenuSong(s as object, favorite as dynamic) as object
    artist = { to: "details", view: "ArtistView", artist: { id: s.artistId, name: s.artistName } }
    album = { to: "details", view: "AlbumView", album: { id: s.albumId, title: s.albumTitle, artistId: s.albumArtistId, artistName: s.artistName } }
    return { item: s, kind: enumKinds().song, top: true, favorite: favorite, addable: itemMenuAdds(), artist: artist, album: album }
end function

' A season's target on its show's page, from its episodes: Play resumes
' or starts the episode to watch next, else the first.
function itemMenuSeason(season as object, episodes as object, states as object) as object
    t = itemMenuTitle(season, states, {})
    ids = []
    for each e in episodes
        ids.Push(e.id)
    end for
    t.unwatched = libraryUnwatched(ids, states)
    i = libraryNextEpisode(episodes, states)
    if i < 0 then i = 0
    if episodes.Count() > 0
        t.episodes = false
        t.play = { to: "player", item: episodes[i] }
        t.togetherItem = episodes[i]
        target = controlsPlayTarget(episodes, states)
        t.resuming = target.resuming
    end if
    return t
end function

' Only an adult adds to a playlist or a station; a kid's playlists are the
' ones shared with them.
function itemMenuAdds() as boolean
    return profileIsAdult(m.global.me.profiles, m.global.profileId)
end function

' The target of a title's More button on its own page: item of kind,
' started, dismissable while it is in progress, whose Go to rows are the
' navigations set on it. For is the show's or channel's, holder.
function itemMenuPage(item as object, kind as string, started as boolean, holder as dynamic) as object
    t = { item: item, kind: kind, startOver: started, dismiss: started, together: invalid, addable: itemMenuAdds() }
    if holder <> invalid then itemMenuFor(t, holder)
    return t
end function
