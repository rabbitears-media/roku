' Builds nodes in code: one palette, the system font, and white 9-patch
' shapes tinted per use.

function uiColor(name as string) as string
    return {
        ground: "0x1C1C1EFF"
        raised: "0x2A2A2DFF"
        card: "0x232326FF"
        accent: "0xF2B33DFF"
        text: "0xF2F2F7FF"
        sub: "0xC7C7CCFF"
        dim: "0x98989DFF"
        ok: "0x5BD47AFF"
        info: "0x64A8FFFF"
        bad: "0xFF6B6BFF"
        warn: "0xFF9F0AFF"
        glass: "0xFFFFFF1F"
        tag: "0xFFFFFF29"
        rule: "0xFFFFFF1A"
        ' What raised is to ground, for a row that may lie over an occasion's wash.
        lift: "0xFFFFFF10"
        track: "0xFFFFFF40"
        muted: "0xFFFFFF99"
        shade: "0x00000099"
        ' The playing entry's row, and the Watch Together banner.
        accentTint: "0xF2B33D29"
    }[name]
end function

' Placeholder art: a flat block per item.
function uiArtColor(id as string) as string
    colors = ["0x2E6B8AFF", "0x6B3A2EFF", "0x5B6B3FFF", "0x4A3F5BFF", "0x3F5B8AFF", "0x5A2B2BFF", "0x2B5A4AFF", "0x8A5A2BFF", "0x3B3F55FF", "0x4C4A48FF"]
    return colors[apiIdPick(id, colors.Count())]
end function

' One Font node per size and weight in a component, which its labels share.
function uiFont(size as integer, bold = false as boolean) as object
    if m.uiFonts = invalid then m.uiFonts = {}
    key = size.ToStr() + uiPick(bold, "b", "")
    f = m.uiFonts[key]
    if f <> invalid then return f
    f = CreateObject("roSGNode", "Font")
    f.uri = "font:SystemFontFile"
    if bold then f.uri = "font:BoldSystemFontFile"
    f.size = size
    m.uiFonts[key] = f
    return f
end function

function uiLabel(parent as object, text as string, size as integer, bold as boolean, color as string, x as integer, y as integer, width = 0 as integer) as object
    l = parent.CreateChild("Label")
    l.font = uiFont(size, bold)
    l.color = uiColor(color)
    l.text = text
    l.translation = [x, y]
    if width > 0
        l.width = width
        l.wrap = true
    end if
    return l
end function

function uiRect(parent as object, x as integer, y as integer, w as integer, h as integer, color as string) as object
    r = parent.CreateChild("Rectangle")
    r.translation = [x, y]
    r.width = w
    r.height = h
    r.color = color
    return r
end function

function uiImage(parent as object, name as string, x as integer, y as integer, w as integer, h as integer, blend = "" as string) as object
    p = parent.CreateChild("Poster")
    uiImageSet(p, name, x, y, w, h)
    if blend <> "" then p.blendColor = blend
    return p
end function

' An image of name; "" leaves the image as it is, as one an item sets later.
sub uiImageSet(p as object, name as string, x as integer, y as integer, w as integer, h as integer)
    if name <> "" then p.uri = "pkg:/images/" + name
    p.translation = [x, y]
    p.width = w
    p.height = h
end sub

' A rounded shape of radius 12, 14, 16 or 28, tinted to color.
function uiShape(parent as object, radius as integer, x as integer, y as integer, w as integer, h as integer, color as string) as object
    return uiImage(parent, "fill" + radius.ToStr() + ".9.png", x, y, w, h, color)
end function

' The one resume bar, 6 tall from x, y and w wide: done, 0 to 1, in accent
' over a dim track, as libraryResumeFraction answers it; none for invalid.
sub uiProgress(parent as object, x as integer, y as integer, w as integer, done as dynamic)
    if done = invalid then return
    uiProgressOn(uiRect(parent, 0, 0, 0, 0, uiColor("track")), uiRect(parent, 0, 0, 0, 0, uiColor("accent")), x, y, w, done)
end sub

' The same bar on track and bar, rectangles made once; hidden for invalid.
sub uiProgressOn(track as object, bar as object, x as integer, y as integer, w as integer, done as dynamic)
    track.visible = done <> invalid
    bar.visible = track.visible
    if done = invalid then return
    for each r in [track, bar]
        r.translation = [x, y]
        r.height = 6
    end for
    track.width = w
    bar.width = Int(w * done)
end sub

' The one focus ring: 5 px goldenrod, 5 px off the shape it marks.
function uiRing(parent as object, x as integer, y as integer, w as integer, h as integer) as object
    ring = parent.CreateChild("Poster")
    ring.blendColor = uiColor("accent")
    ring.visible = false
    uiRingOn(ring, x, y, w, h)
    return ring
end function

' The same ring on ring, a Poster made once, around the shape at x, y.
sub uiRingOn(ring as object, x as integer, y as integer, w as integer, h as integer)
    r = uiRingReach()
    uiImageSet(ring, "ring.9.png", x - r, y - r, w + 2 * r, h + 2 * r)
end sub

' The screen every view lays out on, and the margin inside its edges.
function uiScreenWidth() as integer
    return 1920
end function

function uiScreenHeight() as integer
    return 1080
end function

function uiMargin() as integer
    return 96
end function

' How far a ring reaches past the shape it marks.
function uiRingReach() as integer
    return 10
end function

' A MarkupGrid or MarkupList cuts off whatever its items draw past its
' edges, as a ring does past a tile in the first row or column. Its items,
' which draw uiRingReach() in from their item's corner, are laid out that
' much larger all round so they land where x, y, w, h and the gaps put
' them and their rings stay inside. Gaps under twice the reach go negative,
' which Roku takes as items overlapping.
sub uiGridLayout(grid as object, x as integer, y as integer, w as integer, h as integer, gapX as integer, gapY as integer)
    r = uiRingReach()
    grid.translation = [x - r, y - r]
    grid.itemSize = [w + 2 * r, h + 2 * r]
    grid.itemSpacing = [gapX - 2 * r, gapY - 2 * r]
end sub

' The same room in a RowList of TileItems 28 apart, its tiles' row at x, y
' when it has no labels. A labelled one keeps its translation and labels,
' labelGap above the tiles. Set after itemSize; rowItemSize by uiRowSizes.
sub uiRowsAt(rows as object, x as integer, y as integer, labelGap = -1 as integer)
    r = uiRingReach()
    rows.rowItemSpacing = [[28 - 2 * r, 0]]
    rows.itemSize = [rows.itemSize[0], rows.itemSize[1] + 2 * r]
    if labelGap < 0
        rows.translation = [x - r, y - r]
    else
        rows.translation = [x - r, y]
        rows.rowLabelOffset = [[r, labelGap - r]]
    end if
end sub

' A RowList's rowItemSize from its tiles' sizes, with the room of uiRowsAt.
function uiRowSizes(sizes as object) as object
    r = uiRingReach()
    out = []
    for each s in sizes
        out.Push([s[0] + 2 * r, s[1] + 2 * r])
    end for
    return out
end function

' The top navigation's tabs, and a screen's view tabs: labels 30 bold
' from x, spacing apart plus their widths, the current one white over a 4 px
' accent bar and the rest dim; none is current at -1. Each as { node, ring,
' x, w }, the ring hidden.
function uiTabs(parent as object, texts as object, current as integer, x as integer, y as integer, spacing as integer) as object
    tabs = []
    for i = 0 to texts.Count() - 1
        l = uiLabel(parent, texts[i], 30, true, uiPick(i = current, "text", "dim"), x, y)
        l.focusable = true
        w = l.boundingRect().width
        if i = current then uiRect(parent, x, y + 46, w, 4, uiColor("accent"))
        tabs.Push({ node: l, ring: uiRing(parent, x - 6, y - 4, w + 12, 50), x: x, w: w })
        x = x + w + spacing
    end for
    return tabs
end function

' Artwork from the server over its placeholder block and kind's glyph,
' through uiServerImage. url
' overrides the item's own artwork, as a song's album's; glyph names the
' kind of what it shows when the item has no kind of its own.
function uiArt(parent as object, item as object, kind as string, x as integer, y as integer, w as integer, h as integer, url = "" as string, glyph = "" as string) as object
    if url = "" then url = uiArtUrl(item, kind)
    if glyph = "" and item.DoesExist("kind") then glyph = item.kind
    g = parent.CreateChild("Group")
    g.translation = [x, y]
    uiRect(g, 0, 0, w, h, uiArtColor(item.id))
    uiGlyph(g, glyph, w, h)
    uiArtPoster(g, w, h, url)
    return g
end function

' The icon of a kind, or of the plural a tab or section names, centered on a
' tile of w by h; none for a kind without one.
sub uiGlyph(parent as object, kind as dynamic, w as integer, h as integer)
    if uiGlyphFile(kind) = "" then return
    icon = parent.CreateChild("Poster")
    icon.blendColor = uiColor("muted")
    uiGlyphOn(icon, kind, w, h)
end sub

' The same icon on icon, a Poster made once; hidden for a kind without one.
sub uiGlyphOn(icon as object, kind as dynamic, w as integer, h as integer)
    file = uiGlyphFile(kind)
    icon.visible = file <> ""
    if file = "" then return
    side = w
    if h < side then side = h
    side = Int(side * 0.4)
    if side < 32 then side = 32
    if side > 96 then side = 96
    uiImageSet(icon, file, (w - side) \ 2, (h - side) \ 2, side, side)
end sub

function uiGlyphFile(kind as dynamic) as string
    if type(kind) <> "roString" and type(kind) <> "String" then return ""
    names = { movie: "lucide-film.png", movies: "lucide-film.png", show: "lucide-tv.png", shows: "lucide-tv.png", season: "lucide-tv.png", episode: "lucide-tv.png", episodes: "lucide-tv.png", album: "lucide-disc.png", albums: "lucide-disc.png", songs: "lucide-eighth-note.png", artist: "lucide-mic-vocal.png", artists: "lucide-mic-vocal.png", song: "lucide-eighth-note.png", channel: "lucide-tv-minimal-play.png", channels: "lucide-tv-minimal-play.png", video: "lucide-square-play.png", videos: "lucide-square-play.png", unwatched: "lucide-square-play.png", playlist: "lucide-list-music.png", playlists: "lucide-list-music.png", collection: "lucide-layers.png", collections: "lucide-layers.png", person: "lucide-user.png", people: "lucide-user.png", station: "lucide-radio.png", tv: "lucide-tv.png", music: "lucide-eighth-note.png" }
    name = LCase(kind)
    if not names.DoesExist(name) then return ""
    return names[name]
end function

' A Poster for server artwork: clear until its image is ready, then faded
' in over the placeholder beneath it. One that fails stays clear.
function uiArtPoster(parent as object, w as integer, h as integer, url as string) as object
    p = parent.CreateChild("Poster")
    if m.artSeq = invalid then m.artSeq = 0
    m.artSeq = m.artSeq + 1
    p.id = "art" + m.artSeq.ToStr()
    p.width = w
    p.height = h
    ' The artwork endpoint serves one size; decoding at the drawn size keeps the texture small.
    p.loadWidth = w
    p.loadHeight = h
    p.loadDisplayMode = "scaleToZoom"
    p.opacity = 0
    p.observeFieldScoped("loadStatus", "onArtStatus")
    uiServerImage(p, url)
    ' A texture already in memory may be ready at once, with no change to observe.
    if p.loadStatus = "ready" then p.opacity = 1
    return p
end function

' The art of a list item that is drawn again for other content: the poster
' that ends the group art, showing what shown names, gives way to a new one
' for another url or size, so nothing of the art before shows. Answers what
' art shows.
function uiItemArt(art as object, shown as dynamic, w as integer, h as integer, url as string) as string
    key = url + " " + w.ToStr() + "x" + h.ToStr()
    if key = shown then return key
    if shown <> invalid then art.removeChildIndex(art.getChildCount() - 1)
    uiArtPoster(art, w, h, url)
    return key
end function

' Shows server artwork at url in Poster p. The scene's HTTP agent fetches
' it with the token, but trusts only the stock certificates; a server
' trusted by its pin, or met on first use, has the artwork loader fetch it,
' also with the token, and set p's uri once it lands. The only way a remote
' address reaches a Poster or the loader, so a url off the server shows
' nothing; tests/credentials.test.mjs holds that.
sub uiServerImage(p as object, url as string)
    if not apiOnServer(m.global.server, url)
        p.uri = ""
    else if m.global.trust <> enumTrustModes().stock
        m.global.art.want = { url: url, poster: p }
    else
        p.uri = url
    end if
end sub

sub onArtStatus(event as object)
    p = event.getRoSGNode()
    status = event.getData()
    if status <> "ready" and status <> "failed" then return
    p.unobserveFieldScoped("loadStatus")
    if status = "failed" then return
    fade = p.CreateChild("Animation")
    fade.duration = 0.2
    fade.easeFunction = "linear"
    fadeStep = fade.CreateChild("FloatFieldInterpolator")
    fadeStep.fieldToInterp = p.id + ".opacity"
    fadeStep.key = [0.0, 1.0]
    fadeStep.keyValue = [0.0, 1.0]
    fade.control = "start"
end sub

' Details' facts: text and tags ({ text, tag: true }) in one line, left to
' right, 18 apart, or with dots joined by the subline standard's
' separator; color is a uiColor name for text.
sub uiFacts(parent as object, parts as object, x as integer, y as integer, dots = false as boolean)
    gap = 18
    if dots then gap = 0
    left0 = x
    for each p in parts
        if dots and x > left0 and (p.icon = invalid) and (p.tag <> invalid or p.text <> "")
            x = x + uiLabel(parent, " · ", 28, false, "dim", x, y).boundingRect().width
        end if
        if p.tag <> invalid and p.tag
            t = uiShape(parent, 12, x, y + 2, 0, 34, uiColor("tag"))
            l = uiLabel(parent, p.text, 22, true, "text", x + 10, y + 4)
            t.width = l.boundingRect().width + 20
            x = x + t.width + gap
        else if p.icon <> invalid
            if p.show then uiImage(parent, p.icon, x, y + 2, 28, 28, uiColor("dim"))
            x = x + 46
        else if p.text <> ""
            color = "dim"
            if p.color <> invalid then color = p.color
            l = uiLabel(parent, p.text, 28, false, color, x, y)
            x = x + l.boundingRect().width + gap
        end if
    end for
end sub

' Round artwork, an artist's, a channel's or a person's, at url over its
' placeholder disc; color, when given, replaces the placeholder color, and a
' url of "" shows the placeholder alone.
function uiRound(parent as object, itemId as string, x as integer, y as integer, d as integer, glyph as string, url as string, color = "" as string) as object
    g = parent.CreateChild("MaskGroup")
    g.maskUri = "pkg:/images/disc.png"
    g.maskSize = [d, d]
    g.translation = [x, y]
    if color = "" then color = uiArtColor(itemId)
    uiImage(g, "disc.png", 0, 0, d, d, color)
    uiGlyph(g, glyph, d, d)
    uiArtPoster(g, d, d, url)
    return g
end function

' A profile's picture, size across at x, y, wherever one is drawn: its
' initial on its color, and the server's copy of its Gravatar faded in over
' them once loaded.
function uiAvatar(parent as object, p as object, x as integer, y as integer, size as integer) as object
    a = formatAvatar(p, size)
    g = parent.CreateChild("Group")
    g.translation = [x, y]
    uiImage(g, "disc.png", 0, 0, size, size, a.color)
    letter = uiLabel(g, a.initial, a.letterSize, true, "text", 0, 0)
    letter.width = size
    letter.height = size
    letter.horizAlign = "center"
    letter.vertAlign = "center"
    if a.url <> ""
        mask = g.CreateChild("MaskGroup")
        mask.maskUri = "pkg:/images/disc.png"
        mask.maskSize = [size, size]
        uiArtPoster(mask, size, size, uiServerArt(a.url))
    end if
    return g
end function

function uiPersonArtUrl(person as object) as string
    return uiServerArt(apiArtPath(person, "headshotUrl"))
end function

' The image an object's kind + "Url" names, as posterUrl or a video's
' channelPosterUrl; "" for none.
function uiArtUrl(obj as dynamic, kind as string) as string
    return uiServerArt(apiArtPath(obj, kind + "Url"))
end function

' A server-relative image address on this server; "" stays "", which a
' Poster leaves clear.
function uiServerArt(path as string) as string
    if path = "" then return ""
    return apiJoin(m.global.server, path)
end function

' The watch step's mark in the top right corner of art w wide at x, y, in
' amber, as formatWatchMark has it.
sub uiWatchMark(parent as object, watchStep as integer, x as integer, y as integer, w as integer)
    if formatWatchMark(watchStep) = "" then return
    mark = parent.CreateChild("Poster")
    mark.blendColor = uiColor("accent")
    uiWatchMarkOn(mark, watchStep, x, y, w)
end sub

' The same mark on mark, a Poster made once; hidden for a step without one.
sub uiWatchMarkOn(mark as object, watchStep as integer, x as integer, y as integer, w as integer)
    icon = formatWatchMark(watchStep)
    mark.visible = icon <> ""
    if icon <> "" then uiImageSet(mark, icon, x + w - 36, y + 10, 26, 26)
end sub

' A pill that is no control, as In sync with Helga: tone is a uiColor
' name, icon an image name or "dot"; a person, a profile, replaces the icon
' with its picture. Its label is the third child.
function uiChip(parent as object, text as string, tone as string, icon as string, h as integer, size as integer, person = invalid as dynamic) as object
    g = parent.CreateChild("Group")
    color = uiColor(tone)
    shape = uiShape(g, 14, 0, 0, 0, h, Left(color, 8) + "29")
    x = 30
    if person <> invalid
        uiAvatar(g, person, 10, 10, h - 20)
        x = h + 4
    else if icon = "dot"
        uiImage(g, "disc.png", x, (h - 14) \ 2, 14, 14, color)
        x = x + 30
    else
        uiImage(g, icon, x, (h - 26) \ 2, 26, 26, color)
        x = x + 40
    end if
    l = uiLabel(g, text, size, true, tone, x, 0)
    l.height = h
    l.vertAlign = "center"
    shape.width = x + l.boundingRect().width + 30
    return g
end function

function uiButton(parent as object, id as string, text as string, kind as string, x as integer, y as integer, small = false as boolean, icon = "" as string) as object
    b = parent.CreateChild("Button")
    b.id = id
    b.small = small
    b.icon = icon
    b.kind = kind
    b.text = text
    b.translation = [x, y]
    return b
end function

' Lays out nodes left to right from their own widths.
sub uiRow(nodes as object, x as integer, y as integer, gap as integer)
    for each n in nodes
        n.translation = [x, y]
        x = x + n.boundingRect().width + gap
    end for
end sub

' Lays out buttons left to right, centered on cx, from the widths of their
' fills, which a ring does not add to.
sub uiButtonsCentered(buttons as object, cx as integer, y as integer, gap as integer)
    w = -gap
    for each b in buttons
        w = w + b.GetChild(0).width + gap
    end for
    x = cx - Int(w / 2)
    for each b in buttons
        b.translation = [x, y]
        x = x + b.GetChild(0).width + gap
    end for
end sub

' Whether this component is off the scene, as a view the router dropped
' that still hears the observers it set; it then stops listening.
function uiDetached() as boolean
    n = m.top
    while n.getParent() <> invalid
        n = n.getParent()
    end while
    return not n.isSubtype("Scene")
end function

' Whether this component is on the scene with it and every ancestor
' visible, as a tab's view is while no pushed view covers its tabs.
function uiShown() as boolean
    if uiDetached() then return false
    n = m.top
    while n <> invalid
        if not n.visible then return false
        n = n.getParent()
    end while
    return true
end function

' Whether this component is off the scene; if so, it stops observing
' node's named field.
function uiDropped(node as object, name as string) as boolean
    if not uiDetached() then return false
    node.unobserveFieldScoped(name)
    return true
end function

' A Timer child of this component that calls handler on each fire; it waits
' for its control to start.
function uiTimer(seconds as float, again as boolean, handler as string) as object
    t = m.top.CreateChild("Timer")
    t.duration = seconds
    t.repeat = again
    t.observeFieldScoped("fire", handler)
    return t
end function

sub uiClear(group as object)
    group.RemoveChildrenIndex(group.GetChildCount(), 0)
end sub


function uiPick(condition as boolean, yes as string, no as string) as string
    if condition then return yes
    return no
end function

' A page that failed to load: the server's reason, where its content goes.
function uiLoadFailed(parent as object, r as object) as object
    return uiLabel(parent, uiLoadFailedText(r), 30, false, "dim", uiMargin(), uiMargin())
end function

function uiLoadFailedText(r as object) as string
    return "Couldn't load this: " + r.message
end function

' A browse list that failed to load, as its note says it.
function uiListFailedText(r as object) as string
    return "Couldn't load: " + r.message
end function
