' params.occasion is an ActiveOccasion. Its titles are read in the server's
' order, kept as they arrive, and OK on one opens its details. Its wash sits
' behind everything.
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
    o = m.top.params.occasion
    wash(libraryWash(o.colors, o.wash))
    netLoad("list", { op: "listItems", params: {}, query: { occasionId: o.id }, statesFor: m.global.profileId, progressFor: m.global.profileId }, "onTitles")
end sub

' Static, and drawn first so every control sits over it.
sub wash(glows as object)
    for each g in glows
        spot = uiImage(m.top, g.image, g.x - g.radius, g.y - g.radius, 2 * g.radius, 2 * g.radius, g.color)
        spot.opacity = g.opacity
    end for
end sub

sub onTitles(event as object)
    r = event.getData()
    if not r.ok
        uiLoadFailed(m.top, r)
        return
    end if
    o = m.top.params.occasion
    m.titles = r.data
    m.states = r.states
    m.progress = r.progress
    title = uiLabel(m.top, o.name, 60, true, "text", uiMargin(), uiMargin(), 560)
    title.maxLines = 2
    if m.titles.Count() = 0
        uiLabel(m.top, "Nothing in this occasion yet.", 28, false, "dim", 704, 196)
        return
    end if
    list = m.top.CreateChild("MarkupList")
    list.itemComponentName = "EntryItem"
    uiGridLayout(list, 704, 196, 1128, 96, 0, 6)
    list.numRows = 8
    list.vertFocusAnimationStyle = "floatingFocus"
    list.drawFocusFeedback = false
    list.observeFieldScoped("itemSelected", "onTitle")
    m.controls.titles = list
    m.layout = [["titles"]]
    root = CreateObject("roSGNode", "ContentNode")
    addRows(root, m.titles)
    list.content = root
    batchStart(list, r.rest)
    m.current = "titles"
    if m.top.isInFocusChain() then uiFocus(m.current)
end sub

sub batchRows(rows as object)
    m.titles.Append(rows)
    addRows(m.controls.titles.content, rows)
end sub

sub addRows(root as object, titles as object)
    for each item in titles
        n = root.CreateChild("ContentNode")
        n.title = itemTitle(item)
        n.shortDescriptionLine1 = libraryCaption(item, m.progress)
        n.hdPosterUrl = uiArtUrl(item, "poster")
        n.addFields({ itemId: item.id, rowWidth: 1128, glyph: item.kind })
        done = libraryResumeFraction({ item: item, state: m.states[item.id.ToStr()], video: false })
        if done <> invalid then n.addFields({ progress: done })
    end for
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.controls.titles = invalid then return false
    if itemMenuKey(key) then return true
    if (key = "options" or key = "play") and m.current = "titles"
        t = itemMenuTitle(m.titles[m.controls.titles.itemFocused], m.states, m.progress)
        if key = "play" then return itemMenuPlay(t)
        itemMenu(t)
        return true
    end if
    return false
end function

sub onTitle(event as object)
    m.top.navigate = { to: "details", item: m.titles[event.getData()] }
end sub

' Resume bars follow the profile's state, as after playback; a view the
' router dropped stops listening.
sub onStateVersion()
    if uiDropped(m.global, "stateVersion") then return
    if m.controls.titles <> invalid
        netLoad("decor", { profileId: m.global.profileId }, "onDecor")
    end if
end sub

' The rows drawn again with the states read, keeping the one in focus.
sub onDecor(event as object)
    r = event.getData()
    if not r.ok then return
    m.states = r.data.states
    m.progress = r.data.progress
    list = m.controls.titles
    at = list.itemFocused
    root = CreateObject("roSGNode", "ContentNode")
    addRows(root, m.titles)
    list.content = root
    if at > 0 then list.jumpToItem = at
end sub

' Only a change to a title of the occasion reads the states again.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") or m.controls.titles = invalid then return
    if liveTouches(event.getData(), liveIds([m.titles])) then netLoad("decor", { profileId: m.global.profileId }, "onDecor")
end sub
