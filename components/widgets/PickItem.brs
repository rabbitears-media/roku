' A row of a checklist, a show's season or a collection's movie. Content
' carries title, shortDescriptionLine1, and the added fields rowWidth,
' status (what holds it, or "" for none), locked and checked. A locked row
' is dimmed, and a checked one has its box filled. Its nodes are made once,
' as TileItem's.
sub init()
    ' Inset by the room uiGridLayout gives each row for its ring.
    m.g = m.top.CreateChild("Group")
    m.g.translation = [uiRingReach(), uiRingReach()]
    g = m.g
    m.bg = uiShape(g, 16, 0, 0, 0, 84, uiColor("lift"))
    m.box = uiImage(g, "lucide-square.png", 18, 24, 36, 36, uiColor("dim"))
    m.title = uiLabel(g, "", 28, true, "text", 78, 8)
    m.line = uiLabel(g, "", 24, false, "dim", 78, 46)
    m.line.maxLines = 1
    m.status = uiLabel(g, "", 24, true, "text", 0, 0)
    m.status.height = 84
    m.status.vertAlign = "center"
    m.status.horizAlign = "right"
    m.ring = uiRing(g, 0, 0, 0, 84)
end sub

sub draw()
    c = m.top.itemContent
    m.g.visible = c <> invalid
    if c = invalid then return
    w = c.rowWidth
    m.bg.width = w
    if c.checked
        m.box.uri = "pkg:/images/lucide-square-check-filled.png"
        m.box.blendColor = uiColor(uiPick(c.locked, "dim", "accent"))
    else
        m.box.uri = "pkg:/images/lucide-square.png"
        m.box.blendColor = uiColor("dim")
    end if
    m.title.text = c.title
    m.title.width = w - 78 - 220
    m.line.text = c.shortDescriptionLine1
    m.line.width = w - 78 - 220
    m.status.text = requestsStatusLabel(c.status)
    m.status.color = uiColor(requestsStatusTone(c.status))
    m.status.width = 190
    m.status.translation = [w - 190 - 24, 0]
    opacity = 1.0
    if c.locked then opacity = 0.75
    m.title.opacity = opacity
    m.line.opacity = opacity
    m.box.opacity = opacity
    uiRingOn(m.ring, 0, 0, w, 84)
    onFocus()
end sub

sub onFocus()
    m.ring.visible = m.top.itemHasFocus and m.top.listHasFocus
    m.bg.visible = m.ring.visible
end sub
