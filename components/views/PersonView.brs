' params.person is a Person, or a cast member as { id, name }. Its titles
' are the server's items crediting them, and OK on one opens its details.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.global.observeFieldScoped("stateVersion", "onStateVersion")
    m.global.observeFieldScoped("watch", "onWatch")
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("watch")
    return invalid
end function

sub load()
    p = m.top.params.person
    uiRound(m.top, p.id, uiMargin(), uiMargin(), 160, "person", uiPersonArtUrl(p), formatPersonColor(p.id))
    name = uiLabel(m.top, p.name, 64, true, "text", 296, 110, 1528)
    name.maxLines = 2
    m.below = 110 + Int(name.boundingRect().height) + 20
    m.note = uiLabel(m.top, "", 30, false, "dim", 296, m.below)
    netLoad("list", { op: "listItems", params: {}, query: { personId: p.id }, statesFor: m.global.profileId, progressFor: m.global.profileId }, "onItems")
end sub

sub onItems(event as object)
    r = event.getData()
    if not r.ok
        m.note.text = uiLoadFailedText(r)
        return
    end if
    m.items = r.data
    m.progress = r.progress
    m.states = r.states
    if m.items.Count() = 0
        m.note.text = formatCountOf(0, "title")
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
    grid.content = CreateObject("roSGNode", "ContentNode")
    batchStart(grid, r.rest)
    addTiles(m.items)
    m.current = "grid"
    if m.top.isInFocusChain() then uiFocus(m.current)
end sub

sub batchRows(rows as object)
    m.items.Append(rows)
    addTiles(rows)
end sub

sub addTiles(items as object)
    m.note.text = formatCountOf(m.items.Count(), "title", batchMore())
    root = m.controls.grid.content
    for each item in items
        c = root.CreateChild("ContentNode")
        c.title = itemTitle(item)
        c.shortDescriptionLine1 = libraryCaption(item, m.progress)
        c.hdPosterUrl = uiArtUrl(item, "poster")
        c.addFields({ itemId: item.id, artWidth: m.width, artHeight: Int(m.width * 1.5), watchStatus: libraryStatus(item, m.states, m.progress), glyph: item.kind })
        done = libraryResumeFraction({ item: item, state: m.states[item.id.ToStr()], video: false })
        if done <> invalid then c.addFields({ progress: done })
    end for
end sub

sub onPick(event as object)
    m.top.navigate = { to: "details", item: m.items[event.getData()] }
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.controls.grid = invalid then return false
    if itemMenuKey(key) then return true
    if (key = "options" or key = "play") and m.current = "grid" and m.items.Count() > 0
        t = itemMenuTitle(m.items[m.controls.grid.itemFocused], m.states, m.progress)
        if key = "play" then return itemMenuPlay(t)
        itemMenu(t)
        return true
    end if
    return false
end function

' Resume bars follow the profile's state, as after playback; a view the
' router dropped stops listening.
sub onStateVersion()
    if uiDropped(m.global, "stateVersion") then return
    if m.controls.grid <> invalid
        netLoad("decor", { profileId: m.global.profileId }, "onDecor")
    end if
end sub

' The rows drawn again with the states read, keeping the one in focus.
sub onDecor(event as object)
    r = event.getData()
    if not r.ok then return
    m.states = r.data.states
    m.progress = r.data.progress
    list = m.controls.grid
    at = list.itemFocused
    root = CreateObject("roSGNode", "ContentNode")
    list.content = root
    addTiles(m.items)
    list.content = root
    if at > 0 then list.jumpToItem = at
end sub

' Only a change to a title of the person reads the states again.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") or m.controls.grid = invalid then return
    if liveTouches(event.getData(), liveIds([m.items])) then netLoad("decor", { profileId: m.global.profileId }, "onDecor")
end sub
