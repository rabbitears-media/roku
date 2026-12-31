' The details views' watched control: an icon-only button, watchedButton's
' for the item's watch step, that marks the item watched, or unwatched at
' 100. m.controls.watched is the button.

function watchedControl(parent as object, watchStep as integer, small = false as boolean) as object
    b = watchedButton(watchStep)
    m.controls.watched = uiButton(parent, "watched", b.text, b.kind, 0, 0, small, b.icon)
    return m.controls.watched
end function

' The button as watchStep has it, where it stands; a page with none draws none.
sub watchedRefresh(watchStep as integer)
    if m.controls.watched = invalid then return
    b = watchedButton(watchStep)
    m.controls.watched.kind = b.kind
    m.controls.watched.icon = b.icon
    m.controls.watched.text = b.text
end sub

' A mark reaches the views that show what it marked.
sub onMarked(event as object)
    netWrote(event)
end sub
