' Back is the router's, which gives focus back to Preferences on What's new.
sub init()
    uiLabel(m.top, "What's new", 48, true, "text", uiMargin(), 62)
    entries = changelogRead()
    if entries.Count() = 0
        uiLabel(m.top, "Nothing here yet.", 30, false, "dim", uiMargin(), 200)
        return
    end if
    m.height = 800
    clip = m.top.CreateChild("Group")
    clip.translation = [uiMargin(), 200]
    clip.clippingRect = [0, 0, 1728, m.height]
    m.content = clip.CreateChild("Group")
    m.entries = entries
    m.built = 0
    m.y = 0
    m.scroll = 0
    grow()
end sub

' Builds the days down to a screen past what shows, so a scroll finds them
' drawn and the rest wait until it nears them.
sub grow()
    while m.built < m.entries.Count() and m.y < m.scroll + 2 * m.height
        e = m.entries[m.built]
        uiLabel(m.content, changelogDate(e.date), 26, true, "dim", 0, m.y)
        m.y = m.y + 48
        tone = uiPick(m.built = 0, "text", "sub")
        for each change in e.changes
            uiLabel(m.content, "•", 30, false, tone, 8, m.y)
            sentence = uiLabel(m.content, change, 30, false, tone, 44, m.y, 1200)
            m.y = m.y + Int(sentence.boundingRect().height) + 12
        end for
        m.y = m.y + 44
        m.built = m.built + 1
    end while
    m.bottom = m.y - 44
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press or m.content = invalid or (key <> "up" and key <> "down") then return false
    delta = 120
    if key = "up" then delta = -delta
    m.scroll = m.scroll + delta
    grow()
    if m.scroll > m.bottom - m.height then m.scroll = m.bottom - m.height
    if m.scroll < 0 then m.scroll = 0
    m.content.translation = [0, -m.scroll]
    return true
end function
