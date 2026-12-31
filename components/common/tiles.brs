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
