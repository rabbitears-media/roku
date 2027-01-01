sub init()
    readProfile()
    m.tabs = libraryTabs(sectionsRead())
    m.global.observeFieldScoped("libraryVersion", "onVersion")
    m.global.observeFieldScoped("hideVersion", "onVersion")
    m.top.observeField("visible", "owedShown")
    m.views = {}
    m.chipUp = false
    m.tab = 0
    m.lit = 0
    m.onBar = false
    m.requestsShown = false
    ' A tab passed over on the bar is not built until the bar settles on it.
    m.settle = uiTimer(0.3, false, "onSettled")
    m.top.observeField("focusedChild", "onFocus")
    m.global.observeFieldScoped("serverName", "onServerName")
    m.global.observeFieldScoped("me", "onMe")
    m.global.music.observeFieldScoped("now", "onMusic")
    m.page = m.top.CreateChild("Group")
    m.bar = m.top.CreateChild("Group")
    drawBar()
    show(0)
    loadLibraries()
end sub

' The router drops the view: an observer left on m.global would keep it, or
' a tab's view, alive.
function close() as dynamic
    m.global.unobserveFieldScoped("libraryVersion")
    m.global.unobserveFieldScoped("hideVersion")
    m.global.unobserveFieldScoped("serverName")
    m.global.unobserveFieldScoped("me")
    m.global.music.unobserveFieldScoped("now")
    for each name in m.views
        drop(m.views[name])
    end for
    netDropAll()
    return invalid
end function

sub drop(v as object)
    v.callFunc("close")
    m.page.removeChild(v)
end sub

sub loadLibraries()
    netDraw("list", { op: "listLibraries", params: {}, query: {} }, "onLibraries")
end sub

' A failed answer keeps the tabs as they are. The tab shown stays unless its
' library is gone, and then Home takes its place.
sub onLibraries(event as object)
    r = event.getData()
    if not r.ok then return
    kinds = []
    for each l in r.data
        kinds.Push(l.kind)
    end for
    sectionsSave(kinds)
    tabs = libraryTabs(kinds)
    if FormatJson(tabs) = FormatJson(m.tabs) then return
    had = m.top.isInFocusChain()
    m.settle.control = "stop"
    shown = m.tabs[m.tab]
    old = m.tabs.Count()
    m.tabs = tabs
    ' The profile sits after the last tab on the bar.
    if m.barIndex <> invalid
        if m.barIndex >= old or m.barIndex > tabs.Count() then m.barIndex = tabs.Count()
    end if
    m.tab = 0
    for i = 0 to tabs.Count() - 1
        if tabs[i] = shown then m.tab = i
    end for
    m.lit = m.tab
    drawBar()
    show(m.tab)
    if not had then return
    if m.onBar then focusBar() else focusPage()
end sub

sub readProfile()
    m.profile = profileActive(m.global.me, m.global.profileId)
end sub

' The bar follows the profile's name and color as the household changes;
' signing out empties me.
sub onMe()
    if uiDropped(m.global, "me") then return
    if m.global.me.profiles <> invalid
        readProfile()
        drawBar()
    end if
end sub

' The mini player takes the bar's left while a song plays.
sub onMusic()
    if uiDropped(m.global.music, "now") then return
    if chipShown("TabsView", m.global.music.now) <> m.chipUp then drawBar()
end sub

sub onServerName()
    if not uiDropped(m.global, "serverName") then drawBar()
end sub

' The bar's own focus: a ring around the tab or the profile while the bar
' has it. Built whole only as the profile, the server's name, the mini
' player or the tabs change; a move along it only relights the tabs.
sub drawBar()
    uiClear(m.bar)
    ' The mini player, a Group of the scene's, stands level with the bar in
    ' the brand's place, and the tabs follow it.
    m.chipUp = chipShown("TabsView", m.global.music.now)
    if m.chipUp
        x = uiMargin() + chipWidth() + 64
    else
        uiImage(m.bar, "brand.png", uiMargin(), 64, 40, 40)
        brand = brandLabel(m.bar, m.global.server, 150, 66, 480)
        x = 150 + brand.boundingRect().width + 64
    end if
    m.tabNodes = []
    names = []
    for each id in m.tabs
        names.Push(formatTabName(id))
    end for
    m.tabLabels = uiTabs(m.bar, names, -1, x, 66, 40)
    for each t in m.tabLabels
        m.tabNodes.Push(t.ring)
    end for
    m.accent = uiRect(m.bar, 0, 112, 0, 4, uiColor("accent"))
    light(m.lit)
    profile = m.profile
    name = uiLabel(m.bar, profile.name, 26, true, "sub", 0, 74)
    nameW = name.boundingRect().width
    name.translation = [uiScreenWidth() - uiMargin() - nameW, 74]
    ax = uiScreenWidth() - uiMargin() - nameW - 14 - 52
    uiAvatar(m.bar, profile, ax, 62, 52)
    m.tabNodes.Push(uiRing(m.bar, ax, 62, uiScreenWidth() - uiMargin() - ax, 52))
    markBar()
end sub

' The ring leaves with focus, as to the Join banner.
sub markBar()
    for i = 0 to m.tabNodes.Count() - 1
        m.tabNodes[i].visible = m.onBar and i = m.barIndex and m.top.isInFocusChain()
    end for
end sub

' The tab's label white over the accent bar, the one lit before dim again.
sub light(i as integer)
    m.tabLabels[m.lit].node.color = uiColor("dim")
    t = m.tabLabels[i]
    t.node.color = uiColor("text")
    m.accent.translation = [t.x, 112]
    m.accent.width = t.w
    m.lit = i
end sub

sub onSettled()
    show(m.lit)
end sub

sub show(i as integer)
    m.settle.control = "stop"
    light(i)
    m.tab = i
    for each name in m.views
        m.views[name].visible = false
    end for
    key = m.tabs[i]
    v = m.views[key]
    if v = invalid
        route = libraryTabView(key)
        v = CreateObject("roSGNode", route.view)
        if route.kind <> invalid then v.params = { kind: route.kind }
        v.observeFieldScoped("navigate", "onNavigate")
        m.page.appendChild(v)
        m.views[key] = v
    end if
    v.visible = true
end sub

sub onNavigate(event as object)
    m.top.navigate = event.getData()
end sub

sub focusPage()
    if m.lit <> m.tab then show(m.lit)
    m.onBar = false
    markBar()
    m.views[m.tabs[m.tab]].setFocus(true)
end sub

sub focusBar()
    m.onBar = true
    m.barIndex = m.tab
    m.bar.setFocus(true)
    markBar()
end sub

sub onFocus()
    markBar()
    if not m.top.hasFocus() then return
    if m.homeShown <> invalid
        preferencesClosed()
        return
    end if
    if m.requestsShown
        m.requestsShown = false
        at = 0
        labels = profileLabels()
        for i = 0 to labels.Count() - 1
            if labels[i] = "Requests" then at = i
        end for
        openProfile(at)
        return
    end if
    if m.onBar then focusBar() else focusPage()
end sub

' The profile menu's entries: Requests shows while Me has them on and the
' server takes a withdrawal.
function profileLabels() as object
    return profileMenu(requestsOn(m.global.me, serverHas(m.global.health, "request-withdraw")))
end function

' The profile menu, focused on entry start, else the first.
sub openProfile(start = -1 as integer)
    options = []
    for each label in profileLabels()
        options.Push({ label: label, checked: false, disabled: false })
    end for
    showMenu(m.profile.name, options, start)
end sub

' Back from Preferences returns to the profile menu on Preferences, its
' second entry; Home asks for itself again if its rows changed there.
sub preferencesClosed()
    if profileHomeShown(m.profile) <> m.homeShown
        v = m.views.home
        if v <> invalid
            drop(v)
            m.views.Delete("home")
            if m.tabs[m.tab] = "home" then show(m.tab)
        end if
    end if
    m.homeShown = invalid
    openProfile(1)
end sub

sub showMenu(heading as string, options as object, start = -1 as integer)
    if m.menu = invalid
        m.menu = m.top.CreateChild("OptionMenu")
        m.menu.translation = [uiScreenWidth() - uiMargin() - 660, 130]
        m.menu.observeFieldScoped("chosen", "onProfileChosen")
        m.menu.observeFieldScoped("cancelled", "closeMenu")
    end if
    m.menu.heading = heading
    m.menu.start = start
    m.menu.options = options
    m.menu.setFocus(true)
end sub

sub onProfileChosen(event as object)
    label = m.menu.options[event.getData()].label
    if label = "Switch profile"
        closeMenu()
        m.top.navigate = { to: "WhoView" }
    else if label = "Settings"
        ' The bar keeps the profile's ring for the menu to reopen under.
        m.homeShown = profileHomeShown(m.profile)
        m.top.removeChild(m.menu)
        m.menu = invalid
        m.top.navigate = { to: "details", view: "PreferencesView" }
    else if label = "Requests"
        ' The bar keeps the profile's ring for the menu to reopen under.
        m.requestsShown = true
        m.top.removeChild(m.menu)
        m.menu = invalid
        m.top.navigate = { to: "details", view: "RequestsView" }
    else if label = "Sign out"
        netCall("signOut", {}, {}, invalid, "onSignedOut")
    end if
end sub

' Every tab loads again as Hide kids' content changes, here or elsewhere,
' and the tabs follow the libraries as a scan changes them.
sub onOwed(owed as object)
    if owed.hideVersion = true
        had = m.top.isInFocusChain()
        for each name in m.views
            drop(m.views[name])
        end for
        m.views = {}
        show(m.tab)
        if m.menu <> invalid
            openProfile()
        else if had
            if m.onBar then focusBar() else focusPage()
        end if
    end if
    if owed.libraryVersion = true then loadLibraries()
end sub

sub closeMenu()
    m.top.removeChild(m.menu)
    m.menu = invalid
    focusBar()
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.onBar
        if key = "left" and m.barIndex > 0
            m.barIndex = m.barIndex - 1
        else if key = "right" and m.barIndex < m.tabs.Count()
            m.barIndex = m.barIndex + 1
        else if key = "down" or (key = "OK" and m.barIndex < m.tabs.Count())
            focusPage()
            return true
        else if key = "OK"
            openProfile()
            return true
        else if key = "back" and m.lit <> 0
            show(0)
            focusPage()
            return true
        else
            ' Up goes on to the Join banner above the bar.
            return false
        end if
        if m.barIndex < m.tabs.Count()
            light(m.barIndex)
            m.settle.control = "start"
        end if
        markBar()
        return true
    end if
    if key = "up"
        focusBar()
        return true
    end if
    ' Back climbs one level: a tab returns to Home, Home leaves the app.
    if key = "back" and m.tab <> 0
        show(0)
        focusPage()
        return true
    end if
    return false
end function
