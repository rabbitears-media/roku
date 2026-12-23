' Content carries title, shortDescriptionLine1 (the caption),
' shortDescriptionLine2 (a second caption line), hdPosterUrl, and added
' fields: itemId; artWidth and artHeight; glyph, the kind its placeholder
' shows; watchStatus, UNWATCHED, PARTIAL, WATCHED or "", drawn as an amber dot
' in the art's top right corner; round,
' true for an artist, a channel or a person; tint, a round tile's
' placeholder color when not its item's; plain, true for a station with
' no art, drawn as the brand mark over its name; plays, true for a tile
' that plays when selected, with an arrow over its art; progress, 0 to 1,
' a bar along the art's foot; shared, true for a shared playlist, and
' smart, true for a list whose rules choose its contents, each marked
' along the art's bottom trailing edge, stacking leftward; and more, true
' for the tile that ends a row and opens the whole list, drawn as See all
' on a raised block.
sub draw()
    uiClear(m.top)
    c = m.top.itemContent
    if c = invalid then return
    ' Inset by the room uiGridLayout and uiRowsAt give each tile for its ring.
    g = m.top.CreateChild("Group")
    g.translation = [uiRingReach(), uiRingReach()]
    w = c.artWidth
    h = c.artHeight
    if c.round <> invalid and c.round
        tint = ""
        if c.tint <> invalid then tint = c.tint
        uiRound(g, c.itemId, 0, 0, w, c.glyph, c.hdPosterUrl, tint)
    else if c.more <> invalid and c.more
        uiShape(g, 16, 0, 0, w, h, uiColor("raised"))
        label = uiLabel(g, "See all", 30, true, "text", 0, h \ 2 - 20)
        label.width = w
        label.horizAlign = "center"
    else if c.plain <> invalid and c.plain
        uiShape(g, 16, 0, 0, w, h, uiColor("raised"))
        mark = h \ 4
        uiImage(g, "brand.png", (w - mark) \ 2, h \ 2 - mark - 4, mark, mark)
        name = uiLabel(g, c.title, 30, true, "text", 16, h \ 2 + 12)
        name.width = w - 32
        name.horizAlign = "center"
    else
        uiRect(g, 0, 0, w, h, uiArtColor(c.itemId))
        uiGlyph(g, c.glyph, w, h)
        uiArtPoster(g, w, h, c.hdPosterUrl)
    end if
    uiProgress(g, 0, h - 6, w, c.progress)
    if c.plays <> invalid and c.plays
        uiImage(g, "disc.png", (w - 80) \ 2, (h - 80) \ 2, 80, 80, uiColor("shade"))
        uiImage(g, "lucide-play-filled.png", (w - 40) \ 2, (h - 40) \ 2, 40, 40, uiColor("text"))
    end if
    uiWatchMark(g, c.watchStatus, 0, 0, w)
    x = w - 54
    for each icon in tileBadges(c.shared, c.smart)
        uiImage(g, "disc.png", x, h - 54, 40, 40, uiColor("shade"))
        uiImage(g, icon, x + 6, h - 48, 28, 28, uiColor("text"))
        x = x - 46
    end for
    title = uiLabel(g, c.title, 26, true, "text", 0, h + 12)
    title.width = w
    caption = uiLabel(g, c.shortDescriptionLine1, 24, false, "dim", 0, h + 46)
    caption.width = w
    caption.maxLines = 1
    if c.shortDescriptionLine2 <> "" then uiLabel(g, c.shortDescriptionLine2, 24, false, "dim", 0, h + 78).width = w
    if c.round <> invalid and c.round
        m.ring = uiImage(g, "disc-ring.png", -10, -10, w + 20, h + 20, uiColor("accent"))
        m.ring.visible = false
    else
        m.ring = uiRing(g, 0, 0, w, h)
    end if
    onFocus()
end sub

sub onFocus()
    if m.ring <> invalid then m.ring.visible = m.top.itemHasFocus and (m.top.gridHasFocus or m.top.rowListHasFocus)
end sub
