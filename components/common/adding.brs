' Add to playlist and Add to station: the lists the profile may add to, as a
' menu over the view, and the entry added. t is the target of the menu that
' opened it; a playlist's carries addIds, the items it adds, and addRest,
' the "rest" load's args for entries it has not loaded yet.

sub addOpen(t as object, what as string)
    m.addTarget = t
    m.addWhat = what
    kind = controlsAddKind(t)
    if what = "playlist"
        netLoad("list", { op: "listPlaylists", params: { profileId: m.global.profileId }, query: { kind: kind } }, "onAddLists")
    else
        netLoad("list", { op: "listStations", params: {}, query: { kind: kind } }, "onAddLists")
    end if
end sub

sub onAddLists(event as object)
    ' Focus stays in the view while the lists load; gone, the viewer moved on.
    if not m.top.isInFocusChain()
        m.addTarget = invalid
        return
    end if
    r = event.getData()
    if not r.ok
        menuNotice("Couldn't load", r.message)
        return
    end if
    m.addChoices = controlsAddChoices(m.addWhat, controlsAddKind(m.addTarget), r.data)
    options = []
    for each c in m.addChoices
        options.Push({ label: c.name, checked: false, disabled: false })
    end for
    if m.addWhat = "playlist" then options.Push({ label: "New playlist", checked: false, disabled: false, more: true })
    if options.Count() = 0
        menuNotice("Add to station", "You have no station for this.")
        return
    end if
    m.addMenu = m.top.CreateChild("OptionMenu")
    m.addMenu.heading = "Add to " + m.addWhat
    m.addMenu.maxHeight = 880
    m.addMenu.options = options
    m.addMenu.translation = [(uiScreenWidth() - 660) \ 2, 100 - m.top.translation[1]]
    m.addMenu.observeFieldScoped("chosen", "onAddChosen")
    m.addMenu.observeFieldScoped("cancelled", "addClose")
    m.addMenu.setFocus(true)
end sub

sub addClose()
    if m.addMenu = invalid then return
    m.top.removeChild(m.addMenu)
    m.addMenu = invalid
    if m.current <> invalid then uiFocus(m.current)
end sub

sub onAddChosen(event as object)
    at = event.getData()
    addClose()
    if at >= m.addChoices.Count()
        uiKeyboard("New playlist", "", false, "onAddName")
        return
    end if
    addEntry(m.addChoices[at].playlistId, m.addChoices[at].name)
end sub

' A playlist made here holds what it was made for.
sub onAddName(event as object)
    d = m.top.getScene().dialog
    d.close = true
    name = d.text.Trim()
    if event.getData() <> 0 or name = "" then return
    m.addName = name
    netCall("createPlaylist", { profileId: m.global.profileId }, {}, { name: name, kind: controlsAddKind(m.addTarget) }, "onAddCreated")
end sub

sub onAddCreated(event as object)
    r = event.getData()
    if not r.ok
        menuNotice("Couldn't make the playlist", r.message)
        return
    end if
    netWrote(event)
    addEntry(r.data.id, m.addName)
end sub

' A playlist's items, addIds, go in one entry each, in calls of 2000.
sub addEntry(playlistId as string, name as string)
    m.addNamed = name
    m.addParams = { profileId: m.global.profileId, playlistId: playlistId }
    m.addIds = invalid
    if m.addTarget.addRest <> invalid
        netLoad("rest", m.addTarget.addRest, "onAddRest")
    else if m.addTarget.addIds <> invalid
        addBatch(m.addTarget.addIds, 0)
    else
        netCall("addPlaylistEntry", m.addParams, {}, controlsEntryBody(m.addTarget), "onAdded")
    end if
end sub

sub onAddRest(event as object)
    r = event.getData()
    if not r.ok
        menuNotice("Couldn't add", r.message)
        return
    end if
    ids = []
    ids.Append(m.addTarget.addIds)
    ids.Append(playlistAddIds(r.data, [], true))
    addBatch(ids, 0)
end sub

sub addBatch(ids as object, from as integer)
    m.addIds = ids
    m.addFrom = from + 2000
    netCall("addPlaylistEntries", m.addParams, {}, controlsEntriesBody(ids, from), "onAdded")
end sub

sub onAdded(event as object)
    r = event.getData()
    if not r.ok
        menuNotice("Couldn't add", r.message)
        return
    end if
    netWrote(event)
    if m.addIds <> invalid and m.addFrom < m.addIds.Count()
        addBatch(m.addIds, m.addFrom)
        return
    end if
    menuNotice("Added", "Added to " + m.addNamed + ".")
end sub

' A message over the view; OK closes it.
sub menuNotice(title as string, message as string)
    d = CreateObject("roSGNode", "StandardMessageDialog")
    d.title = title
    d.message = [message]
    d.buttons = ["OK"]
    d.observeFieldScoped("buttonSelected", "onMenuNoticeClosed")
    m.top.getScene().dialog = d
end sub

sub onMenuNoticeClosed()
    m.top.getScene().dialog.close = true
end sub
