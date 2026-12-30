' The browse screens' view-tab line: the view tabs, the count, and at the
' right Filter and Sort, with the menus they open. A view defines
' barTabs() as libraryBar gives it; barSorts() as [[value, name]], [] for
' none, and barSorted(), the value in force; barPicks() as [{ id, name }],
' the choices of its pick; and barSort(value) and barFiltered(), which
' apply a change. It keeps m.on, the set of filters on, m.pick, the pick's
' choice or invalid, m.note, m.items and m.bar.

function barOn() as boolean
    return m.on.Count() > 0 or m.pick <> invalid
end function

' A 56-tall button of the line, no wider than most: its key dim, then its
' value, cut short to fit, and a chevron.
function barButton(id as string, key as string, value as string, most as integer) as object
    g = uiPanel(m.bar, id, 14, 0, 0, 0, 56, "glass")
    k = uiLabel(g, key, 26, false, "dim", 24, 0)
    k.height = 56
    k.vertAlign = "center"
    x = 24 + k.boundingRect().width + 12
    v = uiLabel(g, value, 26, false, "text", x, 0)
    v.height = 56
    v.vertAlign = "center"
    w = v.boundingRect().width
    room = most - x - 52
    if room < 120 then room = 120
    if w > room
        w = room
        v.width = w
    end if
    uiImage(g, "lucide-chevron-down.png", x + w + 10, 17, 22, 22, uiColor("text"))
    w = x + w + 52
    g.GetChild(0).width = w
    m.rings[id].width = w + 2 * uiRingReach()
    return g
end function

' Rebuilt whole, so focus goes back to its control.
sub drawBar()
    focused = m.top.isInFocusChain() and m.menu = invalid
    uiClear(m.bar)
    bar = barTabs()
    m.layout = []
    texts = []
    row = []
    current = 0
    for each v in bar.views
        if v.id = bar.view then current = row.Count()
        texts.Push(v.text)
        row.Push(v.id)
    end for
    ' Each tab pads its label by 6 a side, and tabs are 40 apart.
    tabs = uiTabs(m.bar, texts, current, m.x + 6, 8, 52)
    for i = 0 to row.Count() - 1
        m.controls[row[i]] = tabs[i].node
        m.rings[row[i]] = tabs[i].ring
    end for
    last = tabs.Peek().node
    x = last.translation[0] + last.boundingRect().width + 40
    count = uiLabel(m.bar, m.note, 26, false, "dim", x, 0)
    count.height = 56
    count.vertAlign = "center"
    right = uiScreenWidth() - uiMargin()
    sorts = barSorts()
    if sorts.Count() > 0
        name = ""
        for each s in sorts
            if s[0] = barSorted() then name = s[1]
        end for
        g = barButton("sort", "Sort", name, 480)
        right = right - g.GetChild(0).width
        g.translation = [right, 0]
        right = right - 16
    end if
    if bar.filters.Count() > 0
        pick = invalid
        if m.pick <> invalid then pick = m.pick.name
        g = barButton("filter", "Filter", libraryFilterText(bar.filters, m.on, pick), right - x - count.boundingRect().width - 40)
        right = right - g.GetChild(0).width
        g.translation = [right, 0]
        row.Push("filter")
    end if
    if sorts.Count() > 0 then row.Push("sort")
    m.layout.Push(row)
    if m.items.Count() > 0 then m.layout.Push(["grid"])
    ' Focus on a control the line no longer has, as an empty grid, which
    ' draws no ring, or Filter on a view without one, goes to the view's tab.
    if m.items.Count() = 0 and m.current = "grid" then m.current = bar.view
    if m.current = "filter" and bar.filters.Count() = 0 then m.current = bar.view
    if m.current = "sort" and sorts.Count() = 0 then m.current = bar.view
    if focused then uiFocus(m.current)
end sub

' OK on Filter or Sort opens its menu; true when the key is taken.
function barKey(key as string) as boolean
    if key <> "OK" or (m.current <> "filter" and m.current <> "sort") then return false
    if m.current = "filter" then openFilter(0) else openSort()
    return true
end function

' Filter's menu: a check box for each filter, the For row for an adult's
' library and the pick's row, which open their choices, and Clear all while
' any is on. at is the row focused.
sub openFilter(at as integer)
    m.menuLevel = "filter"
    bar = barTabs()
    options = []
    for each f in bar.filters
        options.Push({ label: f.text, id: f.id, box: m.on.DoesExist(f.id), checked: false, disabled: false })
    end for
    hasPick = barPicks().Count() > 0
    if bar.audience or hasPick then options.Peek().rule = true
    if bar.audience
        name = "Anyone"
        for each a in libraryAudiences()
            if m.on.audience = a.id then name = a.text
        end for
        options.Push({ label: "For", id: "audience", verdict: name, tone: "dim", more: true, checked: false, disabled: false })
    end if
    if hasPick
        name = "Any " + bar.pick
        if m.pick <> invalid then name = m.pick.name
        options.Push({ label: barPickTitle(), id: "pick", verdict: name, tone: "dim", more: true, checked: false, disabled: false })
    end if
    if barOn()
        options.Peek().rule = true
        options.Push({ label: "Clear all", id: "clear", checked: false, disabled: false })
    end if
    barMenu("Filter", false, options, at)
end sub

' The row of the pick, after the filters and For.
function barPickRow() as integer
    bar = barTabs()
    if bar.audience then return bar.filters.Count() + 1
    return bar.filters.Count()
end function

' For's choices; Back returns to Filter's menu.
sub openAudiences()
    m.menuLevel = "audience"
    options = [{ label: "Anyone", audience: "", checked: not m.on.DoesExist("audience"), disabled: false }]
    for each a in libraryAudiences()
        options.Push({ label: a.text, audience: a.id, checked: m.on.audience = a.id, disabled: false })
    end for
    barMenu("For", true, options, -1)
end sub

function barPickTitle() as string
    pick = barTabs().pick
    return UCase(Left(pick, 1)) + Mid(pick, 2)
end function

' The pick's choices, after Any; Back returns to Filter's menu.
sub openPicks()
    m.menuLevel = "pick"
    options = [{ label: "Any " + barTabs().pick, checked: m.pick = invalid, disabled: false }]
    for each p in barPicks()
        options.Push({ label: p.name, pick: p, checked: m.pick <> invalid and m.pick.id = p.id, disabled: false })
    end for
    barMenu(barPickTitle(), true, options, -1)
end sub

sub openSort()
    m.menuLevel = "sort"
    barMenu("Sort by", false, librarySortOptions(barSorts(), barSorted(), barReversed()), -1)
end sub

' The menu under the focused button, its right edge on the button's; a
' menu already open shows the new rows in place.
sub barMenu(heading as string, back as boolean, options as object, start as integer)
    if m.menu = invalid
        at = m.controls[m.current]
        x = at.translation[0] + at.GetChild(0).width - 600
        if x < m.x then x = m.x
        m.menu = m.top.CreateChild("OptionMenu")
        m.menu.menuWidth = 600
        m.menu.maxHeight = 780 - at.translation[1]
        m.menu.translation = [x, 240 + at.translation[1]]
        m.menu.observeFieldScoped("chosen", "onBarChosen")
        m.menu.observeFieldScoped("cancelled", "onBarBack")
        m.filtersMoved = false
    end if
    m.options = options
    m.menu.heading = heading
    m.menu.back = back
    m.menu.start = start
    m.menu.options = options
    m.menu.setFocus(true)
end sub

' A filter toggles and the menu stays, so several go on in a row, applied
' together as it closes; a sort closes it.
sub onBarChosen(event as object)
    i = event.getData()
    o = m.options[i]
    if m.menuLevel = "sort"
        closeMenu()
        s = librarySortChoice(o, barSorted(), barReversed())
        barSort(s.sort, s.reversed)
        return
    end if
    if m.menuLevel = "audience"
        if o.audience = "" then m.on.Delete("audience") else m.on.audience = o.audience
        i = barTabs().filters.Count()
    else if m.menuLevel = "pick"
        m.pick = o.pick
        i = barPickRow()
    else if o.id = "audience"
        openAudiences()
        return
    else if o.id = "pick"
        openPicks()
        return
    else if o.id = "clear"
        m.on = {}
        m.pick = invalid
        i = 0
    else if m.on.DoesExist(o.id)
        m.on.Delete(o.id)
    else
        m.on[o.id] = true
    end if
    openFilter(i)
    m.filtersMoved = true
end sub

sub onBarBack()
    if m.menuLevel = "pick" then openFilter(barPickRow()) else if m.menuLevel = "audience" then openFilter(barTabs().filters.Count()) else closeMenu()
end sub

sub closeMenu()
    if m.menu = invalid then return
    m.top.removeChild(m.menu)
    m.menu = invalid
    uiFocus(m.current)
    if m.filtersMoved then barFiltered()
end sub
