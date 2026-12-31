' The resume bars and watch marks of a list of titles, m.titles, which
' follow the profile's state: m.states and m.progress hold them, m.ids the
' titles' ids as liveIds gives them. A view that includes this calls
' decorWatched on a watch change and decorRead for what it owes, and
' defines decorDrawn(read), which draws its rows again, or only the places
' liveDecorAt names when a read was of some titles.

' A watch change to a title shown, or that may be to an episode of a show
' shown, is owed, and what it moves kept for the read.
sub decorWatched(change as dynamic)
    named = liveDecorTouched(change, m.ids, m.titles)
    if named = invalid then return
    if m.touched = invalid then m.touched = {}
    m.touched.Append(named)
    owe("watch")
end sub

' A change to the profile's state reads every state, watch changes alone
' only what they touched; a read still in flight, which this one drops,
' has it read every state.
sub decorRead(owed as object)
    args = { profileId: m.global.profileId }
    ask = invalid
    if not owed.DoesExist("stateVersion") and not m.netTasks.DoesExist("decorOnRead") then ask = liveDecorAsk(m.titles, m.touched)
    m.touched = {}
    if ask <> invalid
        if ask.items.Count() + ask.shows.Count() = 0 then return
        args.Append(ask)
    end if
    netDraw("decor", args, "decorOnRead")
end sub

sub decorOnRead(event as object)
    r = event.getData()
    if not r.ok then return
    m.states = liveMerged(m.states, r.data.states, r.data.items)
    m.progress = liveMerged(m.progress, r.data.progress, r.data.shows)
    decorDrawn(liveDecorAt(m.titles, r.data.items, r.data.shows))
end sub
