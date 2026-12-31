' What GridView and MediaView share: a browse tab's grid of tiles under its
' bar. Each view keeps m.view, the bar's view showing, and m.items, its
' tiles, and has addTiles, countNote and choose of its own.

sub onFocus()
    uiBlur()
    if m.top.hasFocus() and m.current <> invalid then uiFocus(m.current)
end sub

function barTabs() as object
    return libraryBar(m.top.params.kind, profileIsAdult(m.global.me.profiles, m.global.profileId), m.view, m.shared)
end function

' Music and YouTube are their library's kind; Movies and TV list an item
' kind's titles.
function listingLibraryKind() as string
    kind = libraryKindOf(m.top.params.kind)
    if kind = invalid then return m.top.params.kind
    return kind
end function

' A kid has Playlists once one of the tab's kind is shared with them.
sub loadShared()
    if profileIsAdult(m.global.me.profiles, m.global.profileId) then return
    netDrawCall("listPlaylists", { profileId: m.global.profileId }, { kind: listingLibraryKind(), limit: 1 }, "onShared")
end sub

sub onShared(event as object)
    r = event.getData()
    if not r.ok then return
    m.shared = r.data.items.Count() > 0
    first = barTabs().views[0].id
    if not m.shared and m.current = "playlists" then m.current = first
    if not m.shared and m.view = "playlists" then choose(first) else drawBar()
end sub

' columns tiles across, each m.width wide and h tall with its captions, in
' place of the grid before.
sub listingGrid(columns as integer, h as integer)
    if m.grid <> invalid then m.top.removeChild(m.grid)
    m.grid = m.top.CreateChild("MarkupGrid")
    m.grid.itemComponentName = "TileItem"
    m.grid.numColumns = columns
    m.grid.numRows = 2
    uiGridLayout(m.grid, m.x, 260, m.width, h, 28, 36)
    ' Focus stays on the top row, whole on screen, with the next row peeking
    ' below; the last row too comes up to the top.
    m.grid.vertFocusAnimationStyle = "fixedFocus"
    m.grid.drawFocusFeedback = false
    m.grid.observeFieldScoped("itemSelected", "onPick")
    m.controls.grid = m.grid
end sub

' Keeps a list's sort under key, its Reverse order beside it as a flag.
sub listingSortSave(key as string, sort as string, reversed as boolean)
    listingKeep([[key, sort], [key + ".reversed", uiPick(reversed, "1", "")]])
end sub

' Writes each [key, value] to the registry on the queue's task, as a Flush
' blocks the thread it runs on; "" deletes its key.
sub listingKeep(writes as object)
    m.global.queue.command = { op: "keep", writes: writes }
end sub

' m.items is the view's own list, so the batch joins it too, and m.ids
' when the view keeps one.
sub batchRows(rows as object)
    m.items.Append(rows)
    if m.ids <> invalid then liveCollect(rows, m.ids)
    addTiles(m.grid.content, rows)
    countNote()
end sub

' A playlist with no art keeps its placeholder block.
sub listingPlaylistTile(root as object, x as object)
    c = root.CreateChild("ContentNode")
    c.title = x.name
    c.shortDescriptionLine1 = playlistCaption(x)
    c.hdPosterUrl = ""
    colorId = x.id
    if x.imageUrl <> invalid
        c.hdPosterUrl = uiServerArt(x.imageUrl)
    else if x.artItemId <> invalid
        c.hdPosterUrl = uiArtUrl(x, "poster")
        colorId = x.artItemId
    end if
    c.addFields({ itemId: colorId, artWidth: m.width, artHeight: m.artHeight, watchStep: -1, glyph: "playlist", shared: x.shared, smart: x.smart = true })
end sub

' The options key on a tile opens its menu, and Play does what the menu's
' Play does or tunes a station in; a library's titles carry their states and
' favorites. True when the key is taken.
function listingMenuKey(key as string) as boolean
    if itemMenuKey(key) then return true
    if (key <> "options" and key <> "play") or m.current <> "grid" or m.grid = invalid or m.grid.content = invalid or m.items.Count() = 0 then return false
    x = m.items[m.grid.itemFocused]
    if key = "play" and m.view = "stations"
        stationTuneIn(x)
        return true
    end if
    if m.view = "library"
        t = itemMenuTitle(x, m.data.states, m.data.progress, m.data.favorites.DoesExist(x.id.ToStr()))
    else
        t = itemMenuOf(m.view, x)
    end if
    if key = "play" then return itemMenuPlay(t)
    if t = invalid then return false
    itemMenu(t)
    return true
end function
