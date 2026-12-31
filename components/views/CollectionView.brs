' params.collection is a Collection. Its movies are read in the server's
' release order, kept as they arrive. OK on one opens it; the remote's Play
' on one plays it inside the collection, which then keeps the profile's
' place. Play resumes that place, and Shuffle plays every movie in one
' random order, keeping none.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.controls = {}
    m.rings = {}
    m.layout = []
    m.progress = invalid
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("libraryVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.top.observeField("visible", "owedShown")
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("libraryVersion")
    m.global.unobserveFieldScoped("watch")
    netDropAll()
    return invalid
end function

sub load()
    netDraw("container", { kind: enumKinds().collection, id: m.top.params.collection.id, profileId: m.global.profileId, music: false }, "onContainer")
end sub

' A reload after the first draw updates the page in place, drawing it again
' only when its movies come or go, and one that fails leaves it as it is.
sub onContainer(event as object)
    r = event.getData()
    drawn = m.movies <> invalid
    if not r.ok
        if not drawn then uiLoadFailed(m.top, r)
        return
    end if
    m.movies = r.data.rows
    m.ids = liveIds([m.movies, m.top.params.collection])
    m.states = r.data.states
    m.progress = r.data.progress
    m.favorite = r.data.favorite
    m.holder = r.data.holder
    if not drawn or (m.controls.movies <> invalid) <> (m.movies.Count() > 0)
        draw()
    else if m.controls.movies <> invalid
        refresh()
    end if
end sub

sub draw()
    focused = m.top.isInFocusChain()
    uiClear(m.top)
    m.controls = {}
    m.rings = {}
    m.current = invalid
    c = m.top.params.collection
    uiArt(m.top, c, "poster", uiMargin(), uiMargin(), 360, 360, uiArtUrl(c, "poster"), "collection")
    title = uiLabel(m.top, c.name, 60, true, "text", uiMargin(), 476, 560)
    title.maxLines = 2
    y = 476 + Int(title.boundingRect().height) + 12
    uiFacts(m.top, [{ text: collectionCaption(c) }], uiMargin(), y)
    if c.overview <> invalid and c.overview <> ""
        text = uiLabel(m.top, c.overview, 26, false, "sub", uiMargin(), y + 70, 560)
        text.maxLines = 8
    end if
    if m.movies.Count() = 0
        uiLabel(m.top, "Nothing in this collection yet.", 28, false, "dim", 704, 196)
        ' The focused control is gone; the view keeps focus so Back still works.
        if focused then m.top.setFocus(true)
        return
    end if
    m.place = controlsContainerPlay(m.progress, m.movies)
    m.controls.play = uiButton(m.top, "play", controlsPlayLabel(m.place.resuming), "p", 0, 0, true, "lucide-play-filled.png")
    buttons = [m.controls.play]
    ids = ["play"]
    if libraryShuffles(m.movies)
        m.controls.shuffle = uiButton(m.top, "shuffle", "", "s", 0, 0, true, "lucide-shuffle.png")
        buttons.Push(m.controls.shuffle)
        ids.Push("shuffle")
    end if
    buttons.Push(watchedControl(m.top, controlsRowsStep(m.holder, m.movies, m.states), true))
    buttons.Push(favoriteControl(m.top, true))
    m.controls.more = uiButton(m.top, "more", "", "s", 0, 0, true, "lucide-ellipsis.png")
    buttons.Push(m.controls.more)
    ids.Append(["watched", "favorite", "more"])
    m.span = containerRow(m.top, buttons, m.place.span, 704, uiMargin(), 20, 380)
    list = m.top.CreateChild("MarkupList")
    list.itemComponentName = "EntryItem"
    uiGridLayout(list, 704, 196, 1128, 96, 0, 6)
    list.numRows = 8
    list.vertFocusAnimationStyle = "floatingFocus"
    list.drawFocusFeedback = false
    list.observeFieldScoped("itemSelected", "onMovie")
    m.controls.movies = list
    m.layout = [ids, ["movies"]]
    root = CreateObject("roSGNode", "ContentNode")
    addRows(root, m.movies)
    list.content = root
    m.current = "movies"
    if focused then uiFocus(m.current)
end sub

' What Play starts, and the rows and the watched mark as the place has them.
sub refresh()
    m.place = controlsContainerPlay(m.progress, m.movies)
    if m.place <> invalid and m.controls.play <> invalid
        m.controls.play.text = controlsPlayLabel(m.place.resuming)
        m.span.text = m.place.span
    end if
    watchedRefresh(controlsRowsStep(m.holder, m.movies, m.states))
    favoriteRefresh()
    list = m.controls.movies
    at = list.itemFocused
    root = CreateObject("roSGNode", "ContentNode")
    addRows(root, m.movies)
    list.content = root
    if at > 0 then list.jumpToItem = at
end sub

sub addRows(root as object, movies as object)
    for i = 0 to movies.Count() - 1
        item = movies[i]
        n = root.CreateChild("ContentNode")
        n.title = itemTitle(item)
        n.shortDescriptionLine1 = libraryCaption(item, {})
        n.hdPosterUrl = uiArtUrl(item, "poster")
        state = m.states[item.id.ToStr()]
        current = m.place <> invalid and m.place.resuming and m.place.index = i
        n.addFields({ itemId: item.id, rowWidth: 1128, glyph: "movie", watchStep: libraryStateStep(state), current: current })
        done = libraryResumeFraction({ item: item, state: state, video: false })
        if done <> invalid then n.addFields({ progress: done })
    end for
end sub

sub onMovie(event as object)
    m.top.navigate = { to: "details", item: m.movies[event.getData()] }
end sub

function container() as object
    c = m.top.params.collection
    return { kind: enumKinds().collection, id: c.id, name: c.name, progress: m.progress }
end function

' More's menu: the place, Watch together on the movie Play starts, Add to.
function moreTarget() as object
    togetherItem = invalid
    if m.place <> invalid then togetherItem = m.movies[m.place.index]
    return { item: m.top.params.collection, kind: enumKinds().collection, container: container(), progress: controlsProgressOpen(m.progress), together: true, togetherItem: togetherItem, addable: itemMenuAdds() }
end function

' A shuffle keeps no place: it plays the movies by id, not inside the collection.
sub shuffleAll()
    n = libraryQueueNext(libraryShuffle(m.movies, invalid, libraryDraw))
    if n = invalid then return
    n.to = "player"
    m.top.navigate = n
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.controls.movies = invalid then return false
    key = uiPlayKey(key)
    if itemMenuKey(key) then return true
    if (key = "options" or key = "play") and m.current = "movies"
        t = itemMenuTitle(m.movies[m.controls.movies.itemFocused], m.states, {})
        t.play = controlsCollectionRoute(container(), m.movies, m.controls.movies.itemFocused, m.states)
        if key = "play" then return itemMenuPlay(t)
        itemMenu(t)
        return true
    end if
    if key = "OK" and m.current = "play"
        containerPlay(container(), false)
        return true
    end if
    if key = "OK" and m.current = "shuffle"
        shuffleAll()
        return true
    end if
    if key = "OK" and m.current = "favorite"
        favoriteToggle(enumKinds().collection, m.top.params.collection.id)
        return true
    end if
    if key = "OK" and m.current = "watched"
        netLoad("markAll", { profileId: m.global.profileId, itemIds: [m.top.params.collection.id], watched: controlsRowsStep(m.holder, m.movies, m.states) < 100 }, "onMarked")
        return true
    end if
    if key = "OK" and m.current = "more"
        itemMenu(moreTarget())
        return true
    end if
    return uiArrow(key)
end function

' The place and the rows read again for whatever the view owes.
sub onOwed(_owed as object)
    if m.movies <> invalid then load()
end sub

' Only a change to a movie of the collection, or its own progress, reloads it.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") then return
    if m.movies <> invalid and liveTouches(event.getData(), m.ids) then owe("watch")
end sub
