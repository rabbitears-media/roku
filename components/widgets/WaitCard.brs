sub init()
    m.top.id = "waitCard"
    m.card = m.top.CreateChild("Group")
    m.fade = uiTimer(0.5, false, "onTicked")
end sub

' The rows centered in the screen, a spinner turning on each that loads.
sub draw()
    uiClear(m.card)
    if m.turn <> invalid
        m.turn.control = "stop"
        m.top.removeChild(m.turn)
        m.turn = invalid
    end if
    rows = m.top.rows
    h = 170 + rows.Count() * 56 + 48
    m.card.translation = [(uiScreenWidth() - 820) \ 2, (uiScreenHeight() - h) \ 2]
    uiShape(m.card, 28, 0, 0, 820, h, uiColor("raised"))
    uiLabel(m.card, "Waiting for everyone", 40, true, "text", 48, 44)
    uiLabel(m.card, "Playback starts when everyone is ready.", 28, false, "sub", 48, 100)
    for i = 0 to rows.Count() - 1
        r = rows[i]
        g = m.card.CreateChild("Group")
        g.translation = [48, 170 + i * 56]
        if r.dim then g.opacity = 0.45
        if r.mark = "ready"
            uiImage(g, "lucide-circle-filled.png", 0, 14, 28, 28, uiColor("accent"))
            uiImage(g, "lucide-check.png", 0, 14, 28, 28, uiColor("ground"))
        else
            uiImage(g, "lucide-circle-28.png", 0, 14, 28, 28, uiColor("dim"))
            if r.mark = "spin"
                spin = uiImage(g, "lucide-loader-circle.png", 0, 14, 28, 28, uiColor("accent"))
                spin.id = "waitSpin" + i.ToStr()
                spin.scaleRotateCenter = [14, 14]
                spinner(spin.id)
            end if
        end if
        name = uiLabel(g, r.text, 30, false, "text", 48, 0)
        name.height = 56
        name.vertAlign = "center"
        name.maxLines = 1
        if name.boundingRect().width > 400 then name.width = 400
        detail = uiLabel(g, r.detail, 30, false, "dim", 48 + Int(name.boundingRect().width) + 16, 0)
        detail.height = 56
        detail.vertAlign = "center"
    end for
    if m.turn <> invalid then m.turn.control = "start"
end sub

' One animation turns every spinner, so a redraw replaces it whole.
sub spinner(id as string)
    if m.turn = invalid
        m.turn = m.top.CreateChild("Animation")
        m.turn.duration = 0.8
        m.turn.repeat = true
        m.turn.easeFunction = "linear"
    end if
    lerp = m.turn.CreateChild("FloatFieldInterpolator")
    lerp.fieldToInterp = id + ".rotation"
    lerp.key = [0.0, 1.0]
    lerp.keyValue = [0.0, -6.2832]
end sub

' Everyone is ready: the rows stay ticked for half a second, then the card
' fades while playback, which never waits on it, is under way.
sub onFinish()
    m.fade.control = "start"
end sub

sub onTicked()
    out = m.top.CreateChild("Animation")
    out.duration = 0.5
    out.easeFunction = "outQuad"
    lerp = out.CreateChild("FloatFieldInterpolator")
    lerp.fieldToInterp = "waitCard.opacity"
    lerp.key = [0.0, 1.0]
    lerp.keyValue = [1.0, 0.0]
    out.observeFieldScoped("state", "onFaded")
    out.control = "start"
end sub

sub onFaded(event as object)
    if event.getData() <> "stopped" then return
    if m.top.getParent() <> invalid then m.top.getParent().removeChild(m.top)
end sub
