' Lists whose order, membership or counts follow watch state across many
' titles, so a change names none they show. A view that includes this
' defines onWatchRead, which reads the list again, and calls watchedList on
' a watch change, watchedShown when it is shown again, and watchedRedrawn
' after a redraw that clears its children.

' A watch change arrived; depends is whether this list's sort, filter or
' counts follow watch state as it now stands.
sub watchedList(depends as boolean)
    if not depends then return
    if m.reads = invalid then m.reads = liveReadNew()
    m.reads = liveReadNote(m.reads)
    watchedStep(false)
end sub

' A read made for another reason, as a change to something shown, serves
' the list as one for a change that arrived before it.
sub watchedNow()
    m.reads = { dirty: false, last: Uptime(0) }
end sub

sub watchedShown()
    if m.reads <> invalid then watchedStep(true)
end sub

sub watchedStep(shown as boolean)
    got = liveReadStep(m.reads, uiShown(), Uptime(0), shown)
    m.reads = got.state
    if m.readTimer = invalid then m.readTimer = uiTimer(1, false, "onWatchTimer")
    m.readTimer.control = "stop"
    if got.read then onWatchRead()
    if got.wait > 0
        ' A redraw clears the view's children, the timer with them; it goes back.
        if m.readTimer.getParent() = invalid then m.top.appendChild(m.readTimer)
        m.readTimer.duration = got.wait
        m.readTimer.control = "start"
    end if
end sub

sub onWatchTimer()
    if not uiDetached() then watchedStep(false)
end sub

' A redraw that cleared the view's children took the timer with it.
sub watchedRedrawn()
    if m.reads <> invalid then watchedStep(false)
end sub
