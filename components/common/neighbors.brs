' Shared by Details and Video: the next and previous cards, and the page
' rising to show what is below the screen.

' Next then Previous, side by side, each a card under its own heading;
' answers how far the content below moves down, 0 without a neighbor.
' states holds the watch states of films and episodes; a video carries its own.
function neighborCards(related as dynamic, states as object, y as integer) as integer
    m.neighbors = {}
    ids = []
    for each n in libraryNeighbors(related, formatToday())
        x = uiMargin() + ids.Count() * 878
        uiLabel(m.top, n.heading, 30, true, "text", x, y)
        p = uiPanel(m.top, n.id, 16, x, y + 56, 850, 163, "card")
        video = n.item.kind = invalid
        uiArt(p, n.item, "poster", 14, 14, n.artWidth, 135, "", uiPick(video, "video", ""))
        state = n.item
        if not video then state = states[n.item.id.ToStr()]
        uiProgress(p, 14, 143, n.artWidth, libraryResumeFraction({ item: n.item, state: state, video: video }))
        tx = n.artWidth + 42
        uiLabel(p, n.title, 30, true, "text", tx, 22).width = 822 - tx
        uiLabel(p, n.line, 24, false, "dim", tx, 64, 822 - tx).maxLines = 1
        uiLabel(p, n.text, 24, false, "sub", tx, 100).width = 822 - tx
        p.removeChild(m.rings[n.id])
        p.appendChild(m.rings[n.id])
        m.neighbors[n.id] = n.navigate
        ids.Push(n.id)
    end for
    if ids.Count() = 0 then return 0
    m.layout.Push(ids)
    return 250
end function

' A page taller than the screen rises while id, the focused control, ends
' past the bottom margin, and settles once focus leaves it. The margin is
' the screen's, whatever the views were moved down for.
sub lift(id as dynamic)
    m.liftFor = id
    y = 0
    if id <> invalid and m.controls[id] <> invalid
        r = m.controls[id].boundingRect()
        bottom = 1040 - m.top.getParent().translation[1]
        if r.y + r.height > bottom then y = bottom - liftPageBottom()
    end if
    m.top.translation = [0, y]
end sub

' The page's bottom, measured once a draw, which builds the page anew from
' its first node; an arrow moves none.
function liftPageBottom() as float
    first = m.top.getChild(0)
    if m.liftPage = invalid or not m.liftPage.first.isSameNode(first)
        page = m.top.localBoundingRect()
        m.liftPage = { first: first, bottom: page.y + page.height }
    end if
    return m.liftPage.bottom
end function
