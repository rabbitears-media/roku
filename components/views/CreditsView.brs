' One column of rows, then a package's license page in its place: its name,
' version and license over the full text, scrolling with up and down.
sub init()
    m.head = m.top.CreateChild("Group")
    m.menu = m.top.CreateChild("OptionMenu")
    m.menu.translation = [uiMargin(), 200]
    m.menu.menuWidth = 1728
    m.menu.maxHeight = 800
    m.menu.observeFieldScoped("chosen", "onChosen")
    m.menu.observeFieldScoped("cancelled", "onBack")
    m.top.observeField("focusedChild", "onFocus")
    m.packages = creditsRead()
    m.sources = []
    m.error = ""
    m.package = invalid
    draw()
    netDrawCall("getCredits", {}, {}, "onCredits")
end sub

' The router drops the view: what it reads is no longer drawn.
function close() as dynamic
    netDropAll()
    return invalid
end function

sub onFocus()
    if m.package = invalid and m.top.hasFocus() then m.menu.setFocus(true)
end sub

sub onCredits(event as object)
    r = event.getData()
    if r.ok then m.sources = r.data.sources else m.error = r.message
    ' Back from an open license draws the list with it.
    if m.package <> invalid then return
    draw()
end sub

sub draw()
    uiClear(m.head)
    uiLabel(m.head, "Credits", 48, true, "text", uiMargin(), 62)
    m.rows = creditsRows(m.sources, m.packages, m.error)
    m.menu.start = m.menu.focused
    m.menu.options = m.rows
end sub

sub onChosen(event as object)
    row = m.rows[event.getData()]
    if row.key = "package" then showLicense(m.packages[row.index])
end sub

' Back from the list leaves; from a license, returns to it.
sub onBack()
    m.top.navigate = { to: "back" }
end sub

sub showLicense(p as object)
    m.package = p
    m.menu.visible = false
    uiClear(m.head)
    uiLabel(m.head, p.name, 48, true, "text", uiMargin(), 62)
    uiLabel(m.head, creditsMeta(p), 26, false, "dim", uiMargin(), 128)
    m.height = 760
    clip = m.head.CreateChild("Group")
    clip.translation = [uiMargin(), 200]
    clip.clippingRect = [0, 0, 1728, m.height]
    m.content = clip.CreateChild("Group")
    text = uiLabel(m.content, p.text, 24, false, "sub", 0, 0, 1700)
    m.bottom = Int(text.boundingRect().height)
    m.scroll = 0
    m.top.setFocus(true)
end sub

sub hideLicense()
    m.package = invalid
    m.menu.visible = true
    draw()
    m.menu.setFocus(true)
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.package = invalid then return false
    if key = "back"
        hideLicense()
        return true
    end if
    if key <> "up" and key <> "down" then return false
    delta = 120
    if key = "up" then delta = -delta
    m.scroll = m.scroll + delta
    if m.scroll > m.bottom - m.height then m.scroll = m.bottom - m.height
    if m.scroll < 0 then m.scroll = 0
    m.content.translation = [0, -m.scroll]
    return true
end function
