sub init()
    m.top.observeField("focusedChild", "uiRestore")
    ' server is the address as entered. base is "" until a check chooses
    ' it, and nothing but that check's health probes goes to it before.
    m.values = { server: serverShown(m.global.server), email: "", password: "" }
    m.base = ""
    m.found = invalid
    m.chooser = false
    m.checking = false
    m.signingIn = false
    m.failed = ""
    m.offer = invalid
    m.askedEmail = false
    m.message = ""
    m.homes = []
    ' The https base of each found server, by its address, that the
    ' chooser shows in its place.
    m.publics = {}
    m.public = ""
    if m.values.server = "" and m.global.servers.Count() > 0 then adopt(m.global.servers[0])
    findPublics()
    m.global.observeFieldScoped("servers", "onServers")
    m.global.observeFieldScoped("serverName", "draw")
    chooser()
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("servers")
    m.global.unobserveFieldScoped("serverName")
    netDropAll()
    return invalid
end function

' The params arrive after init has drawn the chooser; password opens the
' form for the server already chosen.
sub onParams()
    if m.top.params.password = true then form()
end sub

' Prefills Server with what answered first, unless the viewer typed one,
' and lists what answered on the chooser.
sub onServers()
    findPublics()
    if m.values.server = "" and m.global.servers.Count() > 0 then adopt(m.global.servers[0])
    if m.chooser and m.offer = invalid and m.homes.Count() = 0 then chooser(true)
end sub

sub findPublics()
    addresses = []
    for each s in m.global.servers
        addresses.Push(s.address)
    end for
    if addresses.Count() > 0 then netLoad("publics", { addresses: addresses }, "onPublics")
end sub

sub onPublics(event as object)
    r = event.getData()
    if not r.ok then return
    m.publics = r.data.publics
    if m.chooser and m.offer = invalid and m.homes.Count() = 0 then chooser(true)
end sub

' A server that answered discovery is checked like a typed address.
sub adopt(server as object)
    m.values.server = server.address
    m.found = server
    m.base = ""
end sub

sub draw()
    if m.homes.Count() > 0
        homes()
    else if m.offer <> invalid
        warning()
    else if m.chooser
        chooser()
    else
        form()
    end if
end sub

' The base the address on screen stands for: the one chosen, or the one
' kept from before while its address is still the one entered.
function shownBase() as string
    if m.base = "" and serverShown(m.global.server) = m.values.server then return m.global.server
    return m.base
end function

' prefix is the scheme the value is reached by, red for plain HTTP.
function field(id as string, label as string, value as string, hint as string, y as integer, placeholder as string, prefix = "" as string, w = 820 as integer) as object
    f = uiPanel(m.top, id, 16, 192, y, w, 104)
    uiLabel(f, label, 24, false, "dim", 28, 14)
    if value = ""
        uiLabel(f, placeholder, 32, false, "dim", 28, 46)
    else
        x = 28
        if prefix <> ""
            scheme = uiLabel(f, prefix, 32, false, uiPick(serverPlain(prefix), "bad", "dim"), x, 46)
            x = x + scheme.boundingRect().width
        end if
        uiLabel(f, value, 32, true, "text", x, 46).width = w - 232 - x
    end if
    if hint <> ""
        h = uiLabel(f, hint, 24, false, "dim", 0, 0)
        h.width = w - 28
        h.height = 104
        h.horizAlign = "right"
        h.vertAlign = "center"
    end if
    return f
end function

sub form()
    m.chooser = false
    keep = m.current
    uiClear(m.top)
    m.controls = {}
    m.rings = {}
    brandLogo(m.top)
    shown = shownBase()
    brandLabel(m.top, shown, 150, 74, 1674)
    heading = uiLabel(m.top, "Sign in to " + brandName(shown, m.global.server, m.global.serverName), 64, true, "text", 192, 200)
    heading.width = 900
    if m.found = invalid
        field("server", "Server", m.values.server, "", 306, "Choose your server", uiPick(serverPlain(shown), "http://", "https://"))
    else if m.base = ""
        ' Its address is the plain HTTP one it answered from, port and all.
        field("server", "Server", m.found.name, "Found on your network", 306, "")
    else
        field("server", "Server", m.values.server, "Found on your network", 306, "", uiPick(serverPlain(shown), "http://", "https://"))
    end if
    emailHint = ""
    if m.emailFromRoku = true then emailHint = "From your Roku account"
    field("email", "Email", m.values.email, emailHint, 432, "Enter your email")
    dots = ""
    for i = 1 to Len(m.values.password)
        dots = dots + "•"
    end for
    field("password", "Password", dots, "", 558, "Enter your password")
    m.controls.signin = uiButton(m.top, "signin", "Sign in", "p", 192, 690)
    m.controls.code = uiButton(m.top, "code", "Use a code instead", "s", 0, 690)
    uiRow([m.controls.signin, m.controls.code], 192, 690, 24)
    if m.checking
        uiLabel(m.top, "Checking " + m.address.host + "…", 26, false, "dim", 192, 790, 820)
    else if m.signingIn
        uiLabel(m.top, "Signing in…", 26, false, "dim", 192, 790, 820)
    else if m.message <> ""
        uiLabel(m.top, m.message, 26, false, "bad", 192, 790, 820)
    else if serverPlain(shown)
        uiLabel(m.top, "Not encrypted. Use it only on a network you trust.", 26, false, "bad", 192, 790, 820)
    end if
    uiShape(m.top, 16, 1132, 332, 596, 300, uiColor("card"))
    uiLabel(m.top, "Easier than the arrow keys", 30, true, "text", 1172, 368)
    uiLabel(m.top, "Press the microphone button on your remote and say each character.", 26, false, "sub", 1172, 418, 516)
    uiLabel(m.top, "Or open the Roku app on your phone and type with its keyboard.", 26, false, "sub", 1172, 518, 516)
    m.layout = [["server"], ["email"], ["password"], ["signin", "code"]]
    if keep = invalid or m.controls[keep] = invalid
        keep = "password"
        if m.values.email = "" then keep = "email"
        if m.values.server = "" then keep = "server"
    end if
    m.current = invalid
    uiFocus(keep)
end sub

' The server chooser: what answered discovery, an address, or a new
' search; and the check of the one picked, with what to do when it fails.
' The keyboard cannot hold a fixed https://, so the address row does.
' A found server shows the public address it will be reached at. keep
' holds the focus where it was.
sub chooser(keep = false as boolean)
    was = m.current
    m.chooser = true
    uiClear(m.top)
    m.controls = {}
    m.rings = {}
    brandLogo(m.top)
    shown = shownBase()
    brandLabel(m.top, shown, 150, 74, 1674)
    uiLabel(m.top, "Choose your server", 64, true, "text", 192, 200)
    servers = m.global.servers
    m.layout = []
    if servers.Count() = 0
        uiLabel(m.top, "No server answered on this network.", 28, false, "dim", 192, 300)
    else
        uiLabel(m.top, "Rabbit Ears servers found on this network.", 28, false, "dim", 192, 300)
    end if
    y = 380
    for i = 0 to servers.Count() - 1
        id = "s" + i.ToStr()
        p = uiPanel(m.top, id, 16, 192, y, 900, 120)
        uiImage(p, "brand.png", 32, 34, 52, 52)
        uiLabel(p, servers[i].name, 34, true, "text", 112, 18)
        public = m.publics[servers[i].address]
        if public <> invalid
            detail = serverShown(public) + " · on this network"
        else
            detail = servers[i].address.Split(":")[0] + " · on this network"
            if apiServerBase(servers[i].address) = m.global.server then detail = detail + " · not encrypted"
        end if
        uiLabel(p, detail, 26, false, "dim", 112, 66)
        m.layout.Push([id])
        y = y + 148
    end for
    typed = m.values.server <> "" and m.found = invalid
    buttons = [["again", "Search again"]]
    if typed or servers.Count() = 0
        field("address", "Server address", uiPick(typed, m.values.server, ""), "", y, "https://media.example.com", uiPick(serverPlain(shown), "http://", "https://"), 900)
        m.layout.Push(["address"])
        y = y + 132
    else if m.failed = ""
        buttons.Unshift(["address", "Enter an address"])
    end if
    if m.checking
        uiLabel(m.top, "Checking " + m.address.host + "…", 26, false, "dim", 192, y, 900)
        y = y + 60
    else if m.failed <> ""
        host = ""
        if m.address <> invalid then host = m.address.host
        why = uiLabel(m.top, serverSentence(m.failed, host), 26, false, "bad", 192, y, 900)
        y = y + why.boundingRect().height + 28
        buttons.Unshift(["change", "Change the address"])
        if serverRetries(m.failed) then buttons.Unshift(["retry", "Try again"])
    end if
    nodes = []
    ids = []
    for each b in buttons
        m.controls[b[0]] = uiButton(m.top, b[0], b[1], "s", 0, 0)
        nodes.Push(m.controls[b[0]])
        ids.Push(b[0])
    end for
    uiRow(nodes, 192, y + 8, 24)
    m.layout.Push(ids)
    m.current = invalid
    if serverRetries(m.failed)
        uiFocus("retry")
    else if m.failed <> ""
        uiFocus("change")
    else if keep and was <> invalid and m.controls[was] <> invalid
        uiFocus(was)
    else
        uiFocus(m.layout[0][0])
    end if
end sub

' Asked once for a server, however it was reached, before anything goes to
' it over plain HTTP.
sub warning()
    uiClear(m.top)
    m.controls = {}
    m.rings = {}
    brandLogo(m.top)
    name = brandName(m.offer, m.offer, m.name)
    brand = uiLabel(m.top, name, 30, true, "text", 150, 74)
    uiLabel(m.top, "Not encrypted", 26, false, "bad", 174 + brand.boundingRect().width, 78)
    uiLabel(m.top, "This connection isn't encrypted", 64, true, "text", 192, 200)
    uiLabel(m.top, name + " at " + m.address.host + " answers only over plain HTTP. Anyone on this network could read your password and see what you watch.", 32, false, "sub", 192, 310, 1100)
    m.controls.back = uiButton(m.top, "back", "Go back", "p", 0, 0)
    m.controls.insecure = uiButton(m.top, "insecure", "Connect without encryption", "s", 0, 0)
    uiRow([m.controls.back, m.controls.insecure], 192, 470, 24)
    m.layout = [["back", "insecure"]]
    m.current = invalid
    uiFocus("back")
end sub

' Which household is this Roku in, for an adult in more than one: picking
' a row continues, with the focus first on theirs.
sub homes()
    uiClear(m.top)
    m.controls = {}
    m.rings = {}
    brandLogo(m.top)
    brandLabel(m.top, m.global.server, 150, 74, 1674)
    uiLabel(m.top, "Which household is this Roku in?", 64, true, "text", 192, 200)
    m.layout = []
    y = 300
    for i = 0 to m.homes.Count() - 1
        id = "h" + i.ToStr()
        p = uiPanel(m.top, id, 16, 192, y, 900, 120)
        uiLabel(p, m.homes[i].name, 34, true, "text", 34, 18)
        uiLabel(p, m.homes[i].label, 26, false, "dim", 34, 66)
        m.layout.Push([id])
        y = y + 148
    end for
    if m.message <> "" then uiLabel(m.top, m.message, 26, false, "bad", 192, y, 820)
    uiLabel(m.top, "Your choice will be remembered on this Roku.", 26, false, "dim", 192, y + 60)
    keep = m.current
    if keep = invalid or m.controls[keep] = invalid then keep = "h0"
    m.current = invalid
    uiFocus(keep)
end sub

sub onSelect(id as string)
    if m.homes.Count() > 0
        move = householdMove(m.homes, id.Mid(1).ToInt())
        if move = invalid
            m.top.navigate = { to: "WhoView" }
        else
            netCall("moveDevice", {}, {}, move, "onMoved")
        end if
    else if id = "server"
        chooser()
    else if id = "email"
        if not m.askedEmail
            ' Roku asks the viewer before it shares the account's email.
            m.askedEmail = true
            m.store = CreateObject("roSGNode", "ChannelStore")
            m.store.requestedUserData = "email"
            m.store.observeFieldScoped("userData", "onUserData")
            m.store.command = "getUserData"
        else
            m.editing = "email"
            uiKeyboard("Email", m.values.email, false, "onKeyboard")
        end if
    else if id = "password"
        m.editing = "password"
        uiKeyboard("Password", "", true, "onKeyboard")
    else if id = "signin"
        signIn()
    else if id = "code"
        if m.values.server = ""
            m.message = "Choose your server first."
            form()
        else
            link()
        end if
    else if id = "address" or id = "change"
        m.editing = "server"
        uiKeyboard("Server address", m.values.server, false, "onKeyboard")
    else if id = "retry"
        check(m.after)
    else if id = "back"
        m.offer = invalid
        chooser()
    else if id = "insecure"
        base = m.offer
        m.offer = invalid
        choose(base, "")
    else if id = "again"
        if m.search <> invalid and m.search.state = "run" then return
        m.search = CreateObject("roSGNode", "DiscoveryTask")
        m.search.observeFieldScoped("servers", "onSearch")
        m.search.control = "run"
    else
        adopt(m.global.servers[id.Mid(1).ToInt()])
        check("")
    end if
end sub

' Checks the address entered before anything else goes to it, then does
' what was asked of it: "signin" for the form, anything else a link code.
sub check(after as string)
    m.after = after
    m.base = ""
    m.failed = ""
    m.message = ""
    m.name = ""
    m.replies = []
    m.public = ""
    m.publicReply = ""
    m.address = serverAddress(m.values.server)
    if m.address = invalid
        m.failed = "invalid"
        chooser()
        return
    end if
    m.values.server = serverText(m.address)
    ask()
    draw()
end sub

sub ask()
    move = serverCheck(m.address, m.global.server, m.replies)
    if move.base <> invalid and m.found <> invalid then move = serverMove(move, m.public, m.global.server, m.publicReply)
    m.checking = move.probe <> invalid
    if m.checking
        m.probing = move.probe
        netLoad("probe", { base: move.probe, trust: move.trust }, "onProbe")
    else if move.fail <> invalid
        m.failed = move.fail
        ' A failure once the found address answered is the public one's.
        if m.publicReply <> "" then m.address = serverAddress(m.public)
        chooser()
    else if move.warn
        m.offer = move.base
        warning()
    else
        choose(move.base, move.trust)
    end if
end sub

sub onProbe(event as object)
    r = event.getData()
    reply = serverReply(r)
    if m.probing = m.public
        m.publicReply = reply
    else
        if reply = "ok"
            m.name = serverTitle(r.data)
            m.public = serverPublic(r.data)
        end if
        m.replies.Push(reply)
    end if
    ask()
end sub

' From here the app talks to base in mode trust, under the name its health
' gave.
sub choose(base as string, trust as string)
    m.base = base
    m.values.server = serverShown(base)
    sessionUse(base, "")
    m.global.trust = trust
    if m.name <> "" then m.global.serverName = m.name
    if m.after <> "signin"
        link()
        return
    end if
    signIn()
end sub

sub link()
    if m.base = ""
        check("code")
        return
    end if
    markDiscovered()
    m.top.navigate = { to: "LinkView", publicUrl: m.public }
end sub

' onServers redraws the chooser with what answered.
sub onSearch(event as object)
    m.global.servers = event.getData()
end sub

sub onUserData(event as object)
    data = event.getData()
    if data <> invalid and data.email <> invalid and data.email <> ""
        m.values.email = data.email
        m.emailFromRoku = true
        m.current = "password"
        form()
    else
        m.editing = "email"
        uiKeyboard("Email", m.values.email, false, "onKeyboard")
    end if
end sub

sub onKeyboard(event as object)
    d = m.top.getScene().dialog
    d.close = true
    if event.getData() <> 0 then return
    if m.editing = "password" then m.values.password = d.text else m.values[m.editing] = d.text.Trim()
    if m.editing = "email" then m.emailFromRoku = false
    if m.editing = "server"
        m.found = invalid
        check("")
        return
    else if m.editing = "email"
        m.current = "password"
    else
        m.current = "signin"
    end if
    form()
end sub

sub signIn()
    if m.signingIn then return
    if m.values.server = "" or m.values.email = "" or m.values.password = ""
        m.message = "Fill in all three fields."
        form()
        return
    end if
    if m.base = ""
        check("signin")
        return
    end if
    m.signingIn = true
    form()
    netLoad("checked", { op: "signIn", params: {}, query: {}, body: { email: m.values.email, password: m.values.password, deviceName: deviceName(), platform: "roku" }, reads: "signIn" }, "onSignedIn")
end sub

sub onSignedIn(event as object)
    m.signingIn = false
    r = event.getData()
    if r.ok
        m.values.password = ""
        m.signIn = r.data
        markDiscovered()
        kept = sessionSignedIn(m.base, r.data, "onTrusted")
        ' Still signing in until the trust check answers.
        m.signingIn = kept = "checking"
        if kept = "saved" then signedIn()
        if kept = "refused"
            m.message = trustRefusedNotice()
            form()
        end if
        return
    end if
    if r.status = 401 or r.status = 403
        m.message = "Email or password is wrong."
    else if r.code = enumAppErrors().network
        m.message = serverUnreachable(m.values.server)
    else
        m.message = r.message
    end if
    form()
end sub

sub onTrusted(event as object)
    m.signingIn = false
    r = event.getData()
    if sessionTrusted(r)
        signedIn()
    else
        m.message = r.message
        form()
    end if
end sub

sub signedIn()
    m.global.me = m.signIn.me
    m.global.profileId = m.signIn.me.activeProfileId
    m.homes = householdChoices(m.signIn)
    if m.homes.Count() > 0
        m.message = ""
        m.current = invalid
        homes()
    else
        m.top.navigate = { to: "WhoView" }
    end if
end sub

' The device is in the other household now, so its profiles come anew.
sub onMoved(event as object)
    r = event.getData()
    if r.ok
        netLoad("checked", { op: "getMe", params: {}, query: {}, reads: "me" }, "onMe")
    else
        homeFailed(r)
    end if
end sub

sub onMe(event as object)
    r = event.getData()
    if not r.ok
        homeFailed(r)
        return
    end if
    m.global.me = r.data
    m.global.profileId = r.data.activeProfileId
    m.top.navigate = { to: "WhoView" }
end sub

sub homeFailed(r as object)
    m.message = r.message
    if r.code = enumAppErrors().network then m.message = serverUnreachable(m.values.server)
    homes()
end sub

' A found server reached at its public address is still on this network.
sub markDiscovered()
    if m.found <> invalid or discoveryFound(m.base, m.global.servers) then m.global.discovered = true
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.checking
        ' Back gives up on a check in flight; no other key acts until it ends.
        if key <> "back" then return true
        netDrop("onProbe")
        m.checking = false
        draw()
        return true
    end if
    if key = "OK" and m.current <> invalid
        onSelect(m.current)
        return true
    end if
    if key = "back" and m.offer <> invalid
        onSelect("back")
        return true
    end if
    if key = "back" and not m.chooser and m.homes.Count() = 0
        chooser()
        return true
    end if
    return uiArrow(key)
end function
