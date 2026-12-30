' Search's rows of tiles, one per section of items, as searchSections
' gives them. A tile opens its details; a song plays alone.

' The rows at x, w wide, under the bar; from names where a song plays from.
sub sectionsInit(x as integer, w as integer, from as string)
    m.sections = []
    m.states = {}
    m.progress = {}
    m.from = from
    m.results = m.top.CreateChild("RowList")
    m.results.itemComponentName = "TileItem"
    m.results.numRows = 2
    m.results.itemSize = [w, 410]
    uiRowsAt(m.results, x, 200, 18)
    m.results.showRowLabel = [true]
    m.results.rowLabelFont = uiFont(30, true)
    m.results.rowLabelColor = uiColor("text")
    m.results.rowFocusAnimationStyle = "floatingFocus"
    m.results.drawFocusFeedback = false
    m.results.observeFieldScoped("rowItemSelected", "onPick")
    m.none = uiLabel(m.top, "", 30, false, "dim", x, 200, w - 96)
end sub

' One row of tiles for each section, sized by what it holds.
sub show(sections as object)
    m.none.text = ""
    m.sections = sections
    root = CreateObject("roSGNode", "ContentNode")
    sizes = []
    heights = []
    today = formatToday()
    for each s in sections
        row = root.CreateChild("ContentNode")
        row.title = s.title
        w = 220
        h = 330
        if s.kind = "videos"
            w = 400
            h = 225
        else if s.kind <> "movies" and s.kind <> "shows"
            h = 220
        end if
        for each x in s.items
            c = row.CreateChild("ContentNode")
            c.addFields({ itemId: x.id, artWidth: w, artHeight: h, watchStep: -1, glyph: s.kind, round: s.kind = "artists" or s.kind = "channels" or s.kind = "people" })
            c.hdPosterUrl = uiArtUrl(x, "poster")
            if s.kind = "people"
                c.hdPosterUrl = uiPersonArtUrl(x)
                c.addFields({ tint: formatPersonColor(x.id) })
                c.title = x.name
            else if s.kind = "artists"
                c.title = x.name
                c.shortDescriptionLine1 = formatCountOf(x.albumCount, "album")
            else if s.kind = "channels"
                c.title = x.title
                c.shortDescriptionLine1 = formatChannelCaption(x)
            else if s.kind = "videos"
                c.title = x.title
                c.shortDescriptionLine1 = formatVideoSubline(x, today, true)
                c.watchStep = libraryStateStep(x)
                done = libraryResumeFraction({ item: x, state: x, video: true })
                if done <> invalid then c.addFields({ progress: done })
            else if s.kind = "albums" or s.kind = "songs"
                c.title = x.title
                c.shortDescriptionLine1 = x.artistName
            else
                c.title = itemTitle(x)
                c.shortDescriptionLine1 = libraryCaption(x, m.progress)
                c.watchStep = libraryTileStep(x, m.states, m.progress)
                done = libraryResumeFraction({ item: x, state: m.states[x.id.ToStr()], video: false })
                if done <> invalid then c.addFields({ progress: done })
            end if
        end for
        sizes.Push([w, h + 80])
        heights.Push(h + 150)
    end for
    m.results.rowItemSize = uiRowSizes(sizes)
    m.results.rowHeights = heights
    m.results.content = root
end sub

sub onPick(event as object)
    at = event.getData()
    s = m.sections[at[0]]
    x = s.items[at[1]]
    if s.kind = "songs"
        m.global.music.command = { op: "play", songs: [x], index: 0, from: m.from, shuffle: false, playlistId: invalid }
        return
    end if
    m.top.navigate = libraryTileRoute(s.kind, x)
end sub

' The options key on a tile of a title, video, album or song opens its menu,
' and Play does what the menu's Play does. True when the key is taken.
function sectionsMenuKey(key as string) as boolean
    if itemMenuKey(key) then return true
    if (key <> "options" and key <> "play") or m.current <> "results" or m.sections.Count() = 0 then return false
    at = m.results.rowItemFocused
    if at.Count() < 2 or at[0] < 0 or at[1] < 0 then return key = "options"
    s = m.sections[at[0]]
    t = itemMenuOf(s.kind, s.items[at[1]], m.states, m.progress)
    ' What Search plays, a title or a show's, season's or channel's one
    ' episode or video, plays alone, with no Up next; an album or artist
    ' plays its own songs and nothing after; a song plays from Search.
    if t <> invalid
        t.alone = true
        t.from = m.from
    end if
    if t <> invalid and t.play <> invalid and t.play.to = "player" then t.play.AddReplace("alone", true)
    if key = "play" then return itemMenuPlay(t)
    if t <> invalid then itemMenu(t)
    return true
end function
