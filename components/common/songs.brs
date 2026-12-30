' Track lists of Artist and Album: a MarkupList that calls the page's
' onSong, its rows and each song's menu. The page defines drawSongs, which
' sets the list's rows again.

' A MarkupList of SongItem rows; its content comes from songRows.
function songList(x as integer, y as integer, w as integer, rows as integer) as object
    list = m.page.CreateChild("MarkupList")
    list.itemComponentName = "SongItem"
    uiGridLayout(list, x, y, w, 72, 0, 6)
    list.numRows = rows
    list.vertFocusAnimationStyle = "floatingFocus"
    list.drawFocusFeedback = false
    list.observeFieldScoped("itemSelected", "onSong")
    m.listWidth = w
    return list
end function

' Rows for songs, numbered by track or by position, the playing one marked.
function songRows(songs as object, byTrack as boolean, favorites = {} as object) as object
    playing = m.global.music.now.song
    m.songPlaying = songId(playing)
    content = CreateObject("roSGNode", "ContentNode")
    for i = 0 to songs.Count() - 1
        s = songs[i]
        c = content.CreateChild("ContentNode")
        c.title = s.title
        number = (i + 1).ToStr()
        if byTrack then number = musicSongNumber(s, i)
        duration = ""
        if s.durationMs <> invalid then duration = formatClock(Int(s.durationMs / 1000))
        c.addFields({ number: number, duration: duration, playing: playing <> invalid and playing.id = s.id, favorite: favorites.DoesExist(s.id.ToStr()), rowWidth: m.listWidth })
    end for
    return content
end function

' Whether the playing song is another than the one the rows mark: a pause
' or a resume is not.
function songMoved() as boolean
    return songId(m.global.music.now.song) <> m.songPlaying
end function

function songId(song as dynamic) as string
    if song = invalid then return ""
    return song.id.ToStr()
end function

' The menu of the focused song of songs on a page: its Favorite row flips the
' star the row shows; hide, "artist" or "album", names the page the song is
' already on.
sub songMenuOpen(songs as object, hide as string)
    itemMenu(songMenuTarget(songs, hide))
end sub

function songMenuTarget(songs as object, hide as string) as object
    s = songs[m.list.itemFocused]
    t = itemMenuSong(s, m.songFavorites.DoesExist(s.id.ToStr()))
    if hide <> "" then t[hide] = invalid
    t.act = songMenuAct
    m.menuSong = s
    return t
end function

function songMenuAct(id as string) as boolean
    if id = "favorite"
        key = m.menuSong.id.ToStr()
        if m.songFavorites.DoesExist(key) then m.songFavorites.Delete(key) else m.songFavorites[key] = true
        drawSongs()
    end if
    return false
end function
