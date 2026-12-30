' Shared by Details and Season: loading, the facts line, and the
' watched, play and shuffle actions.

sub load()
    netDraw("details", { itemId: m.top.params.item.id, profileId: m.global.profileId }, "onDetails")
end sub

sub onOwed(_owed as object)
    load()
end sub

' Only a change to a title the page shows reloads it.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") or m.d = invalid then return
    d = m.d
    if liveTouches(event.getData(), liveIds([d.item, d.show, d.season, d.seasons, d.episodes, d.next, d.related])) then owe("watch")
end sub

sub onDetails(event as object)
    r = event.getData()
    if not r.ok
        m.answer = invalid
        focused = m.top.isInFocusChain()
        uiClear(m.top)
        uiLoadFailed(m.top, r)
        ' The focused control is gone; the view keeps focus so Back still works.
        if focused then m.top.setFocus(true)
        return
    end if
    ' An answer like the one drawn leaves the page as it is; one FormatJson
    ' cannot write, "", is drawn.
    answer = FormatJson(r.data)
    if answer <> "" and answer = m.answer then return
    m.answer = answer
    m.d = r.data
    redraw()
end sub

' Draws m.d again, keeping focus on the same control while it exists, and
' each list's place over the one draw jumps to.
sub redraw()
    places = listPlaces()
    m.controls = {}
    m.rings = {}
    keep = m.current
    m.current = invalid
    ' Read before the redraw removes the focused control.
    focused = m.top.isInFocusChain()
    uiClear(m.top)
    draw()
    for each id in places
        listJump(m.controls[id], places[id])
    end for
    if keep <> invalid and m.controls[keep] <> invalid then m.current = keep
    if focused then uiFocus(m.current)
end sub

' The focused item of each MarkupList, [row, item] of each RowList, by id.
function listPlaces() as object
    places = {}
    if m.controls = invalid then return places
    for each id in m.controls
        c = m.controls[id]
        if c.hasField("rowItemFocused")
            places[id] = c.rowItemFocused
        else if c.hasField("itemFocused")
            places[id] = c.itemFocused
        end if
    end for
    return places
end function

sub listJump(list as dynamic, place as dynamic)
    if list = invalid or list.content = invalid then return
    if Type(place) = "roArray"
        if not list.hasField("jumpToRowItem") or place.Count() < 2 or place[0] < 0 or place[1] < 0 then return
        row = list.content.getChild(place[0])
        if row <> invalid and place[1] < row.getChildCount() then list.jumpToRowItem = place
    else if list.hasField("jumpToItem") and place >= 0 and place < list.content.getChildCount()
        list.jumpToItem = place
    end if
end sub

sub factsLine(parts as object, x as integer, y as integer)
    uiFacts(m.top, parts, x, y, true)
end sub

function runtimeOf(item as object) as dynamic
    if item.metadata = invalid then return invalid
    return item.metadata.runtimeMinutes
end function

function overviewOf(item as object) as string
    if item.metadata = invalid or item.metadata.overview = invalid then return ""
    return item.metadata.overview
end function

' Playing resumes from the watch state unless positionMs says otherwise.
sub play(item as object, positionMs = invalid as dynamic)
    n = { to: "player", item: item }
    if positionMs <> invalid then n.positionMs = positionMs
    if m.audioTrackId <> invalid then n.audioTrackId = m.audioTrackId
    m.top.navigate = n
end sub

' Plays items, the episodes of the show series or of one of its seasons,
' once each in random order.
sub shuffle(items as object, series as object)
    n = libraryQueueNext(libraryShuffle(items, series, libraryDraw))
    if n = invalid then return
    n.to = "player"
    m.top.navigate = n
end sub

sub markWatched(item as object, watched as boolean)
    netCall("putWatchState", { profileId: m.global.profileId, itemId: item.id }, {}, { watched: watched, positionMs: 0 }, "onMarked")
end sub

' A show or season stands for its episodes, so one id is one request however many there are.
sub markAll(parent as object, watched as boolean)
    netLoad("markAll", { profileId: m.global.profileId, itemIds: [parent.id], watched: watched }, "onMarked")
end sub
