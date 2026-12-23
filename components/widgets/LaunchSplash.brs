' Animation nodes move the splash, so the render thread runs them while
' the screen beneath is built; BrightScript runs only per report and tick.
sub init()
    m.pace = launchPace()
    m.clock = CreateObject("roTimespan")
    m.state = launchSplash([], 0)
    m.slot = 50
    m.shown = -1
    m.redraw = false
    m.top.id = "launchSplash"
    uiRect(m.top, 0, 0, uiScreenWidth(), uiScreenHeight(), uiColor("ground"))
    ' Never faded, so Roku's own splash hands over without a jump.
    logo = launchLogo()
    uiImage(m.top, "logo.png", logo.x, logo.y, logo.w, logo.h)
    m.details = m.top.CreateChild("Group")
    m.details.id = "launchDetails"
    m.details.opacity = 0
    name = uiLabel(m.details, "Rabbit Ears", 48, true, "text", 0, 676)
    name.width = uiScreenWidth()
    name.horizAlign = "center"
    m.server = m.details.CreateChild("Group")
    ' As wide as the longest label, so a row coming or going moves none sideways.
    probe = uiLabel(m.top, "", 30, false, "text", 0, 0)
    w = 0
    for each stage in launchLabels()
        probe.text = launchLabels()[stage]
        if probe.boundingRect().width > w then w = probe.boundingRect().width
    end for
    m.top.removeChild(probe)
    w = 46 + Int(w)
    clip = m.details.CreateChild("Group")
    clip.translation = [(uiScreenWidth() - w) \ 2, 808]
    clip.clippingRect = [0, 0, w, 3 * m.slot]
    m.list = clip.CreateChild("Group")
    m.list.id = "launchList"
    m.rows = m.list.CreateChild("Group")
    m.spin = uiImage(m.list, "lucide-loader-circle.png", 0, 0, 28, 28, uiColor("accent"))
    m.spin.id = "launchSpin"
    m.spin.scaleRotateCenter = [14, 14]
    m.turn = animate(800, "linear")
    m.turn.repeat = true
    interpolate(m.turn, "FloatFieldInterpolator", "launchSpin.rotation", 0.0, -6.2832)
    m.timer = uiTimer(1, false, "advance")
    m.top.observeField("focusedChild", "onFocus")
    m.global.observeFieldScoped("serverName", "drawServer")
    draw(false)
    fadeIn = animate(m.pace.fadeIn, "outQuad")
    interpolate(fadeIn, "FloatFieldInterpolator", "launchDetails.opacity", 0.0, 1.0)
    fadeIn.control = "start"
    say("up")
end sub

' Keys stop here while it covers, but for Back, which the scene takes as
' it would without the splash.
function onKeyEvent(key as string, press as boolean) as boolean
    return not press or key <> "back"
end function

' A view beneath that takes focus while the splash covers hands it back.
sub onFocus()
    if m.state.covering and not m.top.hasFocus() then m.top.setFocus(true)
end sub

sub onStages()
    m.state = launchSplash(m.top.stages, m.clock.TotalMilliseconds())
    draw(false)
    advance()
end sub

sub onBegin()
    if not launchBegin(m.state, m.top.begin, m.clock.TotalMilliseconds()) then return
    say("began " + m.top.begin)
    draw(false)
    advance()
end sub

sub onHandOff()
    if not launchHandOff(m.state) then return
    say("handed off")
    draw(false)
    advance()
end sub

' Ticks and lifts as they come due, then waits on the timer, or on the
' launch's next report.
sub advance()
    m.timer.control = "stop"
    now = m.clock.TotalMilliseconds()
    r = launchStep(m.state, now, m.pace)
    for each what in r.did
        say(what)
    end for
    if not m.state.covering
        lift()
        return
    end if
    if r.did.Count() > 0 then draw(true)
    if r.at < 0 then return
    m.timer.duration = (r.at - now) / 1000
    m.timer.control = "start"
end sub

' Three slots: the last row done, the current one and the next; with
' slide, the rows move up into them from where they were. A report during a
' slide is drawn once it ends, so the slide never jumps.
sub draw(slide as boolean)
    if not slide and m.slide <> invalid and m.slide.state = "running"
        m.redraw = true
        return
    end if
    m.redraw = false
    rows = m.state.rows
    current = launchCurrent(m.state)
    was = m.shown
    m.shown = current
    m.server.visible = rows.Count() > 0
    if m.server.visible and m.server.getChildCount() = 0 then drawServer()
    if m.slide <> invalid
        m.slide.control = "stop"
        m.top.removeChild(m.slide)
        m.slide = invalid
    end if
    if slide
        m.slide = animate(m.pace.slide, "inOutQuad")
        m.slide.observeFieldScoped("state", "onSlid")
        interpolate(m.slide, "Vector2DFieldInterpolator", "launchList.translation", m.list.translation, [0, m.slot * (1 - current)])
    else
        m.list.translation = [0, m.slot * (1 - current)]
    end if
    uiClear(m.rows)
    for i = 0 to rows.Count() - 1
        g = m.rows.CreateChild("Group")
        g.id = "launchRow" + i.ToStr()
        g.translation = [0, i * m.slot]
        g.opacity = launchShade(i, current)
        if slide
            g.opacity = launchShade(i, was)
            interpolate(m.slide, "FloatFieldInterpolator", g.id + ".opacity", g.opacity, launchShade(i, current))
        end if
        if i < m.state.ticked
            uiImage(g, "lucide-circle-filled.png", 0, 11, 28, 28, uiColor("accent"))
            uiImage(g, "lucide-check.png", 0, 11, 28, 28, uiColor("ground"))
        else
            uiImage(g, "lucide-circle-28.png", 0, 11, 28, 28, uiColor("dim"))
        end if
        l = uiLabel(g, launchLabels()[rows[i].stage], 30, false, "text", 46, 0)
        l.height = m.slot
        l.vertAlign = "center"
    end for
    spinning = current >= m.state.ticked
    m.spin.translation = [0, current * m.slot + 11]
    m.spin.visible = spinning
    if spinning and m.turn.state <> "running" then m.turn.control = "start"
    if not spinning then m.turn.control = "stop"
    if slide then m.slide.control = "start"
end sub

sub onSlid(event as object)
    if event.getData() = "stopped" and m.redraw then draw(false)
end sub

' The server's name, or its address while it has none, after a lock: green
' and closed over https, red and open over plain http.
sub drawServer()
    uiClear(m.server)
    plain = serverPlain(m.global.server)
    name = m.global.serverName.Trim()
    if name = "" then name = serverShown(m.global.server)
    uiImage(m.server, uiPick(plain, "lucide-lock-open-filled.png", "lucide-lock-filled.png"), 0, 4, 28, 28, uiColor(uiPick(plain, "bad", "ok")))
    l = uiLabel(m.server, name, 28, false, "sub", 40, 0)
    if l.boundingRect().width > 1100 then l.width = 1100
    m.server.translation = [(uiScreenWidth() - 40 - Int(l.boundingRect().width)) \ 2, 748]
end sub

sub lift()
    m.top.lifted = true
    fade = animate(m.pace.fadeOut, "outQuad")
    interpolate(fade, "FloatFieldInterpolator", "launchSplash.opacity", 1.0, 0.0)
    fade.observeFieldScoped("state", "onFaded")
    fade.control = "start"
end sub

sub onFaded(event as object)
    if event.getData() <> "stopped" then return
    m.turn.control = "stop"
    m.global.unobserveFieldScoped("serverName")
    m.top.getParent().removeChild(m.top)
end sub

function animate(ms as integer, ease as string) as object
    a = m.top.CreateChild("Animation")
    a.duration = ms / 1000
    a.easeFunction = ease
    return a
end function

sub interpolate(animation as object, kind as string, field as string, from as dynamic, upTo as dynamic)
    lerp = animation.CreateChild(kind)
    lerp.fieldToInterp = field
    lerp.key = [0.0, 1.0]
    lerp.keyValue = [from, upTo]
end sub

' One console line per event, with the time since the splash went up, for
' tuning launchPace against a real launch.
sub say(what as string)
    ' bs:disable-next-line: LINT3012
    print "launch " + what + " at " + m.clock.TotalMilliseconds().ToStr() + " ms"
end sub
