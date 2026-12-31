sub init()
    m.top.observeField("focusedChild", "uiRestore")
    m.global.observeFieldScoped("serverName", "brandUpdate")
    m.poll = uiTimer(linkPollSeconds(0), true, "onPoll")
    m.pollingId = invalid
    m.tick = uiTimer(1, true, "onTick")
    m.top.observeField("visible", "onVisible")
    m.public = ""
    m.open = invalid
    start()
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("serverName")
    netDropAll()
    return invalid
end function

sub start()
    m.link = invalid
    draw("Getting a code.")
    netCall("createDeviceLink", {}, {}, { deviceName: deviceName(), platform: "roku" }, "onCreated")
end sub

sub onCreated(event as object)
    r = event.getData()
    if not r.ok
        if r.status = 429
            draw(r.message)
        else
            draw("Couldn't get a code: " + r.message)
        end if
        return
    end if
    m.link = r.data
    m.expires = CreateObject("roDateTime")
    m.expires.FromISO8601String(r.data.expiresAt)
    draw("")
    m.failures = 0
    m.poll.duration = linkPollSeconds(0)
    m.poll.control = "start"
    m.tick.control = "start"
end sub

function secondsLeft() as integer
    now = CreateObject("roDateTime")
    return m.expires.AsSeconds() - now.AsSeconds()
end function

' status replaces the footer's waiting line: the code no longer waits, and
' its QR dims.
sub draw(status as string)
    uiClear(m.top)
    m.controls = {}
    m.rings = {}
    brandLogo(m.top)
    brandLabel(m.top, m.global.server, 150, 74, 1674)
    uiLabel(m.top, "Link this Roku", 64, true, "text", 192, 210)
    steps = [openStep(), "Sign in as an adult in your household", "Enter this code"]
    for i = 0 to 2
        y = 330 + i * 76
        uiShape(m.top, 28, 192, y, 52, 52, uiColor("raised"))
        n = uiLabel(m.top, (i + 1).ToStr(), 28, true, "text", 192, y)
        n.width = 52
        n.height = 52
        n.horizAlign = "center"
        n.vertAlign = "center"
        l = uiLabel(m.top, steps[i], 32, false, "sub", 268, y + 6)
        if i = 0 then m.open = l
    end for
    if m.link <> invalid
        parts = m.link.code.Split("-")
        code = uiLabel(m.top, parts[0], 128, true, "text", 268, 570)
        dash = uiLabel(m.top, "-", 128, true, "accent", 268 + code.boundingRect().width + 6, 570)
        uiLabel(m.top, parts[1], 128, true, "text", 268 + code.boundingRect().width + dash.boundingRect().width + 12, 570)
        qr = m.top.CreateChild("Poster")
        qr.translation = [1268, 250]
        qr.width = 460
        qr.height = 460
        ' The poll token rides in the query: a Poster cannot set headers.
        uiServerImage(qr, uiServerArt(apiRequest("getDeviceLinkQr", { linkId: m.link.id }, { token: m.link.pollToken }).path))
        if status <> "" then qr.opacity = 0.2
        if status = "" then status = "Waiting for approval. This code expires in " + formatClock(secondsLeft()) + "."
    end if
    m.status = uiLabel(m.top, status, 26, false, "dim", uiMargin(), 962)
    m.controls.again = uiButton(m.top, "again", "Get a new code", "s", 0, 0, true)
    m.controls.password = uiButton(m.top, "password", "Sign in with a password instead", "s", 0, 0, true)
    w = m.controls.again.boundingRect().width + 24 + m.controls.password.boundingRect().width
    uiRow([m.controls.again, m.controls.password], uiScreenWidth() - uiMargin() - w, 952, 24)
    m.layout = [["again", "password"]]
    m.current = invalid
    uiFocus("again")
end sub

function openStep() as string
    return "Scan the code, or open " + linkHost(m.global.server, m.public) + "/link"
end function

' The params arrive after init has drawn; publicUrl is the server's https
' publicUrl from the check that chose it.
sub onParams()
    m.public = ""
    p = m.top.params
    if p <> invalid and (Type(p.publicUrl) = "roString" or Type(p.publicUrl) = "String") then m.public = p.publicUrl
    if m.open <> invalid then m.open.text = openStep()
end sub

sub onTick()
    left = secondsLeft()
    if left > 0
        m.status.text = "Waiting for approval. This code expires in " + formatClock(left) + "."
    else
        stopTimers()
        draw("This code expired.")
    end if
end sub

' One poll at a time, even across a new code: a newer one would drop the
' answer that carries the token.
sub onPoll()
    if m.link = invalid or m.pollingId <> invalid then return
    m.pollingId = m.link.id
    netLoad("checked", { op: "pollDeviceLink", params: { linkId: m.link.id }, query: { token: m.link.pollToken }, reads: "link" }, "onPolled")
end sub

sub onPolled(event as object)
    r = event.getData()
    shown = invalid
    if m.link <> invalid then shown = m.link.id
    outcome = linkOutcome(shown, m.pollingId, r)
    m.pollingId = invalid
    if outcome = enumLinkOutcomes().stale then return
    if outcome = enumLinkOutcomes().wait
        if r.ok then m.failures = 0 else m.failures = m.failures + 1
        wait = linkPollSeconds(m.failures)
        if m.poll.duration <> wait and m.top.visible
            m.poll.duration = wait
            m.poll.control = "start"
        end if
        return
    end if
    stopTimers()
    if outcome = enumLinkOutcomes().signIn
        m.signIn = r.data.signIn
        kept = sessionSignedIn(m.global.server, m.signIn, "onTrusted")
        if kept = "saved" then signedIn()
        if kept = "refused" then draw(trustRefusedNotice())
    else if outcome = enumLinkOutcomes().denied
        draw("This code was turned down.")
    else if outcome = enumLinkOutcomes().mismatch
        draw(r.message)
    else
        draw("This code expired.")
    end if
end sub

sub onTrusted(event as object)
    r = event.getData()
    if sessionTrusted(r) then signedIn() else draw(r.message)
end sub

sub signedIn()
    m.global.me = m.signIn.me
    m.global.profileId = m.signIn.me.activeProfileId
    m.top.navigate = { to: "WhoView" }
end sub

sub stopTimers()
    m.poll.control = "stop"
    m.tick.control = "stop"
end sub

sub onVisible()
    if not m.top.visible then stopTimers()
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "OK" and m.current = "again"
        stopTimers()
        start()
        return true
    end if
    if key = "OK" or key = "back"
        stopTimers()
        if key = "OK" then m.top.navigate = { to: "SignInView", password: true } else m.top.navigate = { to: "SignInView" }
        return true
    end if
    return uiArrow(key)
end function
