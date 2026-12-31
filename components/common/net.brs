' Starts work on an ApiTask from the render thread, which may not block on
' the network. The handler, a sub of the calling component, receives the
' task's response; a new call for the same handler drops the one before.

sub netCall(op as string, params as object, query as object, body as dynamic, handler as string)
    netRun({ op: op, params: params, query: query, body: body }, handler)
end sub

' A composite load that ApiTask runs as one sequence: grid, details,
' play and so on.
sub netLoad(name as string, args as object, handler as string)
    netRun({ load: name, args: args }, handler)
end sub

' A read the handler draws: when what is kept answered it and the server
' then answers differently, the handler hears the server's answer too.
sub netDraw(name as string, args as object, handler as string)
    netRun({ load: name, args: args, again: true }, handler)
end sub

sub netDrawCall(op as string, params as object, query as object, handler as string)
    netRun({ op: op, params: params, query: query, body: invalid, again: true }, handler)
end sub

sub netRun(request as object, handler as string)
    netDrop(handler)
    task = CreateObject("roSGNode", "ApiTask")
    task.request = request
    task.observeFieldScoped("response", handler)
    task.observeFieldScoped("state", "netFinished")
    task.control = "run"
    m.netTasks[handler] = task
end sub

' A finished task, and the answer it holds, are let go; its handler hears
' the answer all the same.
sub netFinished(event as object)
    state = event.getData()
    if state <> "done" and state <> "stop" then return
    task = event.getRoSGNode()
    task.unobserveFieldScoped("state")
    for each handler in m.netTasks
        if m.netTasks[handler].isSameNode(task)
            m.netTasks.Delete(handler)
            return
        end if
    end for
end sub

' Drops every read in flight, for a view the router drops, whose handlers
' would build on a view no longer shown. A write's handler still hears its
' answer, as the profile's state may hang on it.
sub netDropAll()
    if m.netTasks = invalid then return
    for each handler in m.netTasks.Keys()
        if apiReads(m.netTasks[handler].request) then netDrop(handler)
    end for
end sub

' Hands the scene a write of this view's the server took or the queue
' kept, from its handler's event: the views showing what it moved read
' again at once, and the server's echo of one it took is not told again.
sub netWrote(event as object)
    r = event.getData()
    if r.ok then m.global.wrote = { request: event.getRoSGNode().request, data: r.data, status: r.status }
end sub

' The handler no longer receives the response of a call in flight, a read
' load or held poll in flight is stopped, and the session a playback load
' opens is ended.
sub netDrop(handler as string)
    if m.netTasks = invalid then m.netTasks = {}
    old = m.netTasks[handler]
    if old = invalid then return
    old.unobserveFieldScoped("response")
    ' A superseded read stops, or the loads pile up on a low-memory device.
    if apiStopsDropped(old.request) then old.control = "stop"
    name = old.request.load
    if name = invalid then return
    ' One that starts a session still opens it on the server, which then ends.
    if apiLoadStartsSession(name) then old.observeFieldScoped("response", "netEndDropped")
end sub

sub netEndDropped(event as object)
    id = apiStartedSession(event.getRoSGNode().request.load, event.getData())
    if id <> invalid then netCall("endPlayback", { sessionId: id }, {}, invalid, "netEnded")
end sub

sub netEnded()
end sub
