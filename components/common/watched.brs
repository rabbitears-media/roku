' The details views' watched control: an icon-only button, watchedButton's
' for the item's watch step, that marks the item watched, or unwatched at
' 100. m.controls.watched is the button.

function watchedControl(parent as object, watchStep as integer, small = false as boolean) as object
    b = watchedButton(watchStep)
    m.controls.watched = uiButton(parent, "watched", b.text, b.kind, 0, 0, small, b.icon)
    return m.controls.watched
end function

' A mark reaches the views that show what it marked.
sub onMarked(event as object)
    netWrote(event)
end sub
