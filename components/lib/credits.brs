' Settings' Credits: the services the server uses, from getCredits, then the
' open-source software the package ships, from open-source.json at its root.

' The packages in text, as the build wrote them, alphabetical: each
' { name, version, license, text }; none when text is not that shape.
function creditsPackages(text as string) as object
    list = ParseJson(text)
    if type(list) <> "roArray" then return []
    for each p in list
        if type(p) <> "roAssociativeArray" then return []
        for each key in ["name", "version", "license", "text"]
            if GetInterface(p[key], "ifString") = invalid or p[key].Trim() = "" then return []
        end for
    end for
    return list
end function

function creditsRead() as object
    return creditsPackages(ReadAsciiFile("pkg:/open-source.json"))
end function

' A service's address as the host a person can read off a screen with no
' link to follow: "https://www.themoviedb.org/x" as "themoviedb.org".
function creditsHost(url as string) as string
    host = url
    at = Instr(1, host, "//")
    if at > 0 then host = Mid(host, at + 2)
    for each mark in ["/", "?", "#", ":"]
        at = Instr(1, host, mark)
        if at > 0 then host = Left(host, at - 1)
    end for
    if Left(host, 4) = "www." then host = Mid(host, 5)
    return host
end function

' Credits as OptionMenu rows: Data and services, each source's name, notice
' and host, never focused; then Open-source software, each package opening
' its license. error, why the sources did not load, stands in their place.
function creditsRows(sources as object, packages as object, error as string) as object
    rows = []
    if sources.Count() > 0 or error <> ""
        rows.Push({ heading: true, label: "Data and services", rule: false })
        if error <> "" then rows.Push({ label: error, labelTone: "accent", info: true, checked: false, disabled: false })
        for each s in sources
            rows.Push({ label: s.name, detail: s.notice, verdict: creditsHost(s.url), tone: "dim", info: true, checked: false, disabled: false })
        end for
    end if
    if packages.Count() > 0
        rows.Push({ heading: true, label: "Open-source software", rule: false })
        for i = 0 to packages.Count() - 1
            rows.Push({ key: "package", index: i, label: packages[i].name, verdict: packages[i].license, tone: "dim", more: true, checked: false, disabled: false })
        end for
    end if
    return rows
end function

function creditsMeta(p as object) as string
    return "Version " + p.version + " · " + p.license
end function
