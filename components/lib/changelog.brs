' What's new: changelog-roku.json at the package root, an array, newest
' first, of { date: "YYYY-MM-DD", changes: [one sentence for users] }:
' at most 12 a day, the most important first, each at most 80 characters,
' each date a calendar day older than the one before.

' The entries in text, or invalid when text is not that shape.
function changelogParse(text as string) as dynamic
    entries = ParseJson(text)
    if type(entries) <> "roArray" then return invalid
    newer = "9999-12-31"
    for each e in entries
        if type(e) <> "roAssociativeArray" or not changelogIsText(e.date) or type(e.changes) <> "roArray" or e.Count() <> 2 then return invalid
        if not changelogIsDay(e.date) or e.date >= newer or e.changes.Count() = 0 then return invalid
        for each change in e.changes
            if not changelogIsText(change) then return invalid
        end for
        newer = e.date
    end for
    return entries
end function

' What the app shows: a malformed changelog, which CI's check of the
' shipped file keeps out, shows as none.
function changelogEntries(text as string) as object
    entries = changelogParse(text)
    if entries = invalid then return []
    return entries
end function

' What's new as the package carries it.
function changelogRead() as object
    return changelogEntries(ReadAsciiFile("pkg:/changelog-roku.json"))
end function

' "2026-12-05" as "December 5, 2026", from its digits alone: no time zone
' can move the day.
function changelogDate(day as string) as string
    months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    return months[day.Mid(5, 2).ToInt() - 1] + " " + day.Mid(8, 2).ToInt().ToStr() + ", " + Left(day, 4)
end function

function changelogIsDay(text as string) as boolean
    parts = CreateObject("roRegex", "^(\d{4})-(0[1-9]|1[0-2])-(\d{2})$", "").Match(text)
    if parts.Count() = 0 then return false
    year = parts[1].ToInt()
    month = parts[2].ToInt()
    days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    if year mod 4 = 0 and (year mod 100 <> 0 or year mod 400 = 0) then days[1] = 29
    return parts[3].ToInt() >= 1 and parts[3].ToInt() <= days[month - 1]
end function

function changelogIsText(v as dynamic) as boolean
    return v <> invalid and GetInterface(v, "ifString") <> invalid and v.Trim() <> ""
end function
