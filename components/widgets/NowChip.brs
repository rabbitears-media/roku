sub init()
    m.top.focusable = true
    m.top.observeField("focusedChild", "onFocus")
    ' The id of the song drawn, "" while none is.
    m.shown = ""
    m.global.music.observeFieldScoped("now", "onNow")
    draw()
end sub

sub onNow()
    if uiDropped(m.global.music, "now") then return
    draw()
end sub

' Empty while nothing plays; drawn again only for another song.
sub draw()
    song = m.global.music.now.song
    shown = ""
    if song <> invalid then shown = song.id
    if shown = m.shown then return
    m.shown = shown
    uiClear(m.top)
    m.ring = invalid
    if song = invalid then return
    g = m.top.CreateChild("Group")
    shape = uiShape(g, 14, 0, 0, 0, 64, uiColor("raised"))
    uiArt(g, { id: song.albumId }, "poster", 8, 8, 48, 48, uiArtUrl(song, "poster"), "album")
    uiImage(g, "lucide-audio-lines.png", 72, 19, 26, 26, uiColor("accent"))
    l = uiLabel(g, song.title, 24, true, "text", 108, 4)
    artist = uiLabel(g, song.artistName, 22, false, "dim", 108, 34)
    w = chipWidth()
    l.width = w - 126
    l.maxLines = 1
    artist.width = w - 126
    artist.maxLines = 1
    shape.width = w
    m.ring = uiRing(g, 0, 0, w, 64)
    onFocus()
end sub

sub onFocus()
    if m.ring <> invalid then m.ring.visible = m.top.hasFocus()
end sub
