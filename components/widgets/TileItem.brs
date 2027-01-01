' Content carries title, shortDescriptionLine1 (the caption),
' shortDescriptionLine2 (a second caption line), hdPosterUrl, and added
' fields: itemId; artWidth and artHeight; glyph, the kind its placeholder
' shows; watchStep, a watch step or -1 for none, drawn as uiWatchMark draws
' it in the art's top right corner; round,
' true for an artist, a channel or a person; tint, a round tile's
' placeholder color when not its item's; plain, true for a station with
' no art, drawn as the brand mark over its name; plays, true for a tile
' that plays when selected, with an arrow over its art; progress, 0 to 1,
' a bar along the art's foot; shared, true for a shared playlist, and
' smart, true for a list whose rules choose its contents, each marked
' along the art's bottom trailing edge, stacking leftward; and more, true
' for the tile that ends a row and opens the whole list, drawn as See all
' on a raised block; and requestStatus, a request's status, drawn as a
' badge over the art's bottom leading edge.
' Its nodes are made once; each content sets them, and only new art makes
' a node.
sub init()
    ' Inset by the room uiGridLayout and uiRowsAt give each tile for its ring.
    m.g = m.top.CreateChild("Group")
    m.g.translation = [uiRingReach(), uiRingReach()]
    g = m.g
    m.block = uiShape(g, 16, 0, 0, 0, 0, uiColor("raised"))
    ' Art over its placeholder, a block or for a round tile a disc; each box
    ' ends in its art poster.
    m.square = g.CreateChild("Group")
    m.squareBack = uiRect(m.square, 0, 0, 0, 0, uiColor("raised"))
    m.squareGlyph = uiImage(m.square, "", 0, 0, 0, 0, uiColor("muted"))
    m.disc = g.CreateChild("MaskGroup")
    m.disc.maskUri = "pkg:/images/disc.png"
    m.discBack = uiImage(m.disc, "disc.png", 0, 0, 0, 0)
    m.discGlyph = uiImage(m.disc, "", 0, 0, 0, 0, uiColor("muted"))
    m.brand = uiImage(g, "brand.png", 0, 0, 0, 0)
    m.seeAll = uiLabel(g, "See all", 30, true, "text", 0, 0)
    m.seeAll.horizAlign = "center"
    m.name = uiLabel(g, "", 30, true, "text", 16, 0)
    m.name.horizAlign = "center"
    m.track = uiRect(g, 0, 0, 0, 0, uiColor("track"))
    m.bar = uiRect(g, 0, 0, 0, 0, uiColor("accent"))
    m.playDisc = uiImage(g, "disc.png", 0, 0, 80, 80, uiColor("shade"))
    m.playIcon = uiImage(g, "lucide-play-filled.png", 0, 0, 40, 40, uiColor("text"))
    m.mark = uiImage(g, "", 0, 0, 0, 0, uiColor("accent"))
    m.badges = []
    for i = 0 to 1
        m.badges.Push({ disc: uiImage(g, "disc.png", 0, 0, 40, 40, uiColor("shade")), icon: uiImage(g, "", 0, 0, 28, 28, uiColor("text")) })
    end for
    m.status = g.CreateChild("Group")
    m.statusBack = uiShape(m.status, 12, 0, 0, 0, 36, uiColor("shade"))
    m.statusDot = uiImage(m.status, "disc.png", 12, 12, 12, 12, uiColor("text"))
    m.statusText = uiLabel(m.status, "", 22, true, "text", 32, 4)
    m.title = uiLabel(g, "", 26, true, "text", 0, 0)
    m.caption = uiLabel(g, "", 24, false, "dim", 0, 0)
    m.caption.maxLines = 1
    m.caption2 = uiLabel(g, "", 24, false, "dim", 0, 0)
    m.ring = uiRing(g, 0, 0, 0, 0)
end sub

sub draw()
    c = m.top.itemContent
    m.g.visible = c <> invalid
    if c = invalid then return
    w = c.artWidth
    h = c.artHeight
    round = c.round <> invalid and c.round
    more = not round and c.more <> invalid and c.more
    plain = not round and not more and c.plain <> invalid and c.plain
    m.disc.visible = round
    m.square.visible = not (round or more or plain)
    m.block.visible = more or plain
    m.seeAll.visible = more
    m.brand.visible = plain
    m.name.visible = plain
    m.block.width = w
    m.block.height = h
    if round
        tint = ""
        if c.tint <> invalid then tint = c.tint
        if tint = "" then tint = uiArtColor(c.itemId)
        m.disc.maskSize = [w, w]
        m.discBack.width = w
        m.discBack.height = w
        m.discBack.blendColor = tint
        uiGlyphOn(m.discGlyph, c.glyph, w, w)
        m.discArt = uiItemArt(m.disc, m.discArt, w, w, c.hdPosterUrl)
        uiImageSet(m.ring, "disc-ring.png", -10, -10, w + 20, h + 20)
    else
        uiRingOn(m.ring, 0, 0, w, h)
    end if
    if more
        m.seeAll.translation = [0, h \ 2 - 20]
        m.seeAll.width = w
    else if plain
        mark = h \ 4
        uiImageSet(m.brand, "brand.png", (w - mark) \ 2, h \ 2 - mark - 4, mark, mark)
        m.name.text = c.title
        m.name.translation = [16, h \ 2 + 12]
        m.name.width = w - 32
    else if not round
        m.squareBack.width = w
        m.squareBack.height = h
        m.squareBack.color = uiArtColor(c.itemId)
        uiGlyphOn(m.squareGlyph, c.glyph, w, h)
        m.squareArt = uiItemArt(m.square, m.squareArt, w, h, c.hdPosterUrl)
    end if
    uiProgressOn(m.track, m.bar, 0, h - 6, w, c.progress)
    plays = c.plays <> invalid and c.plays
    m.playDisc.visible = plays
    m.playIcon.visible = plays
    m.playDisc.translation = [(w - 80) \ 2, (h - 80) \ 2]
    m.playIcon.translation = [(w - 40) \ 2, (h - 40) \ 2]
    uiWatchMarkOn(m.mark, c.watchStep, 0, 0, w)
    icons = tileBadges(c.shared, c.smart)
    for i = 0 to m.badges.Count() - 1
        b = m.badges[i]
        b.disc.visible = i < icons.Count()
        b.icon.visible = b.disc.visible
        x = w - 54 - i * 46
        b.disc.translation = [x, h - 54]
        if b.icon.visible then uiImageSet(b.icon, icons[i], x + 6, h - 48, 28, 28)
    end for
    drawStatus(c, h)
    m.title.text = c.title
    m.title.translation = [0, h + 12]
    m.title.width = w
    m.caption.text = c.shortDescriptionLine1
    m.caption.translation = [0, h + 46]
    m.caption.width = w
    m.caption2.visible = c.shortDescriptionLine2 <> ""
    m.caption2.text = c.shortDescriptionLine2
    m.caption2.translation = [0, h + 78]
    m.caption2.width = w
    onFocus()
end sub

sub onFocus()
    m.ring.visible = m.top.itemHasFocus and (m.top.gridHasFocus or m.top.rowListHasFocus)
end sub

' The request status badge, or none for a tile without one or one this
' build doesn't know.
sub drawStatus(c as object, h as integer)
    label = ""
    if c.requestStatus <> invalid then label = requestsStatusLabel(c.requestStatus)
    m.status.visible = label <> ""
    if label = "" then return
    tone = uiColor(requestsStatusTone(c.requestStatus))
    m.statusDot.blendColor = tone
    m.statusText.color = tone
    m.statusText.text = label
    m.statusBack.width = Int(m.statusText.boundingRect().width) + 46
    m.status.translation = [8, h - 44]
end sub
