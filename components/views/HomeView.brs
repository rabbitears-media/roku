sub init()
    m.top.observeField("focusedChild", "onFocus")
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("playlistVersion", "onVersion")
    m.global.observeFieldScoped("libraryVersion", "onVersion")
    m.global.observeFieldScoped("stationVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.global.observeFieldScoped("shownVersion", "onUncovered")
    m.top.observeField("visible", "onUncovered")
    m.controls = {}
    m.rings = {}
    m.layout = []
    ' The hero or the notice, drawn again with each answer; the rows below
    ' it stay, their content replaced.
    m.page = m.top.CreateChild("Group")
    m.rows = invalid
    m.drawn = ""
    load()
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("playlistVersion")
    m.global.unobserveFieldScoped("libraryVersion")
    m.global.unobserveFieldScoped("stationVersion")
    m.global.unobserveFieldScoped("watch")
    m.global.unobserveFieldScoped("shownVersion")
    netDropAll()
    return invalid
end function

' A change to a title Home shows reads it at once: the watch rows alone,
' unless a row outside them marks it too. One to any other title may start
' or end a watch row, so it reads under the once-a-minute rule.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") then return
    change = event.getData()
    if m.model = invalid
        watchedList(true)
        return
    end if
    watch = [m.model.hero]
    marks = []
    for each row in m.model.rows
        if row.tiles = "title" or row.tiles = "video" then marks.Push(row) else watch.Push(row)
    end for
    if liveTouches(change, liveIds(marks))
        owe("marks")
    else if liveTouches(change, liveIds(watch))
        owe("watch")
    else
        watchedList(true)
    end if
end sub

' Home reads once the rows libraryHomeKinds names for whatever it owes; for
' a station's next program only while a row shows stations.
sub onOwed(owed as object)
    if owed.Count() = 1 and owed.stationVersion = true and not showsStations() then return
    watchedNow()
    load(libraryHomeKinds(owed))
end sub

function showsStations() as boolean
    if m.model = invalid then return true
    for each group in m.model.rows
        if group.tiles = "station" then return true
    end for
    return false
end function

sub onWatchRead()
    load(libraryHomeKinds({ watch: true }))
end sub

sub onUncovered()
    if uiDropped(m.global, "shownVersion") then return
    owedShown()
    watchedShown()
end sub

' Reads Home's rows of kinds, or with kinds invalid every row, as it does
' until an answer is drawn; a read in flight, which this one drops, is read
' with it.
sub load(kinds = invalid as dynamic)
    if m.home = invalid then kinds = invalid
    if m.netTasks <> invalid and m.netTasks.DoesExist("onHome") then kinds = libraryHomeUnion(m.homeKinds, kinds)
    m.homeKinds = kinds
    query = { date: formatToday() }
    if kinds <> invalid then query.rows = kinds
    netCall("getHome", { profileId: m.global.profileId }, query, invalid, "onHome")
end sub

' One ContentNode per tile, as TileItem draws it.
function tile(item as object, title as string, caption as string, kind as string, w as integer, h as integer) as object
    c = CreateObject("roSGNode", "ContentNode")
    c.title = title
    c.shortDescriptionLine1 = caption
    c.hdPosterUrl = uiArtUrl(item, kind)
    glyph = ""
    if item.DoesExist("kind") then glyph = item.kind
    c.addFields({ itemId: item.id, artWidth: w, artHeight: h, watchStep: -1, glyph: glyph })
    return c
end function

'' One row of progress tiles. Also in progress keeps the show's name and its
' episode line, as the hero does; Next up (nextUp) follows the subline
' standard: the episode's own name, and the show after its length.
sub addProgressRow(rows as object, title as string, entries as object, progress as object, nextUp = false as boolean)
    row = rows.CreateChild("ContentNode")
    row.title = title
    today = formatToday()
    for each e in entries
        kind = "backdrop"
        if e.video
            name = e.item.title
            kind = "poster"
        else
            name = itemTitle(e.item)
            if e.show <> invalid and not nextUp then name = itemTitle(e.show)
            if e.item.kind = enumKinds().episode then kind = "poster"
        end if
        line = libraryProgressLine(e)
        if nextUp then line = libraryNextUpLine(e, progress, today)
        ' A container's tile says where in it the title is, in place of its show.
        if nextUp and controlsEntryLine(e) <> "" then line = controlsEntryLine(e)
        c = tile(e.item, name, line, kind, 400, 225)
        ' A tile that plays says so with an arrow over its art, unless it opens a video's details.
        if nextUp and not e.video then c.addFields({ plays: true })
        done = libraryResumeFraction(e)
        if done <> invalid then c.addFields({ progress: done })
        row.appendChild(c)
    end for
end sub

' One row of poster tiles: Recently added and each occasion. states, keyed
' by item id, holds the titles' watch states, and progress, keyed by show
' id, the shows'.
sub addTitleRow(rows as object, title as string, items as object, states as object, progress as object)
    row = rows.CreateChild("ContentNode")
    row.title = title
    for each t in items
        row.appendChild(titleTile(t, states, progress, 220, 330))
    end for
end sub

' The tile that ends a row showing part of a longer list, which it opens.
sub addSeeAllTile(row as object, w as integer, h as integer)
    c = row.CreateChild("ContentNode")
    c.title = ""
    c.shortDescriptionLine1 = ""
    c.hdPosterUrl = ""
    c.addFields({ itemId: "", artWidth: w, artHeight: h, watchStep: -1, glyph: "", more: true })
end sub

' Drawn again for an answer unlike the one drawn; focus returns to the
' control that had it.
sub onHome(event as object)
    r = event.getData()
    ' The launch's splash waits on this answer, drawn below before any frame shows it.
    m.global.homeLoaded = true
    ' A failed reload keeps the Home drawn; only a first load says why.
    if not r.ok and m.model <> invalid then return
    ' An answer of some rows takes their places in the one drawn.
    data = r.data
    if r.ok and m.homeKinds <> invalid then data = libraryHomePatched(m.home, r.data, m.homeKinds, profileActive(m.global.me, m.global.profileId).homeRows)
    ' "" for an answer FormatJson cannot write, which is drawn whatever it holds.
    drawn = ""
    if r.ok then drawn = FormatJson(data)
    if drawn <> "" and drawn = m.drawn then return
    m.drawn = drawn
    ' Read before the redraw removes the focused control.
    focused = m.top.isInFocusChain()
    ' A reload keeps the tile in focus while its row stays listed.
    was = invalid
    if m.rows <> invalid and m.rows.content <> invalid
        at = m.rows.rowItemFocused
        if at.Count() = 2 and at[0] >= 0 and at[1] >= 0 and at[0] < m.rows.content.getChildCount() then was = { title: m.rows.content.getChild(at[0]).title, index: at[1] }
    end if
    uiClear(m.page)
    m.controls = {}
    m.rings = {}
    m.layout = []
    if r.ok
        m.home = data
        m.model = libraryHome(data)
    end if
    notice = libraryHomeNotice(r, m.model)
    if notice <> ""
        uiLabel(m.page, notice, 30, false, "dim", uiMargin(), 200)
        if m.rows <> invalid then m.rows.visible = false
        if r.ok then m.current = invalid
        if focused then m.top.setFocus(true)
        return
    end if
    hero = m.model.hero
    top = 190
    if hero <> invalid
        m.heroItem = hero.item
        m.heroEditionId = hero.state.editionId
        artItem = hero.item
        if hero.video
            title = hero.item.title
            artKind = "poster"
        else
            title = itemTitle(hero.item)
            artKind = "backdrop"
        end if
        if hero.show <> invalid
            artItem = hero.show
            title = itemTitle(hero.show)
        end if
        uiArtPoster(m.page, uiScreenWidth(), 600, uiArtUrl(artItem, artKind))
        uiImage(m.page, "fade.png", 0, 0, uiScreenWidth(), 600)
        ' The fade turned over darkens the art's top, so the tab bar reads on it.
        scrim = uiImage(m.page, "fade.png", 0, 0, uiScreenWidth(), 260)
        scrim.scaleRotateCenter = [960, 130]
        scrim.rotation = 3.14159265
        uiLabel(m.page, "Continue watching", 24, true, "accent", uiMargin(), 190)
        uiLabel(m.page, title, 76, true, "text", uiMargin(), 220, 1500)
        uiLabel(m.page, libraryProgressLine(hero), 30, false, "sub", uiMargin(), 318)
        shift = 0
        inside = controlsEntryLine(hero)
        if inside <> ""
            uiLabel(m.page, inside, 28, false, "dim", uiMargin(), 362).width = 1500
            shift = 30
        end if
        uiProgress(m.page, uiMargin(), 372 + shift, 520, libraryResumeFraction(hero))
        m.controls.resume = uiButton(m.page, "resume", "Resume", "p", 0, 0, false, "lucide-play-filled.png")
        m.controls.details = uiButton(m.page, "details", "Details", "s", 0, 0)
        uiRow([m.controls.resume, m.controls.details], uiMargin(), 400 + shift, 24)
        m.layout = [["resume", "details"]]
        top = 540 + shift
    end if
    sizes = []
    heights = []
    for each group in m.model.rows
        fit = homeRowFit(group.tiles)
        sizes.Push(fit.size)
        heights.Push(fit.height)
    end for
    sigs = libraryHomeRowSigs(m.model)
    ' Rows alone are replaced when the same kinds of row stand where they did.
    stale = invalid
    if m.rows <> invalid and m.rows.visible and m.rows.content <> invalid and m.rows.content.getChildCount() = sigs.Count() then stale = libraryHomeStaleRows(m.rowSigs, sigs)
    m.rowSigs = sigs
    if m.rows = invalid
        m.rows = m.top.CreateChild("RowList")
        m.rows.itemComponentName = "TileItem"
        m.rows.numRows = 2
        m.rows.showRowLabel = [true]
        m.rows.rowLabelFont = uiFont(30, true)
        m.rows.rowLabelColor = uiColor("text")
        m.rows.rowFocusAnimationStyle = "floatingFocus"
        m.rows.drawFocusFeedback = false
        m.rows.observeFieldScoped("rowItemSelected", "onPick")
    end if
    m.rows.visible = true
    ' uiRowsAt adds the rings' room to itemSize.
    m.rows.itemSize = [1824, 410]
    m.rows.rowItemSize = uiRowSizes(sizes)
    m.rows.rowHeights = heights
    uiRowsAt(m.rows, uiMargin(), top, 18)
    if stale = invalid
        rows = CreateObject("roSGNode", "ContentNode")
        for each group in m.model.rows
            addHomeRow(rows, group)
        end for
        m.rows.content = rows
        if was <> invalid
            for i = 0 to rows.getChildCount() - 1
                if rows.getChild(i).title = was.title and was.index < rows.getChild(i).getChildCount() then m.rows.jumpToRowItem = [i, was.index]
            end for
        end if
    else
        for each i in stale
            row = homeRowNode(m.model.rows[i])
            m.rows.content.replaceChild(row, i)
            if was <> invalid and row.title = was.title and was.index < row.getChildCount() then m.rows.jumpToRowItem = [i, was.index]
        end for
    end if
    m.controls.rows = m.rows
    m.layout.Push(["rows"])
    if m.current = invalid or m.controls[m.current] = invalid then m.current = m.layout[0][0]
    if focused then uiFocus(m.current)
end sub

' One row's tiles appended to rows.
sub addHomeRow(rows as object, group as object)
    if group.tiles = "station"
        row = rows.CreateChild("ContentNode")
        row.title = group.title
        for each s in group.entries
            row.appendChild(stationTile(s, 400, 225, true))
        end for
    else if group.tiles = "video"
        row = rows.CreateChild("ContentNode")
        row.title = group.title
        today = formatToday()
        for each v in group.entries
            row.appendChild(videoTile(v, today, 400, 225, true))
        end for
    else if group.tiles = "title"
        addTitleRow(rows, group.title, group.entries, m.model.states, m.model.progress)
        if group.occasion <> invalid then addSeeAllTile(rows.getChild(rows.getChildCount() - 1), 220, 330)
    else
        addProgressRow(rows, group.title, group.entries, m.model.progress, group.tiles = "next")
    end if
end sub

function homeRowNode(group as object) as object
    holder = CreateObject("roSGNode", "ContentNode")
    addHomeRow(holder, group)
    row = holder.getChild(0)
    holder.removeChild(row)
    return row
end function

' A row's tile size and height.
function homeRowFit(tiles as string) as object
    if tiles = "station" then return { size: [400, 337], height: 412 }
    if tiles = "title" then return { size: [220, 410], height: 480 }
    return { size: [400, 305], height: 380 }
end function

sub onFocus()
    uiBlur()
    if not m.top.hasFocus() or m.layout.Count() = 0 then return
    if m.current = invalid then m.current = m.layout[0][0]
    uiFocus(m.current)
end sub

sub onPick(event as object)
    at = event.getData()
    row = m.model.rows[at[0]]
    ' An occasion row's last tile is its See all.
    if at[1] >= row.entries.Count()
        m.top.navigate = { to: "details", view: "OccasionView", occasion: row.occasion }
        return
    end if
    e = row.entries[at[1]]
    if row.tiles = "station"
        stationTuneIn(e)
    else if row.tiles = "video"
        m.top.navigate = { to: "details", view: "VideoView", video: e }
    else if row.tiles = "progress" or row.tiles = "next"
        m.top.navigate = libraryDetailsRoute(e)
    else
        m.top.navigate = { to: "details", item: e }
    end if
end sub

' The options key's target for an entry of Continue watching or Next up,
' which carries its own state; a container's current item plays inside it.
function entryTarget(e as object, upNext as boolean) as object
    if e.video
        t = itemMenuVideo(e.item)
    else
        states = {}
        if e.state <> invalid then states[e.item.id.ToStr()] = e.state
        t = itemMenuTitle(e.item, states, m.model.progress)
        if upNext then t.play = libraryNextUpRoute(e)
    end if
    editionId = invalid
    if e.state <> invalid then editionId = e.state.editionId
    inside = controlsEntryRoute(e, editionId)
    if inside <> invalid then t.play = inside
    if e.show <> invalid and t.show <> invalid then t.show = e.show
    if e.show <> invalid and t.holderLoad <> invalid then itemMenuFor(t, e.show)
    return t
end function

' The focused tile's target, or the hero's; invalid on a station or See all.
function focusedTarget() as dynamic
    if m.current = "resume" or m.current = "details"
        t = entryTarget(m.model.hero, false)
        t.show = invalid
        return t
    end if
    if m.current <> "rows" or m.rows = invalid then return invalid
    at = m.rows.rowItemFocused
    if at.Count() < 2 or at[0] < 0 or at[1] < 0 then return invalid
    row = m.model.rows[at[0]]
    if row.tiles = "station" or at[1] >= row.entries.Count() then return invalid
    e = row.entries[at[1]]
    if row.tiles = "progress" then return entryTarget(e, false)
    if row.tiles = "next" then return entryTarget(e, true)
    if row.tiles = "video" then return itemMenuVideo(e)
    return itemMenuTitle(e, m.model.states, m.model.progress)
end function

' The focused tile's station; invalid off a station row.
function focusedStation() as dynamic
    if m.current <> "rows" or m.rows = invalid then return invalid
    at = m.rows.rowItemFocused
    if at.Count() < 2 or at[0] < 0 or at[1] < 0 then return invalid
    row = m.model.rows[at[0]]
    if row.tiles <> "station" or at[1] >= row.entries.Count() then return invalid
    return row.entries[at[1]]
end function

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    key = uiPlayKey(key)
    if itemMenuKey(key) then return true
    if key = "options"
        t = focusedTarget()
        if t <> invalid then itemMenu(t)
        return t <> invalid
    end if
    if key = "play" and m.current = "rows"
        s = focusedStation()
        if s <> invalid
            stationTuneIn(s)
            return true
        end if
        return itemMenuPlay(focusedTarget())
    end if
    if key = "OK" and m.current = "resume"
        inside = controlsEntryRoute(m.model.hero, m.heroEditionId)
        if inside = invalid then inside = { to: "player", item: m.heroItem, editionId: m.heroEditionId }
        m.top.navigate = inside
        return true
    end if
    if key = "OK" and m.current = "details"
        m.top.navigate = libraryDetailsRoute(m.model.hero)
        return true
    end if
    return uiArrow(key)
end function
