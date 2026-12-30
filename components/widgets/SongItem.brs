' Content carries title, and the added fields number, duration, playing,
' favorite and rowWidth. The star follows the length and the dots close the
' row: the options key opens the song's menu. Its nodes are made once, as
' TileItem's.
sub init()
    ' Inset by the room uiGridLayout gives each row for its ring.
    m.g = m.top.CreateChild("Group")
    m.g.translation = [uiRingReach(), uiRingReach()]
    g = m.g
    m.bg = uiShape(g, 16, 0, 0, 0, 72, uiColor("raised"))
    m.lines = uiImage(g, "lucide-audio-lines.png", 42, 23, 26, 26, uiColor("accent"))
    m.number = uiLabel(g, "", 28, false, "dim", 0, 0)
    m.number.width = 70
    m.number.height = 72
    m.number.horizAlign = "right"
    m.number.vertAlign = "center"
    m.title = uiLabel(g, "", 30, true, "text", 92, 0)
    m.title.height = 72
    m.title.vertAlign = "center"
    m.duration = uiLabel(g, "", 28, false, "dim", 0, 0)
    m.duration.width = 116
    m.duration.height = 72
    m.duration.horizAlign = "right"
    m.duration.vertAlign = "center"
    m.star = uiImage(g, "lucide-star-filled.png", 0, 22, 28, 28, uiColor("accent"))
    m.more = uiImage(g, "lucide-ellipsis.png", 0, 20, 32, 32, uiColor("muted"))
    m.ring = uiRing(g, 0, 0, 0, 72)
    m.playing = false
end sub

sub draw()
    c = m.top.itemContent
    m.g.visible = c <> invalid
    if c = invalid then return
    w = c.rowWidth
    m.bg.width = w
    m.playing = c.playing
    m.lines.visible = c.playing
    m.number.visible = not c.playing
    m.number.text = c.number
    m.title.text = c.title
    m.title.color = uiColor(uiPick(c.playing, "accent", "text"))
    m.title.width = w - 92 - 250
    m.duration.text = c.duration
    m.duration.translation = [w - 250, 0]
    m.star.visible = c.favorite
    m.star.translation = [w - 124, 22]
    m.more.translation = [w - 76, 20]
    uiRingOn(m.ring, 0, 0, w, 72)
    onFocus()
end sub

sub onFocus()
    m.ring.visible = m.top.itemHasFocus and m.top.listHasFocus
    m.bg.visible = m.playing or m.ring.visible
end sub
