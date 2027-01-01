' What the Requests screens share. A screen that includes this counts
' itself in m.global.requestScreens, observes m.global's me, live and
' shownVersion, and undoes all of it as it closes; it includes owed.brs and
' defines onOwed, which reads what it shows again, and requestsFailed(text),
' where a failed open says so.

' Me no longer has Requests on: the screen leaves.
sub onMe()
    if uiDropped(m.global, "me") then return
    if not requestsMe(m.global.me) then requestsLeave(false)
end sub

' A request event, or a resync, reads again; a covered screen owes the
' read until it shows.
sub onLive(event as object)
    if uiDropped(m.global, "live") then return
    if requestsHeard(event.getData().events) then owe("request")
end sub

' A view above this one closed: what it showed may have changed under it,
' as a title's page requested or withdrew something.
sub onUncovered()
    if not uiDropped(m.global, "shownVersion") then owe("uncovered")
end sub

' Leaves through the router; off, because the server answered that
' requests are off, has the scene read Me again.
sub requestsLeave(off as boolean)
    m.top.navigate = { to: "back", requestsOff: off }
end sub

' Reports once a run that bad of what context read could not be read.
sub requestsReport(context as string, bad as integer)
    if bad > 0 then m.global.clientError = { context: context, message: "Some of what the server answered could not be read.", detail: "" }
end sub

' A title's page: the library's own, read first so that it opens whole, or
' else its request page.
sub requestsOpen(title as object)
    if title.itemId = ""
        m.top.navigate = { to: "details", view: "RequestTitleView", kind: title.kind, tmdbId: title.tmdbId }
    else
        netCall("getItem", { itemId: title.itemId }, {}, invalid, "onRequestsItem")
    end if
end sub

sub onRequestsItem(event as object)
    r = event.getData()
    if r.ok
        m.top.navigate = { to: "details", item: r.data }
    else if requestsOffReply(r)
        requestsLeave(true)
    else
        requestsFailed(r.message)
    end if
end sub
