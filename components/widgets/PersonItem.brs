' Content carries title, the person's name; shortDescriptionLine1, their
' character or jobs; hdPosterUrl, their photo; and tint, the disc's color
' under it. A column 182 wide, the photo a disc 140 across over the two
' lines. Its nodes are made once; each content sets them, and only a new
' photo makes a node.
sub init()
    ' Inset by the room uiRowsAt gives each item for its ring.
    g = m.top.CreateChild("Group")
    g.translation = [uiRingReach(), uiRingReach()]
    m.disc = g.CreateChild("MaskGroup")
    m.disc.maskUri = "pkg:/images/disc.png"
    m.disc.maskSize = [140, 140]
    m.disc.translation = [21, 0]
    m.back = uiImage(m.disc, "disc.png", 0, 0, 140, 140)
    uiGlyphOn(uiImage(m.disc, "", 0, 0, 0, 0, uiColor("muted")), "person", 140, 140)
    m.name = uiLabel(g, "", 24, true, "text", 0, 150)
    m.name.width = 182
    m.name.horizAlign = "center"
    m.field = uiLabel(g, "", 24, false, "dim", 0, 182)
    m.field.width = 182
    m.field.horizAlign = "center"
    m.ring = uiImage(g, "disc-ring.png", 11, -10, 160, 160, uiColor("accent"))
    m.ring.visible = false
end sub

sub draw()
    c = m.top.itemContent
    if c = invalid then return
    m.back.blendColor = c.tint
    m.art = uiItemArt(m.disc, m.art, 140, 140, c.hdPosterUrl)
    m.name.text = c.title
    m.field.text = c.shortDescriptionLine1
end sub

sub onFocus()
    m.ring.visible = m.top.itemHasFocus and m.top.rowListHasFocus
end sub
