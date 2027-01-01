' A request in My requests. Content carries title, shortDescriptionLine1
' (its kind and year), hdPosterUrl, and the added fields itemId (the tint
' of its placeholder), glyph, rowWidth, status, seasons (the line of how
' many are available) and reason. Its nodes are made once, as TileItem's.
sub init()
    ' Inset by the room uiGridLayout gives each row for its ring.
    m.g = m.top.CreateChild("Group")
    m.g.translation = [uiRingReach(), uiRingReach()]
    g = m.g
    m.bg = uiShape(g, 16, 0, 0, 0, 150, uiColor("lift"))
    ' The placeholder, then its art poster, which ends the group.
    m.art = g.CreateChild("Group")
    m.art.translation = [12, 21]
    m.back = uiRect(m.art, 0, 0, 72, 108, uiColor("raised"))
    m.glyph = uiImage(m.art, "", 0, 0, 0, 0, uiColor("muted"))
    m.title = uiLabel(g, "", 30, true, "text", 108, 10)
    m.status = uiLabel(g, "", 26, true, "text", 0, 12)
    m.status.horizAlign = "right"
    m.line = uiLabel(g, "", 24, false, "dim", 108, 50)
    m.line.maxLines = 1
    m.seasons = uiLabel(g, "", 24, false, "sub", 108, 82)
    m.seasons.maxLines = 1
    m.reason = uiLabel(g, "", 24, false, "sub", 108, 114)
    m.reason.maxLines = 1
    m.ring = uiRing(g, 0, 0, 0, 150)
end sub

sub draw()
    c = m.top.itemContent
    m.g.visible = c <> invalid
    if c = invalid then return
    w = c.rowWidth
    m.bg.width = w
    m.back.color = uiArtColor(c.itemId)
    uiGlyphOn(m.glyph, c.glyph, 72, 108)
    m.artShown = uiItemArt(m.art, m.artShown, 72, 108, c.hdPosterUrl)
    m.title.text = c.title
    m.title.width = w - 108 - 260
    m.status.text = requestsStatusLabel(c.status)
    m.status.color = uiColor(requestsStatusTone(c.status))
    m.status.width = 230
    m.status.translation = [w - 230 - 24, 12]
    m.line.text = c.shortDescriptionLine1
    m.line.width = w - 108 - 24
    m.seasons.text = c.seasons
    m.seasons.width = w - 108 - 24
    m.reason.text = c.reason
    m.reason.width = w - 108 - 24
    uiRingOn(m.ring, 0, 0, w, 150)
    onFocus()
end sub

sub onFocus()
    m.ring.visible = m.top.itemHasFocus and m.top.listHasFocus
    m.bg.visible = m.ring.visible
end sub
