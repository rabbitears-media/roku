' Content carries title, shortDescriptionLine1 (what the entry stands
' for), hdPosterUrl, and the added fields itemId, glyph (the kind its
' placeholder shows), rowWidth and progress, as TileItem's, watchStep, which
' draws the watched mark, and current, true for the row a playlist or collection
' plays next. Its nodes are made once, as TileItem's.
sub init()
    ' Inset by the room uiGridLayout gives each row for its ring.
    m.g = m.top.CreateChild("Group")
    m.g.translation = [uiRingReach(), uiRingReach()]
    g = m.g
    m.bg = uiShape(g, 16, 0, 0, 0, 96, uiColor("raised"))
    m.tint = uiShape(g, 16, 0, 0, 0, 96, uiColor("accentTint"))
    m.back = uiRect(g, 8, 8, 80, 80, uiColor("raised"))
    ' Ends in its art poster.
    m.art = g.CreateChild("Group")
    m.art.translation = [8, 8]
    m.glyph = uiImage(m.art, "", 0, 0, 0, 0, uiColor("muted"))
    m.track = uiRect(g, 0, 0, 0, 0, uiColor("track"))
    m.bar = uiRect(g, 0, 0, 0, 0, uiColor("accent"))
    m.title = uiLabel(g, "", 30, true, "text", 108, 12)
    m.line = uiLabel(g, "", 24, false, "dim", 108, 54)
    m.line.maxLines = 1
    m.play = uiImage(g, "lucide-play-filled.png", 0, 34, 28, 28, uiColor("accent"))
    m.mark = uiImage(g, "", 0, 0, 0, 0, uiColor("accent"))
    m.ring = uiRing(g, 0, 0, 0, 96)
end sub

sub draw()
    c = m.top.itemContent
    m.g.visible = c <> invalid
    if c = invalid then return
    w = c.rowWidth
    m.bg.width = w
    isCurrent = c.current <> invalid and c.current
    m.tint.visible = isCurrent
    m.tint.width = w
    m.back.color = uiArtColor(c.itemId)
    uiGlyphOn(m.glyph, c.glyph, 80, 80)
    m.artShown = uiItemArt(m.art, m.artShown, 80, 80, c.hdPosterUrl)
    uiProgressOn(m.track, m.bar, 8, 82, 80, c.progress)
    m.title.text = c.title
    m.title.color = uiColor(uiPick(isCurrent, "accent", "text"))
    m.title.width = w - 188
    m.line.text = c.shortDescriptionLine1
    m.line.width = w - 188
    m.play.visible = isCurrent
    m.play.translation = [w - 112, 34]
    watchStep = -1
    if c.watchStep <> invalid then watchStep = c.watchStep
    uiWatchMarkOn(m.mark, watchStep, 0, 26, w - 12)
    uiRingOn(m.ring, 0, 0, w, 96)
    onFocus()
end sub

sub onFocus()
    m.ring.visible = m.top.itemHasFocus and m.top.listHasFocus
    m.bg.visible = m.ring.visible
end sub
