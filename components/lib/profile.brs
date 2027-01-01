' The profile menu on the browse bar and PreferencesView's settings.

' The profile menu's entries, with Requests after Settings when the profile
' has them.
function profileMenu(requests = false as boolean) as object
    if requests then return ["Switch profile", "Settings", "Requests", "Sign out"]
    return ["Switch profile", "Settings", "Sign out"]
end function

' Whether the profile plays what's up next on its own: on unless it says off.
function profileAutoplay(p as object) as boolean
    return p.autoplay = invalid or p.autoplay
end function

' A profile's default language code, blank while it has none.
function profileLanguage(code as dynamic) as string
    if code = invalid then return ""
    return code
end function

' Whether profileId is an adult of profiles, Me.profiles; only an adult
' marks an audience.
function profileIsAdult(profiles as object, profileId as string) as boolean
    for each p in profiles
        if p.id = profileId then return p.kind = enumAccounts().adult
    end for
    return false
end function

' Whether profileId is an adult of profiles who hides kids' content.
function profileHidesKids(profiles as object, profileId as string) as boolean
    for each p in profiles
        if p.id = profileId then return p.kind = enumAccounts().adult and p.hideKidsContent = true
    end for
    return false
end function

' The profile the browse bar and Preferences are for: the active one, else
' the account standing in for one.
function profileActive(who as object, profileId as string) as object
    for each p in who.profiles
        if p.id = profileId then return p
    end for
    return who.account
end function

' Settings' sections as OptionMenu rows in three groups, each alphabetical
' and ruled from the next, each row a glyph in its group's color: Browsing
' and Playback; Account, Household while the device has one, and This TV; then
' Credits, Troubleshooting and What's new with the installed version. A kid's has no
' Household or This TV. p is { kid, profile, gravatar, autoplay, audioLanguage, subtitleLanguage,
' languages { audio, subtitle } of the library, hides, skips { forward, back }
' in seconds, segments { intro, credits } as segmentsOptions lists them,
' skipSegments, Me.skipSegments, remember { remember, skipPin }, homeRows, version, household, profiles }:
' the profile's settings, this device's, the app's, and Me.household with
' Me.profiles.
function profileSections(p as object) as object
    rows = [profileSection("Browsing", "lucide-layout-grid.png", "0x7FB0E8FF"), profileSection("Playback", "lucide-circle-play.png", "0x7FB0E8FF")]
    rows.Peek().rule = true
    rows.Push(profileSection("Account", "lucide-circle-user-round.png", "0xF2B33DFF"))
    if p.household <> invalid and not p.kid then rows.Push(profileSection("Household", "lucide-house.png", "0xF2B33DFF"))
    if not p.kid then rows.Push(profileSection("This TV", "lucide-tv.png", "0xF2B33DFF"))
    rows.Peek().rule = true
    rows.Push(profileSection("Credits", "lucide-scroll-text.png", "0xC7C7CCFF"))
    rows.Push(profileSection("Troubleshooting", "lucide-wrench.png", "0xC7C7CCFF"))
    whatsNew = profileSection("What's new", "lucide-sparkles.png", "0xC7C7CCFF")
    whatsNew.Append({ verdict: p.version, tone: "dim" })
    rows.Push(whatsNew)
    return rows
end function

function profileSection(label as string, icon as string, color as string) as object
    return { label: label, glyph: icon, glyphColor: color, more: true, rule: false, checked: false, disabled: false }
end function

' The view a section opens in place of settings, "" for one with settings.
function profileSectionView(section as string) as string
    if section = "Credits" then return "CreditsView"
    if section = "What's new" then return "WhatsNewView"
    if section = "Troubleshooting" then return "TroubleshootingView"
    return ""
end function

' A section's settings as OptionMenu rows, each with the key it saves by:
' Browsing's Hide kids' content, an adult's alone, over Home's rows, Playback's skip amounts
' and, while the server finds segments, what Intros and Credits do,
' This TV's Remember profile with Skip PIN under it while it is on, and
' Household's name and members, which save nothing; What's new and
' Troubleshooting have none, each opening a view of its own. errors, why a row last failed to save by its
' label or a Home row's by its kind, takes the place of that row's detail.
function profilePreferences(section as string, p as object, errors = {} as object) as object
    if section = "Browsing"
        rows = []
        if not p.kid then rows.Push({ key: "hideKidsContent", label: "Hide kids' content", detail: "Movies, shows and YouTube channels for kids stay out of your browsing.", box: p.hides, rule: true, under: "Home · after Resume", checked: false, disabled: false })
        rows.Append(profileHomeRows(p.homeRows, errors))
    else if section = "Playback"
        rows = [
            { key: "autoplay", label: "Autoplay", detail: "Plays what's up next 10 seconds after a title ends.", box: p.autoplay, checked: false, disabled: false }
            { key: "skipForwardSeconds", label: "Skip forward", detail: "How far a click right on the remote jumps.", verdict: p.skips.forward.ToStr() + " seconds", tone: "sub", more: true, checked: false, disabled: false }
            { key: "skipBackSeconds", label: "Skip back", detail: "How far a click left or Instant Replay jumps.", verdict: p.skips.back.ToStr() + " seconds", tone: "sub", more: true, checked: false, disabled: false }
        ]
        if p.skipSegments
            rows.Push({ key: "introSkip", label: "Intros", detail: "What the player does in a title's intro.", verdict: profileChecked(p.segments.intro), tone: "sub", more: true, checked: false, disabled: false })
            rows.Push({ key: "creditsSkip", label: "Credits", detail: "Skipping credits at the end plays what's up next.", verdict: profileChecked(p.segments.credits), tone: "sub", more: true, checked: false, disabled: false })
        end if
        rows.Push({ key: "audioLanguage", label: "Audio language", detail: "Plays this language's audio when a title has it.", verdict: profileLanguageName(p.audioLanguage), tone: "sub", more: true, checked: false, disabled: false })
        rows.Push({ key: "subtitleLanguage", label: "Subtitle language", detail: "Shows this language's subtitles when the audio is in another.", verdict: profileLanguageName(p.subtitleLanguage), tone: "sub", more: true, checked: false, disabled: false })
    else if section = "Household"
        return profileHousehold(p.household, p.profiles)
    else if section = "Account"
        rows = profileAvatarRows(p)
    else if section = "This TV"
        rows = [{ key: "remember", label: "Remember profile", detail: "Open as the last profile used on this Roku, without Who's watching.", box: p.remember.remember, checked: false, disabled: false }]
        if p.remember.remember then rows.Push({ key: "skipPin", label: "Skip PIN", detail: "Don't ask for that profile's PIN when Rabbit Ears opens.", box: p.remember.skipPin, checked: false, disabled: false })
    else
        return []
    end if
    for each row in rows
        if errors[row.label] <> invalid then row.Append({ detail: errors[row.label], detailTone: "accent" })
    end for
    return rows
end function

' Account's rows: the profile's avatar over its name, which no focus
' reaches; the Use Gravatar switch while the server offers Gravatar (p.gravatar,
' Me.gravatar) to an adult, on until the adult turns it off; and the Monogram
' color picker whenever no Gravatar picture stands in for the monogram.
function profileAvatarRows(p as object) as object
    rows = [{ heading: true, label: p.profile.name, avatar: p.profile, rule: false }]
    offered = p.gravatar = true and not p.kid
    picture = offered and p.profile.useGravatar <> false
    if offered then rows.Push({ key: "useGravatar", label: "Use Gravatar", box: picture, checked: false, disabled: false })
    if not picture then rows.Push({ key: "color", label: "Monogram color", verdictColor: profileColorSwatch(p.profile.color), more: true, checked: false, disabled: false })
    return rows
end function

' A disc's color as the server states it, #RRGGBB.
function profileServerColor(disc as string) as string
    return "#" + Mid(disc, 3, 6)
end function

' The disc of the color hex among the eight, compared ignoring case; the
' first for none, as a monogram without one is drawn.
function profileColorSwatch(hex as dynamic) as string
    discs = formatServerColors()
    for each disc in discs
        if hex <> invalid and UCase(hex) = profileServerColor(disc) then return disc
    end for
    return discs[0]
end function

' Whether Who's watching offers p: a profile neither invited nor revoked.
function profilePickable(p as object) as boolean
    return not p.pending and p.revokedAt = invalid
end function

' Preferences' Household page as read-only OptionMenu rows: Me.household's
' name over "Adults", each adult with an invited one marked, then over
' "Kids" each kid; profiles is Me.profiles, owner first, and a revoked
' profile is left out. Each member row's avatar is its profile, for the
' disc.
function profileHousehold(household as object, profiles as object) as object
    rows = [{ key: "household", label: household.name, under: "Adults", checked: false, disabled: false }]
    kids = []
    for each p in profiles
        if p.revokedAt = invalid
            row = { key: "household", label: p.name, avatar: p, checked: false, disabled: false }
            if p.pending = true then row.Append({ verdict: "Invited", tone: "dim" })
            if p.kind = enumAccounts().kid then kids.Push(row) else rows.Push(row)
        end if
    end for
    if kids.Count() > 0 then rows.Peek().under = "Kids"
    rows.Append(kids)
    return rows
end function

' What a language row says: the language's name, or Default while blank,
' which leaves the choice to each title.
function profileLanguageName(code as dynamic) as string
    if profileLanguage(code) = "" then return "Default"
    return formatLanguage(code)
end function

' A language row's list: Default, then the library's languages, each with its
' code and checked while it is the profile's, compared ignoring case. The
' profile's own is listed even where the library has no track in it.
function profileLanguageOptions(current as dynamic, codes as dynamic) as object
    current = profileLanguage(current)
    if codes = invalid then codes = []
    rows = [{ label: "Default", code: "", checked: current = "", disabled: false }]
    found = current = ""
    for each code in codes
        if LCase(code) = LCase(current) then found = true
        rows.Push({ label: formatLanguage(code), code: code, checked: LCase(code) = LCase(current), disabled: false })
    end for
    if not found then rows.Push({ label: formatLanguage(current), code: current, checked: true, disabled: false })
    return rows
end function

' The list a settings row opens: a skip amount's four, a language's, what
' Intros or Credits do, the color's eight discs, or a Home row's actions; a
' box opens none.
function profileChoices(row as object, p as object) as object
    if row.key = "audioLanguage" then return profileLanguageOptions(p.audioLanguage, profileLanguages(p, "audio"))
    if row.key = "subtitleLanguage" then return profileLanguageOptions(p.subtitleLanguage, profileLanguages(p, "subtitle"))
    if row.key = "skipForwardSeconds" then return profileSkipOptions(p.skips.forward)
    if row.key = "skipBackSeconds" then return profileSkipOptions(p.skips.back)
    if row.key = "introSkip" then return p.segments.intro
    if row.key = "creditsSkip" then return p.segments.credits
    if row.key = "homeRows" then return profileHomeActions(p.homeRows, row.home)
    if row.key = "color" then return profileColorOptions(p.profile.color)
    return []
end function

' What choice i of row's list saves: { body } for setProfilePreferences,
' and for a Home row the whole new list as rows and index, where that row
' now is.
function profileChoiceSave(row as object, i as integer, p as object) as object
    if row.key = "homeRows"
        change = profileHomeChange(p.homeRows, row.home, profileHomeActions(p.homeRows, row.home)[i].label)
        return { body: { homeRows: change.rows }, rows: change.rows, index: change.index }
    end if
    body = {}
    if row.key = "audioLanguage" or row.key = "subtitleLanguage"
        body.AddReplace(row.key, profileChoices(row, p)[i].code)
    else if row.key = "color"
        body.AddReplace("color", profileServerColor(formatServerColors()[i]))
    else if row.key = "introSkip" or row.key = "creditsSkip"
        body.AddReplace(row.key, profileChoices(row, p)[i].mode)
    else
        body.AddReplace(row.key, profileSkipOptions(0)[i].seconds)
    end if
    return { body: body }
end function

' Keeps a saved body of profileChoiceSave's on the profile profileId among
' profiles, as the server now has it: a Home row's whole list replaces the
' profile's.
sub profileSaved(profiles as object, profileId as string, body as object)
    for each p in profiles
        if p.id = profileId then p.Append(body)
    end for
end sub

' The profile's Home rows as text, which changes as any row does.
function profileHomeShown(profile as object) as string
    rows = profile.homeRows
    if rows = invalid then rows = []
    return FormatJson(rows)
end function

' The library's languages of kind, audio or subtitle; none until loaded.
function profileLanguages(p as object, kind as string) as object
    if p.languages = invalid then return []
    return p.languages[kind]
end function

' The color picker's grid: a disc of each color, the profile's checked.
function profileColorOptions(current as dynamic) as object
    rows = []
    discs = formatServerColors()
    for i = 0 to discs.Count() - 1
        rows.Push({ swatch: discs[i], checked: current <> invalid and UCase(current) = profileServerColor(discs[i]), disabled: false })
    end for
    return rows
end function

' The label of a list's checked row, "" with none checked.
function profileChecked(options as object) as string
    for each o in options
        if o.checked then return o.label
    end for
    return ""
end function

' A skip amount's menu: the four the server takes, seconds checked.
function profileSkipOptions(seconds as integer) as object
    rows = []
    for each n in [10, 20, 30, 60]
        rows.Push({ label: n.ToStr() + " seconds", seconds: n, checked: n = seconds, disabled: false })
    end for
    return rows
end function

' Home's rows after Resume, Account.homeRows in the profile's order, as
' OptionMenu rows with each one's box; errors, why a row last failed to
' save by its kind, takes the place of its detail.
function profileHomeRows(rows as object, errors = {} as object) as object
    names = { next_up: "Next up", on_now: "On now", occasion: "Occasions", recently_added: "Recently added", new_videos: "New from your channels" }
    out = []
    for each r in rows
        label = names[r.kind]
        if label = invalid then label = r.kind
        row = { key: "homeRows", home: out.Count(), label: label, box: r.enabled, more: true, checked: false, disabled: false }
        if errors[r.kind] <> invalid then row.Append({ detail: errors[r.kind], detailTone: "accent" })
        out.Push(row)
    end for
    return out
end function

' What OK on Home row i offers: its box, and moves that stay in the list.
function profileHomeActions(rows as object, i as integer) as object
    return [
        { label: "Show on Home", box: rows[i].enabled, checked: false, disabled: false }
        { label: "Move up", checked: false, disabled: i = 0 }
        { label: "Move down", checked: false, disabled: i = rows.Count() - 1 }
    ]
end function

' { rows, index }: the whole list setProfilePreferences takes after action
' on row i, and where that row now is; rows stays as it was.
function profileHomeChange(rows as object, i as integer, action as string) as object
    out = []
    for each r in rows
        out.Push({ kind: r.kind, enabled: r.enabled })
    end for
    j = i
    if action = "Show on Home" then out[i].enabled = not out[i].enabled
    if action = "Move up" then j = i - 1
    if action = "Move down" then j = i + 1
    moved = out[i]
    out[i] = out[j]
    out[j] = moved
    return { rows: out, index: j }
end function

' What Who's watching says when unlockProfile, r, fails: a 403 without a
' code of its own is a wrong PIN.
function profileUnlockError(r as object) as string
    if r.code = enumErrors().pinLocked then return "Too many tries. Try again in 15 minutes."
    if r.code = enumErrors().pinRequired then return "This profile needs its PIN."
    if r.status = 403 then return "Wrong PIN."
    return r.message
end function
