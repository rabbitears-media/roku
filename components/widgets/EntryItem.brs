' Content carries title, shortDescriptionLine1 (what the entry stands
' for), hdPosterUrl, and the added fields itemId, glyph (the kind its
' placeholder shows), rowWidth and progress, as TileItem's, watchStatus, which
' draws the watched dot, and current, true for the row a playlist or collection
' plays next.
sub draw()
    uiClear(m.top)
    c = m.top.itemContent
    if c = invalid then return
    ' Inset by the room uiGridLayout gives each row for its ring.
    g = m.top.CreateChild("Group")
    g.translation = [uiRingReach(), uiRingReach()]
    w = c.rowWidth
    m.bg = uiShape(g, 16, 0, 0, w, 96, uiColor("raised"))
    isCurrent = c.current <> invalid and c.current
    if isCurrent then uiShape(g, 16, 0, 0, w, 96, uiColor("accentTint"))
    uiRect(g, 8, 8, 80, 80, uiArtColor(c.itemId))
    art = g.CreateChild("Group")
    art.translation = [8, 8]
    uiGlyph(art, c.glyph, 80, 80)
    uiArtPoster(art, 80, 80, c.hdPosterUrl)
    uiProgress(art, 0, 74, 80, c.progress)
    titleTone = "text"
    if isCurrent then titleTone = "accent"
    uiLabel(g, c.title, 30, true, titleTone, 108, 12).width = w - 188
    line = uiLabel(g, c.shortDescriptionLine1, 24, false, "dim", 108, 54)
    line.width = w - 188
    line.maxLines = 1
    if isCurrent then uiImage(g, "lucide-play-filled.png", w - 112, 34, 28, 28, uiColor("accent"))
    if c.watchStatus <> invalid then uiWatchMark(g, c.watchStatus, 0, 26, w - 12)
    m.ring = uiRing(g, 0, 0, w, 96)
    onFocus()
end sub

sub onFocus()
    if m.ring = invalid then return
    m.ring.visible = m.top.itemHasFocus and m.top.listHasFocus
    m.bg.visible = m.ring.visible
end sub
