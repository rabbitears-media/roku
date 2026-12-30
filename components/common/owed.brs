' The reads a view owes for changes to what it shows. Hidden or covered, it
' reads nothing and owes them; shown, it reads once for all the counters a
' batch raises one after another. A view that includes this observes those
' counters with onVersion, calls owe for a change its own observer finds
' it shows, calls owedShown as it is shown again, by its visible field or
' shownVersion, and defines onOwed(owed), which reads again for what owed
' names: each counter that rose and each name given to owe.

' A counter rose; a view the router dropped stops listening.
sub onVersion(event as object)
    if not uiDropped(m.global, event.getField()) then owe(event.getField())
end sub

sub owe(what as string)
    if m.owed = invalid then m.owed = {}
    m.owed[what] = true
    if not uiShown() then return
    ' Reads once the batch has raised every counter it raises.
    if m.owedTimer = invalid then m.owedTimer = uiTimer(0.01, false, "owedShown")
    ' A redraw clears the view's children, the timer with them; it goes back.
    if m.owedTimer.getParent() = invalid then m.top.appendChild(m.owedTimer)
    m.owedTimer.control = "start"
end sub

sub owedShown()
    if m.owed = invalid or m.owed.Count() = 0 or not uiShown() then return
    owed = m.owed
    m.owed = {}
    onOwed(owed)
end sub
