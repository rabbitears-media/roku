' The call that stars or unstars itemId for profileId, as { op, params };
' invalid for a kind that is no FavoriteKind. params keeps
' kind, which no path names, for the queue's local view.
function favoriteCall(kind as string, profileId as string, itemId as string, on as boolean) as dynamic
    if not { movie: true, show: true, season: true, episode: true, artist: true, album: true, song: true, video: true, channel: true, collection: true, playlist: true }.DoesExist(kind) then return invalid
    op = "deleteFavorite"
    if on then op = "putFavorite"
    return { op: op, params: { profileId: profileId, itemId: itemId, kind: kind } }
end function

' The Favorite toggle as a details button draws it: a star with no word,
' filled and lit while on as Shuffle and Repeat are.
function favoriteButton(on as boolean) as object
    if on then return { text: "", kind: "p", icon: "lucide-star-filled.png" }
    return { text: "", kind: "s", icon: "lucide-star.png" }
end function
