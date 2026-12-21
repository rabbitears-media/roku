' Playing and moving a profile's place in a playlist of movies, tv or
' YouTube, or in a collection. c is { kind, id, name, progress }: kind
' "playlist" or "collection", progress the server's progress or invalid.

' Plays c from its place, or from its first row with restart, which begins a
' new run. Reads its rows and its place whole first, so a tile that has
' neither plays from where the profile is.
sub containerPlay(c as object, restart as boolean)
    m.container = c
    m.containerRestart = restart
    netLoad("container", { kind: c.kind, id: c.id, profileId: m.global.profileId, music: false }, "onContainerRows")
end sub

sub onContainerRows(event as object)
    r = event.getData()
    if not r.ok
        menuNotice("Couldn't play", r.message)
        return
    end if
    c = m.container
    c.progress = r.data.progress
    place = controlsContainerPlay(c.progress, r.data.rows)
    if place = invalid then return
    index = place.index
    if m.containerRestart then index = 0
    if c.kind = enumKinds().playlist
        route = controlsPlaylistRoute(c, r.data.rows, index)
    else
        route = controlsCollectionRoute(c, r.data.rows, index, r.data.states)
    end if
    if route = invalid then return
    if not m.containerRestart
        m.top.navigate = route
        return
    end if
    m.containerRoute = route
    containerMove(c, controlsProgressBody(0, route.item.id, true, false))
end sub

sub containerMove(c as object, body as object)
    op = "putCollectionProgress"
    params = { profileId: m.global.profileId, collectionId: c.id }
    if c.kind = enumKinds().playlist
        op = "putPlaylistProgress"
        params = { profileId: m.global.profileId, playlistId: c.id }
    end if
    netCall(op, params, {}, body, "onContainerMoved")
end sub

' Start over plays on from the first row once the server has begun the run.
sub onContainerMoved(event as object)
    r = event.getData()
    route = m.containerRoute
    m.containerRoute = invalid
    if not r.ok
        menuNotice("Couldn't move", r.message)
        return
    end if
    m.global.stateVersion = m.global.stateVersion + 1
    if route <> invalid then m.top.navigate = route
end sub

' One of More's progress rows: start, skip or clear.
sub containerProgress(c as object, action as string)
    if action = "start"
        containerPlay(c, true)
    else if action = "skip"
        p = c.progress
        containerMove(c, controlsProgressBody(p.index, p.itemId, false, true))
    else if action = "clear"
        op = "deleteCollectionProgress"
        params = { profileId: m.global.profileId, collectionId: c.id }
        if c.kind = enumKinds().playlist
            op = "deletePlaylistProgress"
            params = { profileId: m.global.profileId, playlistId: c.id }
        end if
        netCall(op, params, {}, invalid, "onContainerMoved")
    end if
end sub

' Lays out a container's control row from x, y: the Play button, the span of
' what it plays, one line cut to spanWidth and answered so that it can change,
' then the rest of the buttons.
function containerRow(parent as object, buttons as object, span as string, x as integer, y as integer, gap as integer, spanWidth as integer) as object
    nodes = [buttons[0]]
    l = uiLabel(parent, span, 26, false, "sub", 0, 0)
    l.width = spanWidth
    l.height = buttons[0].boundingRect().height
    l.vertAlign = "center"
    l.maxLines = 1
    nodes.Push(l)
    for i = 1 to buttons.Count() - 1
        nodes.Push(buttons[i])
    end for
    uiRow(nodes, x, y, gap)
    return l
end function
