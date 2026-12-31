' params.item is the movie, show or episode; everything else is loaded.
sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("libraryVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.top.observeField("visible", "owedShown")
    m.audioTrackId = invalid
    m.editionId = invalid
    m.shelfProgress = {}
    m.shelfFor = invalid
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("libraryVersion")
    m.global.unobserveFieldScoped("watch")
    m.global.unobserveFieldScoped("live")
    netDropAll()
    return invalid
end function

' Leaves this TV's Watch together when the router drops or covers the view.
function leaveTogether() as dynamic
    return togetherHeld()
end function

sub draw()
    item = m.d.item
    m.file = m.d.file
    m.people = {}
    m.edition = invalid
    m.favorite = m.d.favorite
    if item.kind <> enumKinds().show then togetherStart(m.top.params.item)
    if item.kind = enumKinds().episode
        drawEpisode(item)
    else if item.kind = enumKinds().show
        drawShow(item)
    else
        drawMovie(item)
    end if
    lift(m.liftFor)
    shelfMarks()
end sub

' Short, under Watch together's lobby or second line, leaves out Genres,
' Subtitles and Written by, and rows that would pass bottom.
function facts(rows as object, x as integer, y as integer, bottom as integer, short as boolean) as integer
    for each r in rows
        menu = libraryFactMenu(r[0], m.audio.Count())
        h = 46
        if menu then h = 64
        if short and y + h > bottom then exit for
        if short and (r[0] = "Subtitles" or r[0] = "Written by") then r[1] = ""
        if r[1] <> ""
            uiLabel(m.top, r[0], 26, false, "dim", x, y)
            if menu
                id = LCase(r[0])
                sel = uiPanel(m.top, id, 12, x + 220, y - 12, 0, 56, "glass")
                l = uiLabel(sel, r[1], 26, false, "text", 20, 0)
                l.height = 56
                l.vertAlign = "center"
                w = l.boundingRect().width + 76
                sel.GetChild(0).width = w
                m.rings[id].width = w + 20
                uiImage(sel, "lucide-chevron-down.png", w - 40, 17, 22, 22, uiColor("text"))
                y = y + 64
            else
                l = uiLabel(m.top, r[1], 26, false, "text", x + 220, y)
                if r[2] <> invalid
                    vx = x + 220 + l.boundingRect().width + 14
                    v = uiLabel(m.top, r[2], 26, true, r[3], vx, y)
                    uiLabel(m.top, " on this device", 26, false, "text", vx + v.boundingRect().width, y)
                end if
                y = y + 46
            end if
        end if
    end for
    return y
end function

function genreNames(item as object) as string
    names = []
    if item.genres <> invalid
        for each g in item.genres
            names.Push(g.name)
        end for
    end if
    return names.Join(", ")
end function

' The audio track that plays: the viewer's pick, else the profile's
' language as the server picks it.
function audioPlaying() as dynamic
    return playerAudioPlaying(m.audio, m.audioTrackId, profileLanguage(profileActive(m.global.me, m.global.profileId).audioLanguage))
end function

' Audio tracks of the file, Subtitles listed by language, and the video
' line with this device's verdict.
function mediaRows() as object
    m.audio = libraryAudioTracks(m.file)
    playing = invalid
    if m.file <> invalid then playing = audioPlaying()
    return qualityMediaRows(m.file, playing, m.d.playability)
end function

' A row of people under label, each a PersonItem showing field, which
' holds the character or the jobs; answers how far down the next row
' starts, 0 when there is no row. below: the page rises to show it, so it
' may start past the screen. The row scrolls through every person, and
' each opens their page.
function peopleRow(label as string, people as object, field as string, prefix as string, y as integer, below = false as boolean) as integer
    if people.Count() = 0 or (y > 980 and not below) then return 0
    m.people[prefix] = people
    uiLabel(m.top, label, 30, true, "text", uiMargin(), y)
    rows = m.top.CreateChild("RowList")
    rows.id = prefix
    rows.itemComponentName = "PersonItem"
    rows.numRows = 1
    rows.itemSize = [1824, 214]
    rows.rowItemSize = uiRowSizes([[182, 214]])
    uiRowsAt(rows, uiMargin(), y + 56)
    rows.showRowLabel = [false]
    rows.rowFocusAnimationStyle = "floatingFocus"
    rows.drawFocusFeedback = false
    rows.content = peopleContent(people, field)
    rows.observeFieldScoped("rowItemSelected", "onPerson")
    m.controls[prefix] = rows
    m.layout.Push([prefix])
    return 290
end function

function peopleContent(people as object, field as string) as object
    content = CreateObject("roSGNode", "ContentNode")
    row = content.CreateChild("ContentNode")
    for each c in people
        p = row.CreateChild("ContentNode")
        p.title = c.name
        if c[field] <> invalid then p.shortDescriptionLine1 = c[field]
        p.hdPosterUrl = uiPersonArtUrl(c)
        p.addFields({ itemId: c.personId, tint: formatPersonColor(c.personId) })
    end for
    return content
end function

sub onPerson(event as object)
    c = m.people[event.getRoSGNode().id][event.getData()[1]]
    m.top.navigate = { to: "details", view: "PersonView", person: { id: c.personId, name: c.name } }
end sub

function overview(item as object, x as integer, y as integer, w as integer) as integer
    text = overviewOf(item)
    if text = "" then return y
    l = uiLabel(m.top, text, 28, false, "sub", x, y, w)
    l.maxLines = 3
    return y + l.boundingRect().height + 24
end function

sub drawMovie(item as object)
    shown = chooseEdition(item)
    art = uiArt(m.top, item, "poster", uiMargin(), uiMargin(), 400, 600)
    uiProgress(art, 0, 594, 400, libraryResumeFraction({ item: item, state: m.d.state, video: false }, shown))
    x = 552
    top = headerDraw(headerSpec(item, invalid, invalid), x, 90, 76, 1272) + 12
    parts = [{ text: formatDetailLine(item, genreNames(item), invalid, invalid) }]
    resumes = libraryResumes(m.d.state, shown)
    if resumes then parts.Push({ text: formatLeft(runtimeOf(item), m.d.state.positionMs), color: "accent" })
    factsLine(parts, x, top)
    top = headerFormatLine(formatFormatLine(m.file), x, top)
    label = "Play"
    if resumes then label = "Resume"
    m.controls.play = uiButton(m.top, "play", label, "p", 0, 0, false, "lucide-play-filled.png")
    row = [m.controls.play]
    m.layout = [["play"]]
    ' In a Watch together, Play plays for every member from where it stands.
    after = [watchedControl(m.top, libraryStateStep(m.d.state)), favoriteControl(m.top)]
    more = itemMenuPage(item, enumKinds().movie, resumes and not togetherMine(), item)
    more.dismiss = libraryInProgress(m.d.state)
    more.play = { to: "player", item: item }
    if m.edition <> invalid then more.editionId = m.edition.id
    extra = togetherRow(row, x, top + 64, 1100, after, more)
    y = overview(item, x, top + 180 + extra, 1100)
    rows = []
    if m.edition <> invalid then rows.Push(["Edition", libraryEditionLabel(m.edition)])
    rows.Append(mediaRows())
    y = facts(rows, x, y, top + 568, extra > 0)
    if m.controls.edition <> invalid then m.layout.Push(["edition"])
    if m.controls.audio <> invalid then m.layout.Push(["audio"])
    shelved = collectionsRow(item, x, y)
    y = y + shelved
    castY = top + 548
    if y + 24 > castY then castY = y + 24
    castY = castY + neighborCards(m.d.related, m.d.states, castY)
    related = relatedRows(castY)
    below = related > 0 or castY > top + 548
    cast = peopleRow("Cast", m.d.credits.cast, "character", "cast", castY + related, below)
    peopleRow("Crew", libraryCrewPeople(m.d.credits.crew), "job", "crew", castY + related + cast, true)
    headerLayout()
    if m.current = invalid then m.current = "play"
end sub

' Each of a movie's collections as a row of its other films' posters
' above the cast, titled with its name; nothing at all without them.
' Answers how far the cast moves down.
function relatedRows(y as integer) as integer
    m.related = []
    m.related.Append(libraryRelated(m.d.related))
    if m.d.occasions <> invalid then m.related.Append(m.d.occasions)
    for i = 0 to m.related.Count() - 1
        top = y + i * 400
        uiLabel(m.top, m.related[i].collection.name, 30, true, "text", uiMargin(), top)
        content = CreateObject("roSGNode", "ContentNode")
        row = content.CreateChild("ContentNode")
        for each item in m.related[i].items
            row.appendChild(shelfTile(item))
        end for
        id = "related" + i.ToStr()
        rows = m.top.CreateChild("RowList")
        rows.id = id
        rows.itemComponentName = "TileItem"
        rows.numRows = 1
        rows.itemSize = [1824, 320]
        rows.rowItemSize = uiRowSizes([[160, 320]])
        uiRowsAt(rows, uiMargin(), top + 56)
        rows.showRowLabel = [false]
        rows.rowFocusAnimationStyle = "floatingFocus"
        rows.drawFocusFeedback = false
        rows.content = content
        rows.observeFieldScoped("rowItemSelected", "onRelated")
        m.controls[id] = rows
        m.layout.Push([id])
    end for
    return m.related.Count() * 400
end function

function shelfTile(item as object) as object
    return titleTile(item, m.d.states, m.shelfProgress, 160, 240)
end function

' A shelf show's watch mark follows its progress, read once the page has
' drawn so the page does not wait on it; a read from an earlier draw is
' dropped, as the draw has its own.
sub shelfMarks()
    ' A redraw for a choice of track or edition keeps the read its answer has.
    if m.shelfFor <> invalid and m.answer <> "" and m.shelfFor = m.answer then return
    m.shelfFor = m.answer
    ids = []
    seen = {}
    if m.related <> invalid
        for each shelf in m.related
            for each item in shelf.items
                id = item.id.ToStr()
                if item.kind = enumKinds().show and not seen.DoesExist(id)
                    seen[id] = true
                    ids.Push(id)
                end if
            end for
        end for
    end if
    if ids.Count() = 0
        netDrop("onShelfMarks")
    else
        netDraw("decor", { profileId: m.global.profileId, items: [], shows: ids }, "onShelfMarks")
    end if
end sub

' Remakes, in place, the shelf tiles of the shows the read has progress
' for; a show it has none for, and a failed read, leave the tile as drawn.
sub onShelfMarks(event as object)
    r = event.getData()
    if not r.ok or m.related = invalid then return
    m.shelfProgress = r.data.progress
    for i = 0 to m.related.Count() - 1
        rows = m.controls["related" + i.ToStr()]
        if rows <> invalid
            row = rows.content.getChild(0)
            items = m.related[i].items
            for j = 0 to items.Count() - 1
                if items[j].kind = enumKinds().show and m.shelfProgress.DoesExist(items[j].id.ToStr()) then row.replaceChild(shelfTile(items[j]), j)
            end for
        end if
    end for
end sub

sub onRelated(event as object)
    shelf = m.related[event.getRoSGNode().id.Mid(7).ToInt()]
    m.top.navigate = { to: "details", item: shelf.items[event.getData()[1]] }
end sub

' A movie of several editions offers m.edition, the viewer's choice,
' preselected to the one holding the saved position, and describes its
' file. Joining or inside a Watch together offers none: it plays the
' default. Answers the edition shown, invalid for a movie of one.
function chooseEdition(item as object) as dynamic
    if item.editions = invalid or item.editions.Count() < 2 then return invalid
    if togetherStage(m.tg, m.global.profileId) = "none"
        if m.editionId = invalid then m.editionId = libraryPreselectedEdition(item.editions, m.d.state).id
        m.edition = libraryEdition(item.editions, m.editionId)
        shown = m.edition
    else
        shown = libraryEdition(item.editions, invalid)
    end if
    m.file = libraryEditionFile(m.d.files, shown)
    return shown
end function

' The movie's collections, each opening its own screen; answers how far
' the content below moves down.
function collectionsRow(item as object, x as integer, y as integer) as integer
    if item.collections = invalid or item.collections.Count() = 0 then return 0
    uiLabel(m.top, "Collections", 26, false, "dim", x, y + 16)
    row = []
    ids = []
    for i = 0 to item.collections.Count() - 1
        id = "col" + i.ToStr()
        icon = formatWatchMark(libraryCollectionStep(item.collections[i]))
        m.controls[id] = uiButton(m.top, id, item.collections[i].name, "s", 0, 0, true, icon)
        row.Push(m.controls[id])
        ids.Push(id)
    end for
    uiRow(row, x + 220, y, 16)
    m.layout.Push(ids)
    return 80
end function

sub drawShow(item as object)
    uiArt(m.top, item, "poster", uiMargin(), uiMargin(), 400, 600)
    x = 552
    top = headerDraw(headerSpec(item, invalid, invalid), x, 90, 76, 1272) + 12
    factsLine([{ text: formatDetailLine(item, genreNames(item), libraryRegularSeasons(m.d.seasons), invalid) }], x, top)
    all = []
    for each s in m.d.seasons
        all.Append(m.d.episodes[s.id.ToStr()])
    end for
    m.episodes = all
    ids = []
    for each e in all
        ids.Push(e.id)
    end for
    overall = libraryChildrenStep(m.d.progress, ids, m.d.states)
    m.allWatched = overall = 100
    target = controlsPlayTarget(all, m.d.states)
    m.playEpisode = invalid
    row = []
    span = ""
    if target <> invalid
        m.playEpisode = all[target.index]
        span = target.span
        m.controls.play = uiButton(m.top, "play", target.label, "p", 0, 0, false, "lucide-play-filled.png")
        row.Push(m.controls.play)
    end if
    buttons = controlsButtonIds(target <> invalid, libraryShuffles(all))
    if libraryShuffles(all)
        m.controls.shuffle = uiButton(m.top, "shuffle", "", "s", 0, 0, false, "lucide-shuffle.png")
        row.Push(m.controls.shuffle)
    end if
    row.Push(watchedControl(m.top, overall))
    row.Push(favoriteControl(m.top))
    m.controls.more = uiButton(m.top, "more", "", "s", 0, 0, false, "lucide-ellipsis.png")
    row.Push(m.controls.more)
    if target <> invalid then containerRow(m.top, row, span, x, top + 64, 24, 400) else uiRow(row, x, top + 64, 24)
    y = overview(item, x, top + 180, 1100)
    uiLabel(m.top, "Seasons", 30, true, "text", x, y)
    seasonRow = []
    sx = x
    for i = 0 to m.d.seasons.Count() - 1
        s = m.d.seasons[i]
        id = "s" + i.ToStr()
        g = uiPanel(m.top, id, 12, sx, y + 50, 170, 255)
        uiArt(g, s, "poster", 0, 0, 170, 255)
        ids = []
        for each e in m.d.episodes[s.id.ToStr()]
            ids.Push(e.id)
        end for
        uiWatchMark(g, libraryChildrenStep(librarySeasonProgress(m.d.progress, s.id), ids, m.d.states), 0, 0, 170)
        g.removeChild(m.rings[id])
        g.appendChild(m.rings[id])
        uiLabel(m.top, itemTitle(s), 26, true, "text", sx, y + 317).width = 170
        count = m.d.episodes[s.id.ToStr()].Count()
        first = invalid
        if count > 0 then first = m.d.episodes[s.id.ToStr()][0]
        uiLabel(m.top, formatSeason(s, count, first), 24, false, "dim", sx, y + 351, 170).maxLines = 1
        seasonRow.Push(id)
        sx = sx + 198
    end for
    m.layout = [buttons, seasonRow]
    related = relatedRows(y + 430)
    cast = peopleRow("Cast", m.d.credits.cast, "character", "cast", y + 430 + related, related > 0)
    peopleRow("Crew", libraryCrewPeople(m.d.credits.crew), "job", "crew", y + 430 + related + cast, true)
    headerLayout()
    m.current = m.layout[0][0]
end sub

sub drawEpisode(item as object)
    still = uiArt(m.top, item, "poster", uiMargin(), uiMargin(), 640, 360)
    state = m.d.state
    uiProgress(still, 0, 354, 640, libraryResumeFraction({ item: item, state: state, video: false }))
    x = 792
    top = headerDraw(headerSpec(item, m.d.show, m.d.season), x, 90, 68, 1032) + 12
    parts = [{ text: formatDetailLine(item, "", invalid, invalid) }]
    if libraryInProgress(state) then parts.Push({ text: formatLeft(runtimeOf(item), state.positionMs), color: "accent" })
    factsLine(parts, x, top)
    top = headerFormatLine(formatFormatLine(m.file), x, top)
    row = []
    m.layout = [[]]
    resumes = libraryInProgress(state) and not togetherMine()
    label = "Play"
    if resumes then label = "Resume"
    m.controls.play = uiButton(m.top, "play", label, "p", 0, 0, false, "lucide-play-filled.png")
    row = [m.controls.play]
    m.layout[0] = ["play"]
    after = [watchedControl(m.top, libraryStateStep(state)), favoriteControl(m.top)]
    more = itemMenuPage(item, enumKinds().episode, resumes, m.d.show)
    more.dismiss = libraryInProgress(state)
    more.show = { id: m.d.show.id, kind: enumKinds().show }
    more.season = { to: "details", item: m.d.season }
    more.play = { to: "player", item: item }
    extra = togetherRow(row, x, top + 66, 1000, after, more)
    y = overview(item, x, top + 176 + extra, 1000)
    rows = libraryGuestLines(m.d.credits.cast)
    rows.Append(mediaRows())
    y = facts(rows, x, y, top + 520, extra > 0)
    if m.controls.audio <> invalid then m.layout.Push(["audio"])
    upY = top + 536
    if y + 16 > upY then upY = y + 16
    upY = upY + neighborCards(m.d.related, m.d.states, upY)
    peopleRow("Crew", libraryCrewPeople(m.d.credits.crew), "job", "crew", upY, true)
    headerLayout()
    if m.current = invalid then m.current = "play"
end sub

sub onAudioChosen(event as object)
    m.audioTrackId = m.audio[event.getData()].id
    closeMenu()
    m.current = "audio"
    redraw()
end sub

' The tracks belong to the edition's file, so its audio choice goes.
sub onEditionChosen(event as object)
    m.editionId = m.d.item.editions[event.getData()].id
    m.audioTrackId = invalid
    closeMenu()
    m.current = "edition"
    redraw()
end sub

sub closeMenu()
    if m.menu = invalid then return
    m.top.removeChild(m.menu)
    m.menu = invalid
    uiFocus(m.current)
end sub

sub openAudio()
    m.menu = m.top.CreateChild("OptionMenu")
    m.menu.heading = "Audio"
    m.menu.options = libraryAudioOptions(m.audio, audioPlaying())
    m.menu.translation = [(uiScreenWidth() - 660) \ 2, 200]
    m.menu.observeFieldScoped("chosen", "onAudioChosen")
    m.menu.observeFieldScoped("cancelled", "closeMenu")
    m.menu.setFocus(true)
end sub

sub openEdition()
    options = []
    for each e in m.d.item.editions
        options.Push({ label: libraryEditionLabel(e), checked: e.id = m.editionId, disabled: false })
    end for
    m.menu = m.top.CreateChild("OptionMenu")
    m.menu.heading = "Edition"
    m.menu.options = options
    m.menu.translation = [(uiScreenWidth() - 660) \ 2, 200]
    m.menu.observeFieldScoped("chosen", "onEditionChosen")
    m.menu.observeFieldScoped("cancelled", "closeMenu")
    m.menu.setFocus(true)
end sub

sub onSelect(id as string)
    item = m.d.item
    if id = "play" and item.kind = enumKinds().show
        play(m.playEpisode)
    else if id = "shuffle"
        shuffle(m.episodes, item)
    else if id = "play"
        togetherPlay(invalid)
    else if id = "favorite"
        favoriteToggle(item.kind, item.id)
    else if id = "more" and item.kind = enumKinds().show
        t = itemMenuPage(item, enumKinds().show, false, item)
        t.together = true
        t.togetherItem = m.playEpisode
        itemMenu(t)
    else if togetherSelect(id)
        return
    else if id = "watched"
        if item.kind = enumKinds().show
            markAll(m.d.item, not m.allWatched)
        else
            markWatched(item, libraryStateStep(m.d.state) < 100)
        end if
    else if id = "audio"
        openAudio()
    else if id = "edition"
        openEdition()
    else if id = "previous" or id = "next"
        m.top.navigate = m.neighbors[id]
    else if Left(id, 2) = "eb"
        m.top.navigate = headerTarget(m.eyebrow[id.Mid(2).ToInt()].ref, m.d.show, m.d.season)
    else if Left(id, 3) = "col"
        m.top.navigate = { to: "details", view: "CollectionView", collection: item.collections[id.Mid(3).ToInt()] }
    else if Left(id, 1) = "s"
        m.top.navigate = { to: "details", item: m.d.seasons[id.Mid(1).ToInt()] }
    end if
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.d = invalid then return false
    key = uiPlayKey(key)
    if itemMenuKey(key) then return true
    ' A season's tile on its show, and a next or previous card, have menus.
    if (key = "options" or key = "play") and m.current <> invalid and m.d.item.kind = enumKinds().show and m.current <> "shuffle" and Left(m.current, 1) = "s"
        s = m.d.seasons[m.current.Mid(1).ToInt()]
        t = itemMenuSeason(s, m.d.episodes[s.id.ToStr()], m.d.states)
        if key = "play" then return itemMenuPlay(t)
        t.show = invalid
        itemMenuFor(t, m.d.item)
        itemMenu(t)
        return true
    end if
    if (key = "options" or key = "play") and m.current <> invalid and (m.current = "previous" or m.current = "next")
        t = itemMenuTitle(m.neighbors[m.current].item, m.d.states, {})
        if key = "play" then return itemMenuPlay(t)
        t.show = invalid
        if t.kind = enumKinds().episode then itemMenuFor(t, m.d.show)
        itemMenu(t)
        return true
    end if
    if (key = "options" or key = "play") and m.current <> invalid and Left(m.current, 7) = "related"
        at = m.controls[m.current].rowItemFocused[1]
        if at < 0 then return false
        m.shelfItem = m.related[m.current.Mid(7).ToInt()].items[at]
        m.shelfKey = key
        if m.shelfItem.kind = enumKinds().show
            netCall("getShowProgress", { profileId: m.global.profileId, showId: m.shelfItem.id }, {}, invalid, "onShelfShow")
            return true
        end if
        t = itemMenuTitle(m.shelfItem, m.d.states, {})
        if key = "play" then return itemMenuPlay(t)
        itemMenu(t)
        return true
    end if
    if key = "OK" and m.current <> invalid
        onSelect(m.current)
        return true
    end if
    moved = uiArrow(key)
    lift(m.current)
    return moved
end function

' A shelf show's menu or Play reads the show's progress as it opens; a read
' that fails leaves the mark out, as no mark is better than a wrong one.
sub onShelfShow(event as object)
    r = event.getData()
    progress = {}
    if r.ok then progress[m.shelfItem.id.ToStr()] = r.data
    t = itemMenuTitle(m.shelfItem, m.d.states, progress)
    if not r.ok then t.unwatched = invalid
    if m.shelfKey = "play" then itemMenuPlay(t) else itemMenu(t)
end sub
