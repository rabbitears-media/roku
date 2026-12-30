' Content carries title, shortDescriptionLine1 (facts), description,
' hdPosterUrl, and the added fields itemId, watchStep (a watch step) and
' progress, 0 to 1, absent unless the episode resumes. Its nodes are made
' once, as TileItem's.
sub init()
    ' Inset by the room uiGridLayout gives each row for its ring.
    m.g = m.top.CreateChild("Group")
    m.g.translation = [uiRingReach(), uiRingReach()]
    g = m.g
    m.bg = uiShape(g, 16, 0, 0, 1080, 163, uiColor("raised"))
    ' Ends in its art poster.
    m.still = g.CreateChild("Group")
    m.still.translation = [14, 14]
    m.back = uiRect(m.still, 0, 0, 240, 135, uiColor("raised"))
    uiGlyph(m.still, "show", 240, 135)
    m.mark = uiImage(g, "", 0, 0, 0, 0, uiColor("accent"))
    m.track = uiRect(g, 0, 0, 0, 0, uiColor("track"))
    m.bar = uiRect(g, 0, 0, 0, 0, uiColor("accent"))
    m.title = uiLabel(g, "", 30, true, "text", 282, 22)
    m.title.width = 780
    m.line = uiLabel(g, "", 24, false, "dim", 282, 64)
    m.line.width = 780
    m.line.maxLines = 1
    m.description = uiLabel(g, "", 24, false, "sub", 282, 100)
    m.description.width = 780
    m.ring = uiRing(g, 0, 0, 1080, 163)
end sub

sub draw()
    c = m.top.itemContent
    m.g.visible = c <> invalid
    if c = invalid then return
    m.back.color = uiArtColor(c.itemId)
    m.stillShown = uiItemArt(m.still, m.stillShown, 240, 135, c.hdPosterUrl)
    uiWatchMarkOn(m.mark, c.watchStep, 14, 14, 240)
    uiProgressOn(m.track, m.bar, 14, 143, 240, c.progress)
    m.title.text = c.title
    m.line.text = c.shortDescriptionLine1
    m.description.text = c.description
    onFocus()
end sub

sub onFocus()
    m.ring.visible = m.top.itemHasFocus and m.top.listHasFocus
    m.bg.visible = m.top.itemHasFocus
end sub
