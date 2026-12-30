' Searches as the viewer types, after a short pause.
sub init()
    m.top.observeField("focusedChild", "onFocus")
    m.top.observeField("visible", "onVisible")
    m.controls = {}
    m.rings = {}
    m.keyboard = m.top.CreateChild("MiniKeyboard")
    m.keyboard.translation = [uiMargin(), 200]
    m.keyboard.observeFieldScoped("text", "onText")
    sectionsInit(680, 1240, "Search")
    netDraw("decor", { profileId: m.global.profileId }, "onStates")
    m.global.observeFieldScoped("stateVersion", "onVersion")
    m.global.observeFieldScoped("watch", "onWatch")
    m.global.observeFieldScoped("shownVersion", "onUncovered")
    m.wait = uiTimer(0.3, false, "onWait")
    m.controls.keyboard = m.keyboard
    m.controls.results = m.results
    m.layout = [["keyboard", "results"]]
    m.current = "keyboard"
end sub

' The router drops the view: an observer left on m.global would keep it alive.
function close() as dynamic
    m.global.unobserveFieldScoped("stateVersion")
    m.global.unobserveFieldScoped("watch")
    m.global.unobserveFieldScoped("shownVersion")
    netDropAll()
    return invalid
end function

' Results already shown follow the profile's state.
sub onOwed(_owed as object)
    netDraw("decor", { profileId: m.global.profileId }, "onStates")
end sub

sub onUncovered()
    if not uiDropped(m.global, "shownVersion") then owedShown()
end sub

' Results showing are drawn again with the states read, the same tile in focus.
sub onStates(event as object)
    r = event.getData()
    if not r.ok then return
    m.states = r.data.states
    m.progress = r.data.progress
    if m.sections.Count() = 0 then return
    at = m.results.rowItemFocused
    show(m.sections)
    if at.Count() = 2 and at[0] >= 0 and at[1] >= 0 then m.results.jumpToRowItem = at
end sub

sub onText()
    m.wait.control = "stop"
    m.wait.control = "start"
end sub

sub onWait()
    q = m.keyboard.text.Trim()
    if q = ""
        netDrop("onFound")
        show([])
        return
    end if
    m.query = q
    netDrawCall("search", {}, { q: q, limit: 20 }, "onFound")
end sub

sub onFound(event as object)
    r = event.getData()
    if not r.ok
        ' The last query's results would read as this one's.
        show([])
        m.none.text = uiListFailedText(r)
        return
    end if
    sections = searchSections(r.data)
    show(sections)
    if sections.Count() = 0 then m.none.text = "Nothing matches “" + m.query + "”."
end sub

' The tab bar hides this view when the viewer leaves the tab, so opening it
' again starts at the keyboard; coming back from a result does not hide it.
sub onVisible()
    if not m.top.visible then m.current = "keyboard"
    owedShown()
end sub

sub onFocus()
    uiBlur()
    if m.top.hasFocus() then uiFocus(m.current)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if sectionsMenuKey(key) then return true
    ' An empty list would hold focus without drawing a ring.
    if key = "right" and m.sections.Count() = 0 then return true
    return uiArrow(key)
end function

' Only a change to a title among the results reads the states again.
sub onWatch(event as object)
    if uiDropped(m.global, "watch") then return
    if liveTouches(event.getData(), liveIds([m.sections])) then owe("watch")
end sub
