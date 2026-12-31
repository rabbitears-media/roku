' params.item is the season; it opens with focus on the episode in
' progress, else the next one to watch.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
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

sub draw()
    season = m.d.item
    m.episodes = m.d.episodes[season.id.ToStr()]
    ' The left column, 560 wide from the margin, holds the poster, the header,
    ' the facts and the buttons, all centered on its middle; the episodes fill the right.
    cx = uiMargin() + 280
    uiArt(m.top, season, "poster", cx - 120, uiMargin(), 240, 360)
    firstEpisode = invalid
    if m.episodes.Count() > 0 then firstEpisode = m.episodes[0]
    y = headerDraw(headerSpec(season, m.d.show, invalid, firstEpisode), uiMargin(), 480, 48, 560, true) + 12
    facts = m.top.CreateChild("Group")
    uiFacts(facts, [{ text: formatDetailLine(season, "", invalid, m.episodes.Count()) }], 0, 0, true)
    facts.translation = [cx - Int(facts.boundingRect().width / 2), y]
    target = controlsPlayTarget(m.episodes, m.d.states)
    m.focus = -1
    if target <> invalid then m.focus = target.index
    ids = []
    for each e in m.episodes
        ids.Push(e.id)
    end for
    m.watchStep = libraryChildrenStep(librarySeasonProgress(m.d.progress, season.id), ids, m.d.states)
    m.allWatched = m.watchStep = 100
    m.layout = controlsPlayRows(m.focus >= 0, libraryShuffles(m.episodes))
    m.leftHome = m.layout[0][0]
    row = []
    by = y + 56
    if m.focus >= 0
        m.controls.play = uiButton(m.top, "play", target.label, "p", 0, 0, true, "lucide-play-filled.png")
        uiButtonsCentered([m.controls.play], cx, by, 20)
        span = uiLabel(m.top, target.span, 26, false, "sub", uiMargin(), by + 72, 560)
        span.horizAlign = "center"
        span.maxLines = 1
        by = by + 124
    end if
    if libraryShuffles(m.episodes)
        m.controls.shuffle = uiButton(m.top, "shuffle", "", "s", 0, 0, true, "lucide-shuffle.png")
        row.Push(m.controls.shuffle)
    end if
    m.favorite = m.d.favorite
    row.Push(watchedControl(m.top, m.watchStep, true))
    row.Push(favoriteControl(m.top, true))
    m.controls.more = uiButton(m.top, "more", "", "s", 0, 0, true, "lucide-ellipsis.png")
    row.Push(m.controls.more)
    uiButtonsCentered(row, cx, by, 20)
    overview = overviewOf(season)
    if overview = "" then overview = overviewOf(m.d.show)
    oy = by + 88
    l = uiLabel(m.top, overview, 26, false, "sub", uiMargin(), oy, 560)
    l.maxLines = 1
    if (1040 - oy) \ 32 > 1 then l.maxLines = (1040 - oy) \ 32
    list = m.top.CreateChild("MarkupList")
    list.itemComponentName = "EpisodeItem"
    uiGridLayout(list, 712, uiMargin(), 1080, 163, 0, 12)
    list.numRows = 5
    list.vertFocusAnimationStyle = "floatingFocus"
    list.drawFocusFeedback = false
    content = CreateObject("roSGNode", "ContentNode")
    for each e in m.episodes
        c = content.CreateChild("ContentNode")
        state = m.d.states[e.id.ToStr()]
        runtime = runtimeOf(e)
        left = ""
        if libraryInProgress(state) then left = formatLeft(runtime, state.positionMs)
        number = ""
        if e.episodeNumber <> invalid then number = e.episodeNumber.ToStr() + ". "
        c.title = number + itemTitle(e)
        c.shortDescriptionLine1 = formatEpisodeIn(e, left)
        c.description = overviewOf(e)
        c.hdPosterUrl = uiArtUrl(e, "poster")
        c.addFields({ itemId: e.id, watchStep: libraryStateStep(state) })
        done = libraryResumeFraction({ item: e, state: state, video: false })
        if done <> invalid then c.addFields({ progress: done })
    end for
    list.content = content
    if m.focus > 0 then list.jumpToItem = m.focus
    list.observeFieldScoped("itemSelected", "onPick")
    m.controls.list = list
    m.layout.Push(["list"])
    headerLayout()
    m.current = "list"
end sub

sub onPick(event as object)
    m.top.navigate = { to: "details", item: m.episodes[event.getData()] }
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.d = invalid then return false
    key = uiPlayKey(key)
    if itemMenuKey(key) then return true
    if (key = "options" or key = "play") and m.current = "list" and m.episodes.Count() > 0
        t = itemMenuTitle(m.episodes[m.controls.list.itemFocused], m.d.states, {})
        if key = "play" then return itemMenuPlay(t)
        t.show = invalid
        t.season = invalid
        itemMenuFor(t, m.d.show)
        itemMenu(t)
        return true
    end if
    if key = "OK" and Left(m.current, 2) = "eb"
        m.top.navigate = headerTarget(m.eyebrow[m.current.Mid(2).ToInt()].ref, m.d.show, invalid)
        return true
    end if
    if key = "OK" and m.current = "more"
        t = itemMenuSeason(m.d.item, m.episodes, m.d.states)
        t.top = false
        t.together = true
        t.show = { id: m.d.show.id, kind: enumKinds().show }
        t.season = invalid
        itemMenuFor(t, m.d.show)
        itemMenu(t)
        return true
    end if
    if key = "OK" and m.current = "play"
        play(m.episodes[m.focus])
        return true
    end if
    if key = "OK" and m.current = "shuffle"
        shuffle(m.episodes, m.d.show)
        return true
    end if
    if key = "OK" and m.current = "watched"
        markAll(m.d.item, not m.allWatched)
        return true
    end if
    if key = "OK" and m.current = "favorite"
        favoriteToggle(enumKinds().season, m.d.item.id)
        return true
    end if
    ' The buttons stand left of the episodes: Right from the column's end reaches them, and Left returns.
    if key = "right" and m.current <> "list"
        if not uiArrow(key) then uiFocus("list")
        return true
    end if
    if key = "left" and m.current = "list"
        uiFocus(m.leftHome)
        return true
    end if
    return uiArrow(key)
end function
