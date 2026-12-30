' One column of rows: the details, then Send to server log, Clear cached
' data and Reset, each danger asking first; a kid's has no danger. Back
' leaves.
sub init()
    uiLabel(m.top, "Troubleshooting", 48, true, "text", uiMargin(), 62)
    m.menu = m.top.CreateChild("OptionMenu")
    m.menu.translation = [uiMargin(), 200]
    m.menu.menuWidth = 1728
    m.menu.maxHeight = 800
    m.menu.observeFieldScoped("chosen", "onChosen")
    m.menu.observeFieldScoped("cancelled", "onBack")
    m.top.observeField("focusedChild", "onFocus")
    m.online = invalid
    m.serverVersion = ""
    m.notes = {}
    m.busy = false
    m.snapshot = deviceSnapshot({})
    measure()
    draw()
    netCall("getHealth", {}, {}, invalid, "onHealth")
end sub

' The router drops the view: what it reads is no longer drawn.
function close() as dynamic
    netDropAll()
    return invalid
end function

sub onFocus()
    if m.top.hasFocus() then m.menu.setFocus(true)
end sub

sub onBack()
    m.top.navigate = { to: "back" }
end sub

' The bytes of the answers and artwork kept, for the rows that would drop them.
sub measure()
    m.library = troubleSize("cachefs:/")
    m.art = troubleSize(artDir())
end sub

' The bytes of the cache files, r- by name, in dir.
function troubleSize(dir as string) as integer
    fs = CreateObject("roFileSystem")
    total = 0
    for each f in ListDir(dir)
        if Left(f, 2) = "r-"
            stat = fs.Stat(dir + f)
            if stat <> invalid and stat.size <> invalid then total = total + stat.size
        end if
    end for
    return total
end function

' The server answers or it does not: only a reachable one can be told to
' load everything again.
sub onHealth(event as object)
    r = event.getData()
    m.online = r.ok
    if r.ok and Type(r.data) = "roAssociativeArray" and r.data.version <> invalid then m.serverVersion = r.data.version
    draw()
end sub

sub draw()
    me = m.global.me
    household = ""
    if me.household <> invalid then household = me.household.name
    d = {
        version: CreateObject("roAppInfo").GetVersion()
        server: serverShown(m.global.server)
        serverName: m.global.serverName
        serverVersion: m.serverVersion
        apiVersion: queueApiVersion()
        deviceName: me.device.name
        deviceId: me.device.id
        household: household
        profile: profileActive(me, m.global.profileId).name
        pending: m.global.queue.pending.Count()
        home: deviceAtHome()
        connection: troubleConnection(CreateObject("roDeviceInfo").GetConnectionType())
        snapshot: m.snapshot
        errors: m.global.recentErrors
    }
    m.details = troubleDetails(d)
    kid = profileActive(me, m.global.profileId).kind = enumAccounts().kid
    actions = troubleActions({ online: m.online, library: m.library, art: m.art, notes: m.notes, kid: kid })
    if m.busy
        for each a in actions
            a.disabled = true
        end for
    end if
    m.rows = troubleRows(m.details, actions)
    m.menu.start = m.menu.focused
    m.menu.options = m.rows
    if m.top.isInFocusChain() then m.menu.setFocus(true)
end sub

sub onChosen(event as object)
    key = m.rows[event.getData()].key
    if key = "send"
        send()
    else if key = "cache" or key = "reset"
        confirm(key)
    end if
end sub

sub send()
    body = troubleBody(m.details, m.snapshot, CreateObject("roAppInfo").GetVersion(), CreateObject("roDeviceInfo").GetOSVersion(), CreateObject("roDateTime").ToISOString())
    m.notes.send = { text: "Sending", error: false }
    draw()
    netCall("reportClientErrors", {}, {}, body, "onSent")
end sub

sub onSent(event as object)
    r = event.getData()
    if r.ok then m.notes.send = { text: "Sent to your server", error: false } else m.notes.send = { text: r.message, error: true }
    draw()
end sub

sub confirm(key as string)
    m.danger = key
    c = troubleConfirm(key, m.global.queue.pending.Count())
    d = CreateObject("roSGNode", "StandardMessageDialog")
    d.title = c.title
    d.message = c.message
    d.buttons = [c.button, "Cancel"]
    d.observeFieldScoped("buttonSelected", "onConfirmed")
    m.top.getScene().dialog = d
end sub

sub onConfirmed(event as object)
    m.top.getScene().dialog.close = true
    if event.getData() <> 0 then return
    m.busy = true
    m.notes = {}
    ' The writes still queued are dropped, never waited on.
    m.global.queue.command = { op: "drop" }
    if m.danger = "reset" then reset() else clearCache()
    draw()
end sub

' Everything kept from the server goes and is read again, signed in as
' before: a fresh Me, then Home.
sub clearCache()
    cacheClear("cachefs:/")
    cacheClear(artDir())
    sectionsForget()
    measure()
    netCall("getMe", {}, {}, invalid, "onMe")
end sub

sub onMe(event as object)
    r = event.getData()
    if r.ok
        m.global.me = r.data
        m.top.navigate = { to: "TabsView" }
        return
    end if
    m.busy = false
    m.notes.cache = { text: r.message, error: true }
    draw()
end sub

' A reachable server is told, and the device forgets itself either way.
sub reset()
    if troubleSignsOut(m.online)
        netCall("signOut", {}, {}, invalid, "onResetSignedOut")
    else
        onResetSignedOut()
    end if
end sub

sub onResetSignedOut()
    sessionReset()
    m.top.navigate = { to: "SignInView" }
end sub
