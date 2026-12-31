sub init()
    m.top.focusable = true
    m.top.observeField("focusedChild", "uiRestore")
end sub

sub draw()
    uiClear(m.top)
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.current = invalid
    w = m.top.menuWidth
    panel = uiShape(m.top, 16, 0, 0, w, 0, uiColor("raised"))
    clip = m.top.CreateChild("Group")
    m.rows = clip.CreateChild("Group")
    y = 12
    if m.top.title <> ""
        uiLabel(m.rows, m.top.title, 32, true, "text", 30, y + 16)
        y = y + 64
    end if
    if m.top.message <> ""
        l = uiLabel(m.rows, m.top.message, 26, false, "sub", 30, y, w - 60)
        y = y + Int(l.boundingRect().height) + 20
    end if
    if m.top.heading <> "" and m.top.back
        uiImage(m.rows, "lucide-chevron-left.png", 22, y + 6, 32, 32, uiColor("accent"))
        uiLabel(m.rows, m.top.heading, 26, true, "accent", 58, y + 4)
        y = y + 52
    else if m.top.heading <> ""
        uiLabel(m.rows, m.top.heading, 24, false, "dim", 30, y + 8)
        y = y + 52
    end if
    options = m.top.options
    if options.Count() > 0 and options[0].swatch <> invalid
        y = swatches(options, y)
        options = []
    end if
    ' The row focused first, which every draw builds down to.
    m.reveals = -1
    for i = 0 to options.Count() - 1
        if (options[i].checked = true and m.top.start < 0) or i = m.top.start then m.reveals = i
    end for
    m.options = options
    m.built = 0
    m.y = y
    grow()
    if m.current <> invalid then m.top.focused = m.current.ToInt()
    m.height = m.y + 8
    if m.top.maxHeight > 0 and m.height > m.top.maxHeight
        m.height = m.top.maxHeight
        clip.clippingRect = [0, 0, w, m.height]
    end if
    panel.height = m.height
    reveal()
end sub

' Builds the rows down to a screen past the focused one, so a move finds
' them drawn and the rest wait until focus nears them; a peek stops past
' the row it reveals once the panel is full.
sub grow()
    w = m.top.menuWidth
    y = m.y
    ahead = m.top.maxHeight
    if m.top.peek then ahead = 0
    while m.built < m.options.Count()
        if m.top.maxHeight > 0 and m.built > m.reveals and m.current <> invalid
            if y > m.top.maxHeight and y > m.controls[m.current].translation[1] + 88 + ahead then exit while
        end if
        i = m.built
        o = m.options[i]
        if o.heading = true
            ' A heading is no row: it is never focused, and its options sit under it.
            if o.avatar <> invalid
                ' An avatar card: the picture over its name, larger than a caption.
                uiAvatar(m.rows, o.avatar, 30, y + 8, 64)
                l = uiLabel(m.rows, o.label, 32, true, "text", 110, y + 8)
                l.height = 64
                l.vertAlign = "center"
                y = y + 84
            else
                if o.icon <> invalid then uiImage(m.rows, o.icon, 30, y + 12, 28, 28, uiColor("dim"))
                uiLabel(m.rows, o.label, 24, true, "dim", 70, y + 10)
                y = y + 52
            end if
            if o.rule = true
                uiRect(m.rows, 22, y + 2, w - 44, 1, uiColor("rule"))
                y = y + 8
            end if
        else
            h = 76
            if o.callout <> invalid then h = 108
            row = uiPanel(m.rows, i.ToStr(), 12, 12, y, w - 24, h, "raised")
            ' Rows sit closer than a ring reaches, so a row drawn later would
            ' cover the ring of the one above: only the checked row has a fill,
            ' and that one translucent.
            row.GetChild(0).visible = o.checked
            indent = 0
            if o.indent = true then indent = 40
            if o.checked
                row.GetChild(0).blendColor = "0xFFFFFF14"
                uiImage(row, "lucide-check.png", 18 + indent, 25, 26, 26, uiColor("accent"))
            end if
            ' A row's icon stands in its label's place.
            if o.icon <> invalid then uiImage(row, o.icon, 62 + indent, 25, 26, 26, uiColor("text"))
            if o.box = true then uiImage(row, "lucide-square-check-filled.png", 14, 20, 36, 36, uiColor("accent"))
            if o.box = false then uiImage(row, "lucide-square.png", 14, 20, 36, 36, uiColor("dim"))
            if o.glyph <> invalid then uiImage(row, o.glyph, 19, 25, 26, 26, o.glyphColor)
            labelX = 62 + indent
            if o.avatar <> invalid then uiAvatar(row, o.avatar, 14, 18, 40)
            right = 18
            if o.more = true
                uiImage(row, "lucide-chevron-right.png", w - 24 - 18 - 26, 25, 26, 26, uiColor("dim"))
                right = 18 + 34
            end if
            labelTone = "text"
            if o.labelTone <> invalid then labelTone = o.labelTone
            if o.detail = invalid or o.detail = ""
                uiLabel(row, o.label, 26, true, labelTone, labelX, 22)
            else
                uiLabel(row, o.label, 26, true, labelTone, labelX, 8)
                tone = "sub"
                if o.detailTone <> invalid then tone = o.detailTone
                detailY = 40
                if o.callout <> invalid
                    uiLabel(row, o.callout, 24, true, "warn", 62, 40)
                    detailY = 72
                end if
                uiLabel(row, o.detail, 24, false, tone, 62, detailY)
            end if
            if o.verdict <> invalid
                v = uiLabel(row, o.verdict, 24, true, o.tone, 0, 0, 0)
                v.width = w - 24 - right
                v.height = h
                v.horizAlign = "right"
                v.vertAlign = "center"
            end if
            if o.verdictColor <> invalid then uiImage(row, "disc.png", w - 24 - right - 32, (h - 32) \ 2, 32, 32, o.verdictColor)
            if o.disabled
                row.opacity = 0.45
            else if o.info <> true
                m.layout.Push([i.ToStr()])
                if m.current = invalid or (o.checked and m.top.start < 0) or i = m.top.start then m.current = i.ToStr()
            end if
            y = y + h + 4
            ' Auto stands apart from the rungs, as a rule's row from the next.
            if o.label = "Auto" or o.rule = true
                uiRect(m.rows, 22, y + 2, w - 44, 1, uiColor("rule"))
                y = y + 8
            end if
            if o.under <> invalid
                uiLabel(m.rows, o.under, 24, false, "dim", 30, y + 4)
                y = y + 44
            end if
        end if
        m.built = i + 1
    end while
    m.y = y
end sub

' Swatches, from y: a grid of discs four to a row, the checked one ticked,
' each with its own ring. Answers the y under it.
function swatches(options as object, y as integer) as integer
    size = 104
    gap = 48
    ids = []
    for i = 0 to options.Count() - 1
        o = options[i]
        id = i.ToStr()
        g = m.rows.CreateChild("Group")
        g.translation = [40 + (i mod 4) * (size + gap), y + 10 + (i \ 4) * (size + gap)]
        g.focusable = true
        uiImage(g, "disc.png", 0, 0, size, size, o.swatch)
        if o.checked then uiImage(g, "lucide-check.png", (size - 52) \ 2, (size - 52) \ 2, 52, 52, uiColor("text"))
        ring = uiImage(g, "disc-ring.png", -10, -10, size + 20, size + 20, uiColor("accent"))
        ring.visible = false
        m.controls[id] = g
        m.rings[id] = ring
        ids.Push(id)
        if m.current = invalid or (o.checked and m.top.start < 0) or i = m.top.start then m.current = id
    end for
    m.layout = focusRows(ids, 4)
    return y + 10 + m.layout.Count() * (size + gap) - gap + 20
end function

' Scrolls the rows so the focused one, with its ring, is inside the panel.
sub reveal()
    if m.current = invalid then return
    y = m.controls[m.current].translation[1]
    top = -m.rows.translation[1]
    if y - 12 < top then top = y - 12
    if y + 88 > top + m.height then top = y + 88 - m.height
    m.rows.translation = [0, -top]
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "OK" and m.current <> invalid
        m.top.chosen = m.current.ToInt()
    else if key = "back"
        m.top.cancelled = true
    else if key <> "options"
        moved = uiArrow(key)
        grow()
        reveal()
        if m.current <> invalid then m.top.focused = m.current.ToInt()
        ' Sideways, left and right that move nowhere, as a list's always do,
        ' are the parent's.
        if not moved and m.top.sideways and (key = "left" or key = "right") then return false
    end if
    ' The menu is modal: no key but options reaches the player beneath it.
    return key <> "options"
end function
