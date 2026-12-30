' Laid out as Roku's own Settings: a column of rows on the left and,
' dimmed on the right, what the focused row opens. Right or OK moves a
' level in, sliding the panels left: the sections, a section's settings,
' then a skip amount's choices or a Home row's actions; Household only
' lists, and What's new and Troubleshooting open a view of their own. Left
' or Back moves a level out, and Back from the sections leaves. OK on a box
' toggles it; a choice saves and its list stays open.
sub init()
    m.top.observeField("focusedChild", "onFocus")
    m.global.observeFieldScoped("hideVersion", "onVersion")
    m.top.observeField("visible", "owedShown")
    m.errors = {}
    m.languages = invalid
    m.level = 0
    m.sectionAt = 0
    m.rowAt = 0
    m.choiceAt = -1
    m.head = m.top.CreateChild("Group")
    m.left = column("onLeftChosen")
    m.left.observeFieldScoped("focused", "onLeftFocused")
    m.right = column("onRightChosen")
    ' Up and Down through the left column redraw the right once they rest.
    m.rightTimer = uiTimer(0.15, false, "drawRight")
    draw()
    netDrawCall("listTrackLanguages", {}, {}, "onLanguages")
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("hideVersion")
    netDropAll()
    return invalid
end function

' The pickers list the library's languages; until they arrive, or if they
' cannot, a picker lists None and the profile's own. Only a language row's
' list shows them.
sub onLanguages(event as object)
    r = event.getData()
    if not r.ok then return
    m.languages = r.data
    m.p.languages = r.data
    if m.level = 0 then return
    key = m.rows[m.rowAt].key
    if key <> "audioLanguage" and key <> "subtitleLanguage" then return
    focused = m.top.isInFocusChain()
    drawRight()
    if focused then focusColumn()
end sub

function column(chosen as string) as object
    c = m.top.CreateChild("OptionMenu")
    c.sideways = true
    c.maxHeight = 820
    c.observeFieldScoped("chosen", chosen)
    c.observeFieldScoped("cancelled", "leave")
    return c
end function

sub onFocus()
    if m.top.hasFocus() then focusColumn()
end sub

sub focusColumn()
    if m.level = 2 then m.right.setFocus(true) else m.left.setFocus(true)
end sub

' Hide kids' content saved here or on another device shows at once.
sub onOwed(_owed as object)
    draw()
end sub

sub draw()
    ' Read before the redraw removes the focused row.
    focused = m.top.isInFocusChain()
    me = m.global.me
    m.profile = profileActive(me, m.global.profileId)
    homeRows = m.profile.homeRows
    if homeRows = invalid then homeRows = []
    m.p = { kid: m.profile.kind = enumAccounts().kid, profile: m.profile, gravatar: me.gravatar, autoplay: profileAutoplay(m.profile), audioLanguage: profileLanguage(m.profile.audioLanguage), subtitleLanguage: profileLanguage(m.profile.subtitleLanguage), languages: m.languages, hides: profileHidesKids(me.profiles, m.profile.id), skips: { forward: playerSkipForward(m.profile), back: playerSkipBack(m.profile) }, segments: { intro: segmentsOptions("intro", m.profile), credits: segmentsOptions("credits", m.profile) }, skipSegments: me.skipSegments = true, remember: rememberRead(me), homeRows: homeRows, version: CreateObject("roAppInfo").GetVersion(), household: me.household, profiles: me.profiles }
    sections = profileSections(m.p)
    crumbs = ["Settings"]
    if m.level = 0
        m.rows = sections
        at = m.sectionAt
        w = 600
    else
        crumbs.Push(sections[m.sectionAt].label)
        m.rows = profilePreferences(sections[m.sectionAt].label, m.p, m.errors)
        ' Skip PIN goes as Remember profile turns off.
        if m.rowAt >= m.rows.Count() then m.rowAt = m.rows.Count() - 1
        ' An avatar card is no row to stand on.
        if m.rows[m.rowAt].heading = true then m.rowAt = m.rowAt + 1
        at = m.rowAt
        ' Wide enough for the longest setting's detail on one line.
        w = 960
    end if
    if m.level = 2 then crumbs.Push(m.rows[m.rowAt].label)
    header(crumbs)
    m.left.translation = [uiMargin(), 200]
    m.left.menuWidth = w
    m.left.start = at
    m.left.options = m.rows
    m.right.translation = [uiMargin() + w + 56, 200]
    m.right.menuWidth = uiScreenWidth() - uiMargin() - w - 56 - uiMargin()
    drawRight()
    if focused then focusColumn()
end sub

' The avatar over the profile's name at the sections; deeper, the way
' there, the column shown last.
sub header(crumbs as object)
    uiClear(m.head)
    p = m.profile
    if crumbs.Count() = 1
        uiAvatar(m.head, p, uiMargin(), 60, 88)
        uiLabel(m.head, "Settings", 48, true, "text", 212, 62)
        uiLabel(m.head, p.name, 26, false, "dim", 212, 120)
        return
    end if
    x = uiMargin()
    for i = 0 to crumbs.Count() - 1
        last = i = crumbs.Count() - 1
        l = uiLabel(m.head, crumbs[i], 30, last, uiPick(last, "accent", "dim"), x, 92)
        x = x + Int(l.boundingRect().width) + 12
        if not last
            uiImage(m.head, "lucide-chevron-right.png", x, 96, 26, 26, uiColor("dim"))
            x = x + 38
        end if
    end for
end sub

' The right column: the focused section's settings, or the list the
' focused setting opens, dimmed until it has focus; none for a box. Until
' it has focus it builds only the rows it shows.
sub drawRight()
    m.rightTimer.control = "stop"
    open = m.level = 2
    if m.level = 0
        heading = ""
        options = profilePreferences(m.rows[m.sectionAt].label, m.p, m.errors)
    else
        heading = m.rows[m.rowAt].label
        options = profileChoices(m.rows[m.rowAt], m.p)
    end if
    m.right.visible = options.Count() > 0
    m.right.opacity = 0.55
    if open then m.right.opacity = 1
    m.right.heading = heading
    m.right.back = open
    m.right.start = -1
    if open then m.right.start = m.choiceAt
    m.right.peek = not open
    m.right.options = options
end sub

sub onLeftFocused(event as object)
    i = event.getData()
    if m.level = 0 and i <> m.sectionAt
        m.sectionAt = i
    else if m.level = 1 and i <> m.rowAt
        m.rowAt = i
    else
        return
    end if
    m.rightTimer.control = "start"
end sub

' A section opens its settings, What's new and Troubleshooting a view of
' their own, and a setting its list, the list focused on its checked
' choice, else its first.
sub enter()
    view = ""
    if m.level = 0 then view = profileSectionView(m.rows[m.sectionAt].label)
    if view <> ""
        m.top.navigate = { to: "details", view: view }
        return
    else if m.level = 0
        m.level = 1
        m.rowAt = 0
    else if m.level = 1 and profileChoices(m.rows[m.rowAt], m.p).Count() > 0
        m.level = 2
        m.choiceAt = -1
    else
        return
    end if
    draw()
end sub

sub leave()
    if m.level = 0
        m.top.navigate = { to: "back" }
        return
    end if
    m.level = m.level - 1
    draw()
end sub

sub onLeftChosen(event as object)
    i = event.getData()
    if m.level = 0
        m.sectionAt = i
        enter()
        return
    end if
    m.rowAt = i
    row = m.rows[i]
    if row.key = "hideKidsContent"
        m.hide = not m.p.hides
        body = {}
        body.AddReplace("hideKidsContent", m.hide)
        netCall("setProfilePreferences", { profileId: m.profile.id }, {}, body, "onHideSaved")
    else if row.key = "autoplay"
        m.auto = not m.p.autoplay
        body = {}
        body.AddReplace("autoplay", m.auto)
        netCall("setProfilePreferences", { profileId: m.profile.id }, {}, body, "onAutoplaySaved")
    else if row.key = "useGravatar"
        m.gravatar = not (m.p.profile.useGravatar <> false)
        body = {}
        body.AddReplace("useGravatar", m.gravatar)
        netCall("setProfilePreferences", { profileId: m.profile.id }, {}, body, "onGravatarSaved")
    else if row.key = "remember" or row.key = "skipPin"
        s = m.p.remember
        if row.key = "remember" then s.remember = not s.remember else s.skipPin = not s.skipPin
        rememberSave(m.global.me, s)
        draw()
    else
        enter()
    end if
end sub

sub onRightChosen(event as object)
    choose(event.getData())
end sub

' Choice i of the open list saves for the profile.
sub choose(i as integer)
    row = m.rows[m.rowAt]
    save = profileChoiceSave(row, i, m.p)
    save.Append({ label: row.label, choice: i, row: m.rowAt })
    if row.key = "homeRows"
        save.Append({ kind: m.p.homeRows[row.home].kind, home: row.home })
        m.homeSave = save
        netCall("setProfilePreferences", { profileId: m.profile.id }, {}, m.homeSave.body, "onHomeSaved")
    else
        m.skipSave = save
        netCall("setProfilePreferences", { profileId: m.profile.id }, {}, m.skipSave.body, "onSkipSaved")
    end if
end sub

' The profile keeps the choice, and the tabs load again as the server now
' answers; a failed save leaves the box as it was and says why under it.
sub onHideSaved(event as object)
    r = event.getData()
    m.errors.Delete("Hide kids' content")
    if not r.ok
        m.errors["Hide kids' content"] = r.message
        draw()
        return
    end if
    who = m.global.me
    for each p in who.profiles
        if p.id = m.profile.id then p.AddReplace("hideKidsContent", m.hide)
    end for
    m.global.me = who
    m.global.hideVersion = m.global.hideVersion + 1
end sub

' The profile keeps Autoplay, which the Up Next card reads; a failed save
' leaves the box as it was and says why under it.
sub onAutoplaySaved(event as object)
    r = event.getData()
    m.errors.Delete("Autoplay")
    if r.ok
        who = m.global.me
        for each p in who.profiles
            if p.id = m.profile.id then p.AddReplace("autoplay", m.auto)
        end for
        m.global.me = who
    else
        m.errors["Autoplay"] = r.message
    end if
    draw()
end sub

' The profile keeps the switch and Me is read again for the picture the
' server now offers or withdraws; a failed save leaves the box as it was
' and says why under it.
sub onGravatarSaved(event as object)
    r = event.getData()
    m.errors.Delete("Use Gravatar")
    if r.ok
        who = m.global.me
        body = {}
        body.AddReplace("useGravatar", m.gravatar)
        profileSaved(who.profiles, m.profile.id, body)
        m.global.me = who
        netCall("getMe", {}, {}, invalid, "onGravatarMe")
    else
        m.errors["Use Gravatar"] = r.message
    end if
    draw()
end sub

sub onGravatarMe(event as object)
    r = event.getData()
    if not r.ok then return
    m.global.me = r.data
    draw()
end sub

' The profile keeps the amount or mode, which the player reads, and the list checks
' it; a failed save leaves it as it was and says why under its row.
sub onSkipSaved(event as object)
    r = event.getData()
    s = m.skipSave
    m.errors.Delete(s.label)
    if r.ok
        who = m.global.me
        profileSaved(who.profiles, m.profile.id, s.body)
        m.global.me = who
    else
        m.errors[s.label] = r.message
    end if
    m.choiceAt = -1
    draw()
end sub

' The profile keeps the rows as saved, the whole list, and Home asks for
' itself again once Preferences closes; the actions stay open on the row
' where it now is. A failed save leaves the rows as they were and says why
' under that row.
sub onHomeSaved(event as object)
    r = event.getData()
    s = m.homeSave
    m.errors.Delete(s.kind)
    if r.ok
        who = m.global.me
        profileSaved(who.profiles, m.profile.id, s.body)
        m.global.me = who
        m.rowAt = s.row + s.index - s.home
    else
        m.errors[s.kind] = r.message
    end if
    m.choiceAt = s.choice
    draw()
end sub

' Left and right, which the columns pass on, move a level out and in.
function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "right" and m.level < 2 then enter()
    if key = "left" and m.level > 0 then leave()
    return key = "left" or key = "right"
end function
