' The tile every list of titles draws, as TileItem does.

' One ContentNode for a title, its art w by h, captioned and marked by the
' profile's states, keyed by item id, and progress, keyed by show id.
function titleTile(item as object, states as object, progress as object, w as integer, h as integer) as object
    t = libraryTitleMarks(item, states, progress)
    c = CreateObject("roSGNode", "ContentNode")
    c.title = itemTitle(item)
    c.shortDescriptionLine1 = t.caption
    c.hdPosterUrl = uiArtUrl(item, "poster")
    c.addFields({ itemId: item.id, artWidth: w, artHeight: h, watchStep: t.watchStep, glyph: item.kind })
    if t.progress <> invalid then c.addFields({ progress: t.progress })
    return c
end function

' One ContentNode for a YouTube video, its art w by h; lead puts its channel
' in the caption, where the page is not the channel's own.
function videoTile(v as object, today as string, w as integer, h as integer, lead as boolean) as object
    c = CreateObject("roSGNode", "ContentNode")
    c.title = v.title
    c.shortDescriptionLine1 = formatVideoSubline(v, today, lead)
    c.hdPosterUrl = uiArtUrl(v, "poster")
    c.addFields({ itemId: v.id, artWidth: w, artHeight: h, watchStep: libraryStateStep(v), glyph: "video" })
    done = libraryResumeFraction({ item: v, state: v, video: true })
    if done <> invalid then c.addFields({ progress: done })
    return c
end function
