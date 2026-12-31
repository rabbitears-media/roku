' params.person is a Person, or a cast member as { id, name }. Its titles
' are the server's items crediting them, and OK on one opens its details.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.top.observeField("visible", "owedShown")
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("watch")
    netDropAll()
    return invalid
end function

sub load()
    p = m.top.params.person
    uiRound(m.top, p.id, uiMargin(), uiMargin(), 160, "person", uiPersonArtUrl(p), formatPersonColor(p.id))
    name = uiLabel(m.top, p.name, 64, true, "text", 296, 110, 1528)
    name.maxLines = 2
    m.below = 110 + Int(name.boundingRect().height) + 20
    m.note = uiLabel(m.top, "", 30, false, "dim", 296, m.below)
    netDraw("list", { op: "listItems", params: {}, query: { personId: p.id }, statesFor: m.global.profileId, progressFor: m.global.profileId }, "onItems")
end sub

' A second answer, the server's after a kept one, draws the titles again,
' keeping the focus.
sub onItems(event as object)
    r = event.getData()
    focused = m.top.isInFocusChain()
    at = 0
    if m.controls.grid <> invalid
        at = m.controls.grid.itemFocused
        m.top.removeChild(m.controls.grid)
        m.controls.grid = invalid
    end if
    batchStop()
    m.titles = invalid
    if not r.ok
        m.note.text = uiLoadFailedText(r)
        ' The focused control is gone; the view keeps focus so Back still works.
        if focused then m.top.setFocus(true)
        return
    end if
    m.titles = r.data
    m.ids = liveIds([m.titles])
    m.progress = r.progress
    m.states = r.states
    m.note.text = formatCountOf(m.titles.Count(), "title", r.rest <> invalid)
    if m.titles.Count() = 0
        if focused then m.top.setFocus(true)
        return
    end if
    ' The library grid's seven posters across.
    m.width = (uiScreenWidth() - 2 * uiMargin() - 6 * 28) \ 7
    grid = m.top.CreateChild("MarkupGrid")
    grid.itemComponentName = "TileItem"
    grid.numColumns = 7
    grid.numRows = 2
    uiGridLayout(grid, uiMargin(), m.below + 120, m.width, Int(m.width * 1.5) + 80, 28, 36)
    ' Focus stays on the top row, whole on screen, with the next row peeking
    ' below; the last row too comes up to the top.
    grid.vertFocusAnimationStyle = "fixedFocus"
    grid.drawFocusFeedback = false
    grid.observeFieldScoped("itemSelected", "onPick")
    m.controls.grid = grid
    m.layout = [["grid"]]
    root = CreateObject("roSGNode", "ContentNode")
    addTiles(root, m.titles)
    grid.content = root
    batchStart(grid, r.rest)
    if at > 0 and at < m.titles.Count() then grid.jumpToItem = at
    m.current = "grid"
    if focused then uiFocus(m.current)
end sub

sub batchRows(rows as object)
    m.titles.Append(rows)
    liveCollect(rows, m.ids)
    m.note.text = formatCountOf(m.titles.Count(), "title", batchMore())
    addTiles(m.controls.grid.content, rows)
end sub

sub addTiles(root as object, items as object)
    for each item in items
        root.appendChild(tileOf(item))
    end for
end sub

function tileOf(item as object) as object
    c = CreateObject("roSGNode", "ContentNode")
    c.title = itemTitle(item)
    c.shortDescriptionLine1 = libraryCaption(item, m.progress)
    c.hdPosterUrl = uiArtUrl(item, "poster")
    c.addFields({ itemId: item.id, artWidth: m.width, artHeight: Int(m.width * 1.5), watchStep: libraryTileStep(item, m.states, m.progress), glyph: item.kind })
    done = libraryResumeFraction({ item: item, state: m.states[item.id.ToStr()], video: false })
    if done <> invalid then c.addFields({ progress: done })
    return c
end function

sub onPick(event as object)
    m.top.navigate = { to: "details", item: m.titles[event.getData()] }
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.controls.grid = invalid then return false
    if itemMenuKey(key) then return true
    if (key = "options" or key = "play") and m.current = "grid" and m.titles.Count() > 0
        t = itemMenuTitle(m.titles[m.controls.grid.itemFocused], m.states, m.progress)
        if key = "play" then return itemMenuPlay(t)
        itemMenu(t)
        return true
    end if
    return false
end function

' Resume bars follow the profile's state and the watch changes they show.
sub onOwed(owed as object)
    if m.controls.grid <> invalid then decorRead(owed)
end sub

' The tiles of the titles read replaced where they stand, or every tile
' drawn again with the states read, keeping the one in focus.
sub decorDrawn(read as dynamic)
    grid = m.controls.grid
    if read <> invalid
        for each i in read
            grid.content.replaceChild(tileOf(m.titles[i]), i)
        end for
        return
    end if
    at = grid.itemFocused
    root = CreateObject("roSGNode", "ContentNode")
    addTiles(root, m.titles)
    grid.content = root
    if at > 0 then grid.jumpToItem = at
end sub

' Only a change to a title of the person reads the states again.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") or m.controls.grid = invalid then return
    decorWatched(event.getData())
end sub
