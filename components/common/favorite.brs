' The Favorite button. m.favorite is whether the item is a favorite of the
' profile, and m.controls.favorite is the button.

function favoriteControl(parent as object, small = false as boolean) as object
    f = favoriteButton(m.favorite)
    m.controls.favorite = uiButton(parent, "favorite", f.text, f.kind, 0, 0, small, f.icon)
    return m.controls.favorite
end function

' Stars the item of kind, or unstars it while it is a favorite.
sub favoriteToggle(kind as string, itemId as string)
    c = favoriteCall(kind, m.global.profileId, itemId, not m.favorite)
    if c <> invalid then netCall(c.op, c.params, {}, invalid, "onFavorited")
end sub

' The button as m.favorite has it, where it stands.
sub favoriteRefresh()
    f = favoriteButton(m.favorite)
    m.controls.favorite.kind = f.kind
    m.controls.favorite.icon = f.icon
    m.controls.favorite.text = f.text
end sub

' Once the server has it, the button turns where it stands, and the views
' that read the profile's state, a Favorites filter among them, read it
' again. A failure leaves it as it was; a page a failed reload replaced has
' no button to turn.
sub onFavorited(event as object)
    if not event.getData().ok then return
    m.favorite = not m.favorite
    if m.controls.favorite <> invalid then favoriteRefresh()
    netWrote(event)
end sub
