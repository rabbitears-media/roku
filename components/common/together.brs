' Watch together on Movie, Episode and Video details: More's Watch together,
' Join or Leave, the lobby, or the in-sync chip. The view calls
' togetherStart when it draws its title, lays out its button row with
' togetherRow, hands OK to togetherSelect, plays with togetherPlay, and
' defines redraw(), which a change of stage calls. It asks as it opens,
' as it shows again and on each live watch_together event until this TV is
' in one, then holds a poll for each change; any member's Play together
' opens the player here.

sub togetherStart(item as object)
    ' A redraw clears the view's children, the timer with them; it goes back.
    if m.tgTimer <> invalid and m.tgTimer.getParent() = invalid
        m.top.appendChild(m.tgTimer)
        togetherPace()
    end if
    if m.tgItem <> invalid then return
    m.tgItem = item
    m.tg = invalid
    m.tgKey = "none"
    m.tgSince = CreateObject("roTimespan")
    m.tgBusy = false
    ' The view's own child, so it goes with the view; a popped view stops it.
    m.tgTimer = uiTimer(1, true, "togetherTick")
    m.global.observeFieldScoped("live", "togetherHeard")
    m.top.observeFieldScoped("visible", "togetherShown")
    togetherPoll()
end sub

' Covered, the view stops asking; shown again, it asks what it missed.
sub togetherShown()
    togetherPace()
    if m.top.visible then togetherPoll()
end sub

' The timer runs only while the view shows and this TV is in its Watch
' together, keeping a poll held for each change; any other is heard of by
' the live events.
sub togetherPace()
    if m.top.visible and togetherMine() then m.tgTimer.control = "start" else m.tgTimer.control = "stop"
end sub

' One opened or ended shows as the server says so, not at the next poll.
sub togetherHeard()
    if m.top.getParent() = invalid
        m.global.unobserveFieldScoped("live")
    else if m.top.visible and not togetherMine() and liveNames(m.global.live.events, "watch_together")
        togetherPoll()
    end if
end sub

' What the router leaves for a view it drops or covers: this TV's Watch
' together, once. The view forgets it, and an answer already in flight is
' ignored, so it does not reappear.
function togetherHeld() as dynamic
    n = togetherLeaving(m.tg, m.global.profileId)
    if n = invalid then return invalid
    m.tg = invalid
    m.tgAsk = "left"
    togetherPace()
    return n
end function

function togetherMine() as boolean
    return m.tg <> invalid and togetherMember(m.tg, m.global.profileId) <> invalid
end function

' A popped view stops; one under the player waits, since the player
' follows the Watch together itself.
sub togetherTick()
    if m.top.getParent() = invalid
        m.tgTimer.control = "stop"
        return
    end if
    if m.top.visible and togetherMine() then togetherPoll()
end sub

sub togetherPoll()
    if m.tgBusy then return
    if togetherMine()
        togetherAsk("one", "getWatchTogether", { watchTogetherId: m.tg.id }, { "afterVersion": m.tg.version })
    else
        togetherAsk("list", "listWatchTogethers", {}, { itemId: m.tgItem.id })
    end if
end sub

' One request at a time: an action replaces a poll in flight, whose answer
' is then never read.
sub togetherAsk(kind as string, op as string, params as object, query as object, body = invalid as dynamic)
    m.tgBusy = true
    m.tgAsk = kind
    netCall(op, params, query, body, "onTogether")
end sub

sub onTogether(event as object)
    m.tgBusy = false
    r = event.getData()
    ask = m.tgAsk
    if r.ok
        if ask = "list" then togetherTake(togetherPick(r.data.items, m.global.profileId))
        if ask = "one" or ask = "act" then togetherTake(r.data)
        if ask = "start" then togetherStarted(r.data)
        if ask = "gone" then togetherTake(invalid)
    else if ask = "one" and r.status = 404
        togetherTake(invalid)
    else if ask = "act" or ask = "gone" or ask = "start"
        d = CreateObject("roSGNode", "StandardMessageDialog")
        d.title = "Watch Together"
        d.message = [r.message]
        d.buttons = ["OK"]
        d.observeFieldScoped("buttonSelected", "onTogetherClosed")
        m.top.getScene().dialog = d
    end if
end sub

sub onTogetherClosed()
    m.top.getScene().dialog.close = true
end sub

' A new stage redraws the view, moving focus off a control it removed.
sub togetherTake(now as dynamic)
    if now <> invalid and now.status = enumTogether().ended then now = invalid
    if now <> invalid and togetherStale(m.tg, now) then return
    was = m.tg
    m.tg = now
    togetherPace()
    m.tgSince.Mark()
    ' Not while the player is on top: a held poll may answer then.
    if now <> invalid and togetherStarts(was, now, m.global.profileId) and m.top.visible then togetherOpen(invalid)
    stage = togetherStage(now, m.global.profileId)
    key = stage
    if now <> invalid
        key = key + now.id.ToStr()
        for each x in now.members
            key = key + "," + x.name + x.deviceName
        end for
    end if
    if key = m.tgKey then return
    m.tgKey = key
    redraw()
end sub

function togetherButton(id as string, text as string, kind as string, icon as string) as object
    b = uiButton(m.top, id, text, kind, 0, 0, false, icon)
    m.controls[id] = b
    return b
end function

' Lays out the view's button row, row[0] its Play, then the buttons of
' after and More, whose menu is target's, the title's More menu as
' itemMenuPage gives it; the lobby's rows replace its Watch together row
' by the stage this TV is at. The part after Play goes on a line of its own
' when the row would pass the right margin, under the lobby while this TV
' waits in one. m.layout[0] holds the row's ids. Answers how far the content
' below moves down.
function togetherRow(row as object, x as integer, y as integer, width as integer, after = [] as object, target = {} as object) as integer
    me = m.global.profileId
    stage = togetherStage(m.tg, me)
    part = []
    ids = []
    for each b in after
        part.Push(b)
        ids.Push(b.id)
    end for
    if stage <> "none" and stage <> "join" then row[0].text = "Play together"
    m.moreTarget = target
    m.moreTarget.act = togetherMore
    part.Push(togetherButton("more", "", "s", "lucide-ellipsis.png"))
    ids.Push("more")
    if stage = "joined" then part.Push(uiChip(m.top, togetherSync(m.tg, me), "ok", "lucide-users.png", 76, 30))
    extra = 0
    if stage = "lobby"
        extra = togetherLobby(x, y, width) + 32
        y = y + extra
    end if
    uiRow(row, x, y, 24)
    last = row[row.Count() - 1]
    right = last.translation[0] + last.boundingRect().width
    w = 0
    for each n in part
        w = w + n.boundingRect().width + 24
    end for
    if right + w > 1824
        uiRow(part, x, y + 96, 24)
        m.layout.Push(ids)
        extra = extra + 96
    else
        uiRow(part, right + 24, y, 24)
        m.layout[0].Append(ids)
    end if
    return extra
end function

' The lobby, width wide from x, y: who is here, and that it waits for a
' play. Answers its height.
function togetherLobby(x as integer, y as integer, width as integer) as integer
    me = m.global.profileId
    card = m.top.CreateChild("Group")
    card.translation = [x, y]
    shape = uiShape(card, 16, 0, 0, width, 0, uiColor("card"))
    uiImage(card, "lucide-users.png", 32, 30, 30, 30, uiColor("ok"))
    uiLabel(card, togetherHere(m.tg), 30, true, "ok", 76, 24)
    cx = 32
    cy = 88
    chips = togetherChips(m.tg, me)
    for i = 0 to chips.Count() - 1
        chip = uiChip(card, chips[i], "text", "", 56, 26, togetherFace(m.tg.members[i], m.global.me.profiles))
        cw = Int(chip.boundingRect().width)
        if cx > 32 and cx + cw > width - 32
            cx = 32
            cy = cy + 72
        end if
        chip.translation = [cx, cy]
        cx = cx + cw + 16
    end for
    hint = uiLabel(card, "The lobby will stay open until someone presses play.", 26, false, "sub", 32, cy + 80, width - 64)
    h = cy + 80 + Int(hint.boundingRect().height) + 30
    shape.height = h
    return h
end function

' OK on More or one of Watch together's rows; false for any other.
function togetherSelect(id as string) as boolean
    if id = "more"
        moreOpen()
        return true
    end if
    a = togetherAction(id, m.tg, m.tgItem)
    if a = invalid then return false
    togetherAsk(a.kind, a.op, a.params, a.query, a.body)
    return true
end function

' Plays the title. In a Watch together, Play together plays for every
' member, and each member's player opens as the shared state turns to
' playing.
sub togetherPlay(positionMs as dynamic)
    if positionMs = invalid and togetherMine()
        at = togetherExpected(m.tg, m.tgSince.TotalMilliseconds())
        togetherAsk("start", "setWatchTogetherState", { watchTogetherId: m.tg.id }, {}, { "playing": true, "positionMs": at })
        return
    end if
    togetherOpen(positionMs)
end sub

' Play together's answer; one that was already playing or holding opens no player
' by itself.
sub togetherStarted(now as object)
    was = m.tg
    togetherTake(now)
    if togetherReopens(was, m.tg) then togetherOpen(invalid)
end sub

' Opens the player. In a Watch together it follows it, from the shared
' position unless positionMs says otherwise.
sub togetherOpen(positionMs as dynamic)
    n = { to: "player", item: m.tgItem }
    if togetherMine()
        n.together = m.tg
        if positionMs = invalid then positionMs = togetherExpected(m.tg, m.tgSince.TotalMilliseconds())
    end if
    if positionMs <> invalid then n.positionMs = positionMs
    if m.audioTrackId <> invalid then n.audioTrackId = m.audioTrackId
    ' A Watch together plays the default edition.
    if m.edition <> invalid and not togetherMine() then n.editionId = m.edition.id
    m.top.navigate = n
end sub

' The rows of Watch together in More's menu at this TV's stage.
function togetherRows() as object
    return togetherMenuRows(m.tg, m.global.profileId)
end function

' More's menu over the view.
sub moreOpen()
    m.moreTarget.together = togetherRows()
    itemMenu(m.moreTarget)
end sub

' A row of More's that the page does itself: Start over and Dismiss act on
' the title it plays, and Watch together's rows on its lobby.
function togetherMore(id as string) as boolean
    if id = "start"
        togetherPlay(0)
    else if id = "dismiss"
        dismiss(m.tgItem)
    else
        return togetherSelect(id)
    end if
    return true
end function
