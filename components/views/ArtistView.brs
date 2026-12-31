' params.artist is the MusicArtist; Popular and the albums are loaded.
' Play takes the artist's songs, album by album: the first 400 at once, the
' rest as the queue plays; Shuffle takes every song at once.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.global.music.observeFieldScoped("now", "onNow")
    m.global.observeFieldScoped("watch", "onWatch")
    m.top.observeField("visible", "onUncovered")
    m.list = invalid
    m.shuffle = false
    m.controls = {}
    m.rings = {}
    m.layout = []
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.music.unobserveFieldScoped("now")
    m.global.unobserveFieldScoped("watch")
    netDropAll()
    return invalid
end function

sub load()
    netDraw("artist", { artistId: m.top.params.artist.id, profileId: m.global.profileId }, "onArtist")
end sub

' A second answer, the server's after a kept one, draws the page again,
' keeping the focus.
sub onArtist(event as object)
    r = event.getData()
    focused = m.top.isInFocusChain()
    at = 0
    if m.list <> invalid then at = m.list.itemFocused
    if m.page <> invalid then m.top.removeChild(m.page)
    m.page = m.top.CreateChild("Group")
    m.artist = invalid
    m.list = invalid
    m.controls = {}
    m.rings = {}
    if not r.ok
        uiLoadFailed(m.page, r)
        ' The focused control is gone; the view keeps focus so Back still works.
        if focused then m.top.setFocus(true)
        return
    end if
    a = r.data.artist
    m.artist = a
    m.popular = r.data.popular
    m.songFavorites = r.data.songFavorites
    m.albums = r.data.albums
    uiRound(m.page, a.id, uiMargin(), uiMargin(), 360, "artist", uiArtUrl(a, "poster"))
    uiLabel(m.page, a.name, 76, true, "text", 512, 90)
    parts = []
    for each f in musicArtistFacts(a)
        parts.Push({ text: f })
    end for
    uiFacts(m.page, parts, 512, 190)
    m.controls.play = uiButton(m.page, "play", "Play", "p", 0, 0, false, "lucide-play-filled.png")
    m.controls.shuffle = uiButton(m.page, "shuffle", "", "s", 0, 0, false, "lucide-shuffle.png")
    m.favorite = r.data.favorite
    m.controls.more = uiButton(m.page, "more", "", "s", 0, 0, false, "lucide-ellipsis.png")
    uiRow([m.controls.play, m.controls.shuffle, favoriteControl(m.page), m.controls.more], 512, 250, 20)
    m.layout = [["play", "shuffle", "favorite", "more"]]
    y = 360
    if a.overview <> invalid
        l = uiLabel(m.page, a.overview, 28, false, "sub", 512, y, 1100)
        l.maxLines = 2
        y = y + Int(l.boundingRect().height) + 34
    end if
    if m.popular.Count() > 0
        uiLabel(m.page, "Popular", 30, true, "text", 512, y)
        m.list = songList(512, y + 44, 1100, 5)
        m.controls.songs = m.list
        m.layout.Push(["songs"])
    end if
    if m.albums.Count() > 0 then albumRow()
    if m.list <> invalid
        drawSongs()
        if at > 0 and at < m.popular.Count() then m.list.jumpToItem = at
    end if
    if m.current = invalid or m.controls[m.current] = invalid then m.current = "play"
    if focused then uiFocus(m.current)
    rise()
end sub

' The albums, newest first, in one row along the bottom; the page rises
' to show it while it has focus.
sub albumRow()
    uiLabel(m.page, "Albums", 30, true, "text", uiMargin(), 890)
    content = CreateObject("roSGNode", "ContentNode")
    row = content.CreateChild("ContentNode")
    for each album in m.albums
        c = row.CreateChild("ContentNode")
        c.title = album.title
        caption = ""
        if album.year <> invalid then caption = album.year.ToStr()
        c.shortDescriptionLine1 = caption
        c.hdPosterUrl = uiArtUrl(album, "poster")
        c.addFields({ itemId: album.id, artWidth: 200, artHeight: 200, watchStep: -1, glyph: "album" })
    end for
    rows = m.page.CreateChild("RowList")
    rows.itemComponentName = "TileItem"
    rows.numRows = 1
    rows.itemSize = [1824, 290]
    rows.rowItemSize = uiRowSizes([[200, 280]])
    uiRowsAt(rows, uiMargin(), 946)
    rows.showRowLabel = [false]
    rows.rowFocusAnimationStyle = "floatingFocus"
    rows.drawFocusFeedback = false
    rows.content = content
    rows.observeFieldScoped("rowItemSelected", "onAlbum")
    m.controls.albums = rows
    m.layout.Push(["albums"])
end sub

sub onNow()
    if uiDropped(m.global.music, "now") then return
    if m.list <> invalid and songMoved() then drawSongs()
end sub

sub drawSongs()
    at = m.list.itemFocused
    m.list.content = songRows(m.popular, false, m.songFavorites)
    if at > 0 then m.list.jumpToItem = at
end sub

sub onSong(event as object)
    playSongs(m.popular, event.getData(), m.artist.name)
end sub

sub onAlbum(event as object)
    m.top.navigate = { to: "details", view: "AlbumView", album: m.albums[event.getData()[1]] }
end sub

sub onAllSongs(event as object)
    r = event.getData()
    if not r.ok or r.data.Count() = 0 then return
    songs = r.data
    start = 0
    if m.shuffle then start = Rnd(songs.Count()) - 1
    playSongs(songs, start, m.artist.name, m.shuffle, invalid, musicArtistMore(r))
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.artist = invalid then return false
    key = uiPlayKey(key)
    if key = "OK" and (m.current = "play" or m.current = "shuffle")
        m.shuffle = m.current = "shuffle"
        if m.shuffle
            ' A Shuffle deals from every song, as Apple's does.
            netLoad("rest", { op: "listMusicSongs", params: {}, query: { artistId: m.artist.id, sort: "released" }, offset: 0 }, "onAllSongs")
        else
            netLoad("list", musicArtistLoad(m.artist.id), "onAllSongs")
        end if
        return true
    end if
    if key = "OK" and m.current = "favorite"
        favoriteToggle(enumKinds().artist, m.artist.id)
        return true
    end if
    if itemMenuKey(key) then return true
    if key = "options" and m.current = "songs" and m.popular.Count() > 0
        songMenuOpen(m.popular, "artist")
        return true
    end if
    ' A track plays as OK plays it: on through Popular.
    if key = "play" and m.current = "songs" and m.popular.Count() > 0
        playSongs(m.popular, m.list.itemFocused, m.artist.name)
        return true
    end if
    if (key = "options" or key = "play") and m.current = "albums" and m.controls.albums.rowItemFocused[1] >= 0
        t = itemMenuAlbum(m.albums[m.controls.albums.rowItemFocused[1]])
        if key = "play" then return itemMenuPlay(t)
        t.artist = invalid
        itemMenu(t)
        return true
    end if
    if key = "OK" and m.current = "more"
        itemMenu({ item: m.artist, kind: enumKinds().artist, addable: itemMenuAdds() })
        return true
    end if
    moved = uiArrow(key)
    rise()
    return moved
end function

' The page rises to show the albums while they have focus, past whatever
' the views were moved down for, as the mini player does.
sub rise()
    y = 0
    if m.current = "albums" then y = -420 - m.top.getParent().translation[1]
    m.page.translation = [0, y]
end sub

' Popular follows the songs' play counts: a change to one of its songs
' reads it again at once, and any other, which may be a play of another of
' the artist's songs that moves it in, under the once-a-minute rule.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") or m.list = invalid then return
    if liveTouches(event.getData(), liveIds([m.popular])) then owe("watch") else watchedList(true)
end sub

sub onOwed(_owed as object)
    watchedNow()
    onWatchRead()
end sub

sub onWatchRead()
    netDrawCall("listMusicSongs", {}, { artistId: m.artist.id, sort: "popular", limit: 5 }, "onPopular")
end sub

sub onUncovered()
    owedShown()
    watchedShown()
end sub

sub onPopular(event as object)
    r = event.getData()
    if not r.ok or m.list = invalid then return
    m.popular = r.data.items
    drawSongs()
end sub
