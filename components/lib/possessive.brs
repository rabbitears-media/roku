' The English possessive of a name exactly as the API gives it. The one
' place the app forms a possessive; tests/possessive.json, the server's
' cases, holds it to the other clients.
function possessive(name as string) as string
    if name = "" then return ""
    last = name.Right(1)
    if last = "s" or last = "S" then return name + "’"
    if last = "’" or last = "'" then return name
    return name + "’s"
end function
