' The name beside the logo: the server's own once the app talks to that
' server, else the product's.

' shown is the server the screen is about and server the one the app talks
' to, whose name is name; a name is never shown for another server.
function brandName(shown as string, server as string, name as string) as string
    if shown = "" or shown <> server or name.Trim() = "" then return "Rabbit Ears"
    return name
end function

' The sign-in screens' logo, top left, with brandLabel beside it.
sub brandLogo(parent as object)
    uiImage(parent, "brand.png", uiMargin(), 72, 40, 40)
end sub

' Cut short with an ellipsis past maxWidth. shown is as for brandName.
function brandLabel(parent as object, shown as string, x as integer, y as integer, maxWidth as integer) as object
    m.brandShown = shown
    m.brand = uiLabel(parent, "", 30, true, "text", x, y)
    m.brandMax = maxWidth
    brandUpdate()
    return m.brand
end function

' A view whose layout does not follow the brand's width observes
' serverName with this.
sub brandUpdate()
    if m.brand = invalid then return
    m.brand.width = 0
    m.brand.text = brandName(m.brandShown, m.global.server, m.global.serverName)
    if m.brand.boundingRect().width > m.brandMax then m.brand.width = m.brandMax
end sub

' Asks the server for its name, and keeps its Health for serverHas;
' sessionSave keeps the name with the server.
sub brandRefresh()
    m.brandAsked = m.global.server
    netCall("getHealth", {}, {}, invalid, "onBrandHealth")
end sub

sub onBrandHealth(event as object)
    r = event.getData()
    ' An answer from a server since left behind names nothing.
    if m.brandAsked <> m.global.server or not r.ok or Type(r.data) <> "roAssociativeArray" then return
    m.global.health = r.data
    sessionVersion(r.data.version)
    name = r.data.serverName
    if Type(name) <> "roString" and Type(name) <> "String" then return
    if name.Trim() = "" then return
    m.global.serverName = name
    reg = registryOpen()
    if reg.Read("server") <> m.global.server or reg.Read("serverName") = name then return
    reg.Write("serverName", name)
    reg.Flush()
end sub
