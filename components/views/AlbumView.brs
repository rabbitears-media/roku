' params.album is the MusicAlbum; its songs are loaded.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.global.music.observeFieldScoped("now", "onNow")
    m.page = m.top
    m.list = invalid
    m.controls = {}
    m.rings = {}
    m.layout = []
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.music.unobserveFieldScoped("now")
    netDropAll()
    return invalid
end function

sub load()
    netDraw("album", { albumId: m.top.params.album.id, profileId: m.global.profileId }, "onAlbum")
end sub

' A second answer, the server's after a kept one, draws the page again,
' keeping the focus.
sub onAlbum(event as object)
    r = event.getData()
    focused = m.top.isInFocusChain()
    at = 0
    if m.list <> invalid then at = m.list.itemFocused
    uiClear(m.top)
    m.list = invalid
    m.controls = {}
    m.rings = {}
    if not r.ok
        uiLoadFailed(m.top, r)
        ' The focused control is gone; the view keeps focus so Back still works.
        if focused then m.top.setFocus(true)
        return
    end if
    a = r.data.album
    m.songs = r.data.songs
    m.songFavorites = r.data.songFavorites
    facts = musicAlbumFacts(a)
    m.album = a
    uiArt(m.top, a, "poster", uiMargin(), uiMargin(), 360, 360, "", "album")
    title = uiLabel(m.top, a.title, 60, true, "text", uiMargin(), 476, 560)
    title.maxLines = 2
    y = 476 + Int(title.boundingRect().height) + 12
    fx = uiMargin()
    if a.artistName <> ""
        artist = uiLabel(m.top, a.artistName, 28, true, "accent", uiMargin(), y)
        fx = uiMargin() + Int(artist.boundingRect().width) + 18
    end if
    parts = []
    for each f in facts
        parts.Push({ text: f })
    end for
    if a.lossless then parts.Push({ text: "Lossless", tag: true })
    uiFacts(m.top, parts, fx, y)
    m.controls.play = uiButton(m.top, "play", "Play", "p", 0, 0, true, "lucide-play-filled.png")
    m.controls.shuffle = uiButton(m.top, "shuffle", "", "s", 0, 0, true, "lucide-shuffle.png")
    m.favorite = r.data.favorite
    m.controls.more = uiButton(m.top, "more", "", "s", 0, 0, true, "lucide-ellipsis.png")
    uiRow([m.controls.play, m.controls.shuffle, favoriteControl(m.top, true), m.controls.more], uiMargin(), y + 56, 20)
    if a.overview <> invalid
        l = uiLabel(m.top, a.overview, 26, false, "sub", uiMargin(), y + 160, 560)
        l.maxLines = 5
    end if
    m.list = songList(704, 196, 1128, 11)
    m.controls.songs = m.list
    m.layout = [["play", "shuffle", "favorite", "more", "songs"]]
    drawSongs()
    if at > 0 and at < m.songs.Count() then m.list.jumpToItem = at
    if m.current = invalid then m.current = "play"
    if focused then uiFocus(m.current)
end sub

' The playing song's row follows the queue.
sub onNow()
    if uiDropped(m.global.music, "now") then return
    if m.list <> invalid and songMoved() then drawSongs()
end sub

sub drawSongs()
    at = m.list.itemFocused
    m.list.content = songRows(m.songs, true, m.songFavorites)
    if at > 0 then m.list.jumpToItem = at
end sub

sub onSong(event as object)
    playSongs(m.songs, event.getData(), m.album.title)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.list = invalid then return false
    key = uiPlayKey(key)
    if itemMenuKey(key) then return true
    if key = "options" and m.current = "songs" and m.songs.Count() > 0
        songMenuOpen(m.songs, "album")
        return true
    end if
    ' A track plays as OK plays it: on through the album.
    if key = "play" and m.current = "songs" and m.songs.Count() > 0
        playSongs(m.songs, m.list.itemFocused, m.album.title)
        return true
    end if
    if key = "OK" and m.current = "more"
        t = itemMenuAlbum(m.album)
        t.top = false
        itemMenu(t)
        return true
    end if
    if key = "OK" and m.current = "play"
        playSongs(m.songs, 0, m.album.title)
    else if key = "OK" and m.current = "shuffle" and m.songs.Count() > 0
        playSongs(m.songs, Rnd(m.songs.Count()) - 1, m.album.title, true)
    else if key = "OK" and m.current = "favorite"
        favoriteToggle(enumKinds().album, m.album.id)
    else
        return uiArrow(key)
    end if
    return true
end function
