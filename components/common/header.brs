' The detail pages' shared header: the links above the title, the title
' with its rating badge, and the format line. A view that draws it adds
' m.headerIds, the links' ids, as the first row of its layout.

' h is { eyebrow: [{ id, text }], title, rating }. Answers where the line
' under the title starts. A title that cannot share its line with the badge
' wraps to two lines and the badge sits at the line's end. centered puts
' the links and the title with its badge in the middle of the w from x.
function headerDraw(h as object, x as integer, y as integer, size as integer, w as integer, centered = false as boolean) as integer
    m.headerIds = []
    ex = x
    drawn = []
    for i = 0 to h.eyebrow.Count() - 1
        e = h.eyebrow[i]
        if i > 0
            dot = uiLabel(m.top, " · ", 28, false, "dim", ex, y + 8)
            drawn.Push(dot)
            ex = ex + dot.boundingRect().width
        end if
        p = uiPanel(m.top, e.id, 12, ex - 12, y, 0, 52, "ground")
        drawn.Push(p)
        l = uiLabel(p, e.text, 28, true, "accent", 12, 10)
        width = Int(l.boundingRect().width) + 24
        p.GetChild(0).width = width
        m.rings[e.id].width = width + 20
        ex = ex + width - 24
        m.headerIds.Push(e.id)
    end for
    if centered
        for each n in drawn
            n.translation = [n.translation[0] + (w - (ex - x)) \ 2, n.translation[1]]
        end for
    end if
    if h.eyebrow.Count() > 0 then y = y + 60
    t = uiLabel(m.top, h.title, size, true, "text", x, y)
    badge = invalid
    bw = 0
    if h.rating <> ""
        badge = m.top.CreateChild("Group")
        shape = uiImage(badge, "outline14.9.png", 0, 0, 0, 34, uiColor("dim"))
        label = uiLabel(badge, h.rating, 22, true, "dim", 12, 4)
        bw = Int(label.boundingRect().width) + 24
        shape.width = bw
    end if
    nat = Int(t.boundingRect().width)
    bx = x + nat + 20
    if nat + bw + 20 > w
        t.width = w - bw - 20
        t.wrap = true
        t.maxLines = 2
        bx = x + w - bw
        if centered then t.horizAlign = "center"
    else if centered
        shift = (w - nat - bw) \ 2
        if bw > 0 then shift = (w - nat - 20 - bw) \ 2
        t.translation = [x + shift, y]
        bx = bx + shift
    end if
    if badge <> invalid then badge.translation = [bx, y + Int(size / 4)]
    return y + Int(t.boundingRect().height) + 12
end function

' The format line's icons and texts from formatFormatLine, in one row 40
' under the sub-line at y. Answers where what follows starts: 40 further
' down, or y when there is no line.
function headerFormatLine(parts as object, x as integer, y as integer) as integer
    if parts.Count() = 0 then return y
    ly = y + 40
    for each p in parts
        uiImage(m.top, p.icon, x, ly + 2, 28, 28, uiColor("dim"))
        l = uiLabel(m.top, p.text, 26, false, "dim", x + 38, ly + 1)
        x = x + 38 + Int(l.boundingRect().width) + 36
    end for
    return ly
end function

' Where a header link goes: the show's or the season's page.
function headerTarget(ref as string, series as object, seasonItem as dynamic) as object
    if ref = "season" then return { to: "details", item: seasonItem }
    return { to: "details", item: series }
end function

' The header's spec for item: its links, whose ids are eb0, eb1 and whose
' targets m.eyebrow keeps, its title and its rating.
function headerSpec(item as object, series as dynamic, seasonItem as dynamic, firstEpisode = invalid as dynamic) as object
    m.eyebrow = formatDetailEyebrow(item, series, seasonItem)
    for i = 0 to m.eyebrow.Count() - 1
        m.eyebrow[i].id = "eb" + i.ToStr()
    end for
    return { eyebrow: m.eyebrow, title: formatDetailTitle(item, firstEpisode), rating: formatDetailRating(item, series) }
end function

' The header's links, when it has any, are the layout's first row.
sub headerLayout()
    if m.headerIds.Count() > 0 then m.layout.Unshift(m.headerIds)
end sub
