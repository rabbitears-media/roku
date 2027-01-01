function glyphs(rows as object) as object
    out = []
    for each r in rows
        out.Push(r.glyph)
    end for
    return out
end function

function tints(rows as object) as object
    out = []
    for each r in rows
        out.Push(r.glyphColor)
    end for
    return out
end function

function ruled(rows as object) as object
    out = []
    for each r in rows
        out.Push(r.rule)
    end for
    return out
end function

sub testOnlyAnAdultProfileIsAnAdult()
    profiles = [{ id: "a", kind: "adult" }, { id: "k", kind: "kid" }]
    assertEqual([profileIsAdult(profiles, "a"), profileIsAdult(profiles, "k"), profileIsAdult(profiles, "x")], [true, false, false])
end sub

sub testAProfileHidesKidsContentOnlyWhenItsOwnFlagIsOn()
    profiles = [{ id: uid(1), kind: "adult", hideKidsContent: true }, { id: uid(2), kind: "adult" }, { id: uid(3), kind: "kid", hideKidsContent: true }]
    assertEqual(profileHidesKids(profiles, uid(1)), true)
    assertEqual(profileHidesKids(profiles, uid(2)), false, "no flag")
    assertEqual(profileHidesKids(profiles, uid(3)), false, "a kid")
    assertEqual(profileHidesKids(profiles, uid(9)), false, "unknown")
end sub

sub testEveryProfileMenuIsSwitchSettingsSignOut()
    assertEqual(profileMenu(), ["Switch profile", "Settings", "Sign out"])
end sub

sub testRequestsFollowSettingsInTheMenuOfAProfileThatHasThem()
    assertEqual(profileMenu(true), ["Switch profile", "Settings", "Requests", "Sign out"])
    assertEqual(profileMenu(false), profileMenu())
end sub

' What Preferences shows from: the profile's settings and this device's.
function prefs(hides as boolean, forward as integer, back as integer, remember as boolean, skipPin as boolean) as object
    return { hides: hides, skips: { forward: forward, back: back }, remember: { remember: remember, skipPin: skipPin }, homeRows: homeRows(), version: "1.0.250", household: { id: uid(9), name: "Jo's household" }, profiles: [{ id: uid(1), kind: "adult", name: "Jo", pending: false }], kid: false, gravatar: true, profile: { id: uid(1), kind: "adult", name: "Jo", color: "#3C4170" }, autoplay: true, audioLanguage: "", subtitleLanguage: "", languages: { audio: ["eng", "spa"], subtitle: ["eng", "fre"] }, segments: { intro: segmentsOptions("intro", invalid), credits: segmentsOptions("credits", invalid) }, skipSegments: true }
end function

sub testSettingsAreThreeAlphabeticalGroupsRuledApartEachRowWithItsGlyph()
    rows = profileSections(prefs(true, 30, 10, false, false))
    assertEqual(labels(rows), ["Browsing", "Playback", "Account", "Household", "This TV", "Credits", "Troubleshooting", "What's new"])
    assertEqual(glyphs(rows), ["lucide-layout-grid.png", "lucide-circle-play.png", "lucide-circle-user-round.png", "lucide-house.png", "lucide-tv.png", "lucide-scroll-text.png", "lucide-wrench.png", "lucide-sparkles.png"])
    assertEqual(tints(rows), ["0x7FB0E8FF", "0x7FB0E8FF", "0xF2B33DFF", "0xF2B33DFF", "0xF2B33DFF", "0xC7C7CCFF", "0xC7C7CCFF", "0xC7C7CCFF"], "a color a group")
    assertEqual(ruled(rows), [false, true, false, false, true, false, false, false], "a rule under each group but the last")
    for each row in rows
        assertEqual([row.more, row.detail], [true, invalid], row.label + " opens its page and says nothing under it")
    end for
    for i = 0 to 4
        assertEqual(profileSectionView(rows[i].label), "", rows[i].label + " opens no view")
    end for
end sub

sub testWhatsNewIsLastWithTheInstalledVersionAndNoSettings()
    p = prefs(false, 10, 10, false, false)
    row = profileSections(p).Peek()
    assertEqual([row.label, row.verdict, row.tone, row.more], ["What's new", "1.0.250", "dim", true])
    assertEqual(profilePreferences("What's new", p), [])
    assertEqual(profileSectionView(row.label), "WhatsNewView")
end sub

sub testTroubleshootingOpensAViewOfItsOwn()
    p = prefs(false, 10, 10, false, false)
    row = profileSections(p)[6]
    assertEqual([row.label, row.more], ["Troubleshooting", true])
    assertEqual(profilePreferences("Troubleshooting", p), [])
    assertEqual(profileSectionView(row.label), "TroubleshootingView")
end sub

sub testHouseholdSaysItsNameAndListsItsMembers()
    p = prefs(false, 10, 10, false, false)
    row = profileSections(p)[3]
    assertEqual([row.label, row.more], ["Household", true])
    assertEqual(labels(profilePreferences("Household", p)), ["Jo's household", "Jo"])
    p.household = invalid
    assertEqual(labels(profileSections(p)), ["Browsing", "Playback", "Account", "This TV", "Credits", "Troubleshooting", "What's new"], "none without a household")
end sub

sub testBrowsingIsHideKidsContentOverHomesRows()
    rows = profilePreferences("Browsing", prefs(true, 10, 10, false, false))
    assertEqual(labels(rows), ["Hide kids' content", "Recently added", "Next up", "On now", "Occasions", "New from your channels"])
    assertEqual([rows[0].key, rows[0].box, rows[0].rule, rows[0].under], ["hideKidsContent", true, true, "Home · after Resume"])
    assertEqual([rows[1].key, rows[1].home, rows[2].home, rows[5].home], ["homeRows", 0, 1, 4], "each Home row by its place in the list")
    assertEqual(profilePreferences("Browsing", prefs(false, 10, 10, false, false))[0].box, false)
end sub

sub testPlaybackIsAutoplayAndTheTwoSkipAmountsEachSayingItsOwn()
    rows = profilePreferences("Playback", prefs(false, 60, 20, false, false))
    assertEqual(labels(rows), ["Autoplay", "Skip forward", "Skip back", "Intros", "Credits", "Audio language", "Subtitle language"])
    assertEqual([rows[0].key, rows[1].key, rows[2].key, rows[3].key, rows[4].key, rows[5].key, rows[6].key], ["autoplay", "skipForwardSeconds", "skipBackSeconds", "introSkip", "creditsSkip", "audioLanguage", "subtitleLanguage"])
    assertEqual([rows[1].verdict, rows[2].verdict], ["60 seconds", "20 seconds"])
    assertEqual([rows[1].more, rows[2].more, rows[1].checked], [true, true, false])
    assertEqual(rows[0].detail, "Plays what's up next 10 seconds after a title ends.")
    assertEqual(rows[0].box, true)
    p = prefs(false, 60, 20, false, false)
    p.autoplay = false
    assertEqual(profilePreferences("Playback", p)[0].box, false, "off as the profile has it")
end sub

sub testEachLanguageRowSaysItsLanguageElseDefault()
    p = prefs(false, 10, 10, false, false)
    rows = profilePreferences("Playback", p)
    assertEqual([rows[5].verdict, rows[6].verdict, rows[5].more, rows[6].more], ["Default", "Default", true, true], "blank")
    p.audioLanguage = "spa"
    p.subtitleLanguage = "fre"
    rows = profilePreferences("Playback", p)
    assertEqual([rows[5].verdict, rows[6].verdict], ["Spanish", "French"])
end sub

sub testALanguageRowOpensDefaultThenTheLibrarysLanguagesWithItsOwnChecked()
    p = prefs(false, 10, 10, false, false)
    p.audioLanguage = "SPA"
    p.subtitleLanguage = ""
    rows = profilePreferences("Playback", p)
    audio = profileChoices(rows[5], p)
    assertEqual([labels(audio), audio[0].checked, audio[1].checked, audio[2].checked], [["Default", "English", "Spanish"], false, false, true], "case is ignored")
    subtitle = profileChoices(rows[6], p)
    assertEqual([labels(subtitle), subtitle[0].checked], [["Default", "English", "French"], true], "blank checks Default")
end sub

sub testALanguageTheLibraryLacksStaysListedAndChecked()
    p = prefs(false, 10, 10, false, false)
    p.subtitleLanguage = "jpn"
    choices = profileChoices(profilePreferences("Playback", p)[6], p)
    assertEqual([labels(choices), choices[3].checked, choices[3].code], [["Default", "English", "French", "Japanese"], true, "jpn"])
    p.languages = invalid
    assertEqual(labels(profileChoices(profilePreferences("Playback", p)[5], p)), ["Default"], "languages not loaded yet")
end sub

sub testAChosenLanguageSavesItsCodeAndDefaultBlanksIt()
    p = prefs(false, 10, 10, false, false)
    rows = profilePreferences("Playback", p)
    assertEqual(profileChoiceSave(rows[5], 2, p).body, { audioLanguage: "spa" })
    assertEqual(profileChoiceSave(rows[6], 0, p).body, { subtitleLanguage: "" })
    r = apiRequest("setProfilePreferences", { profileId: 3 }, {}, profileChoiceSave(rows[6], 2, p).body)
    assertEqual(r.body, "{" + Chr(34) + "subtitleLanguage" + Chr(34) + ":" + Chr(34) + "fre" + Chr(34) + "}", "spelled as the spec spells it")
    r = apiRequest("setProfilePreferences", { profileId: 3 }, {}, profileChoiceSave(rows[5], 0, p).body)
    assertEqual(r.body, "{" + Chr(34) + "audioLanguage" + Chr(34) + ":" + Chr(34) + Chr(34) + "}", "blank is an empty string")
end sub

sub testIntrosAndCreditsSayTheProfilesModeAndOpenItsThree()
    p = prefs(false, 10, 10, false, false)
    p.segments = { intro: segmentsOptions("intro", { introSkip: "auto" }), credits: segmentsOptions("credits", {}) }
    rows = profilePreferences("Playback", p)
    assertEqual([rows[3].verdict, rows[4].verdict], ["Skip automatically", "Show Skip Credits"], "a profile that never chose shows the button")
    assertEqual([rows[3].more, rows[4].more, rows[3].tone], [true, true, "sub"])
    assertEqual(rows[3].detail, "What the player does in a title's intro.")
    assertEqual(rows[4].detail, "Skipping credits at the end plays what's up next.")
    intro = profileChoices(rows[3], p)
    assertEqual([labels(intro), intro[0].checked, intro[1].checked, intro[2].checked], [["Show Skip Intro", "Skip automatically", "Off"], false, true, false])
    assertEqual(labels(profileChoices(rows[4], p)), ["Show Skip Credits", "Skip automatically", "Off"])
end sub

sub testIntrosAndCreditsShowOnlyWhileTheServerFindsSegments()
    p = prefs(false, 10, 10, false, false)
    p.skipSegments = false
    assertEqual(labels(profilePreferences("Playback", p)), ["Autoplay", "Skip forward", "Skip back", "Audio language", "Subtitle language"], "the server's setting is off")
    p.kid = true
    assertEqual(labels(profilePreferences("Playback", p)), ["Autoplay", "Skip forward", "Skip back", "Audio language", "Subtitle language"], "a kid's too")
    p.skipSegments = true
    assertEqual(labels(profilePreferences("Playback", p)), ["Autoplay", "Skip forward", "Skip back", "Intros", "Credits", "Audio language", "Subtitle language"], "a kid's profile has both settings while it is on")
end sub

sub testAChosenModeSavesItForItsKind()
    p = prefs(false, 10, 10, false, false)
    rows = profilePreferences("Playback", p)
    assertEqual(profileChoiceSave(rows[3], 2, p).body, { introSkip: "off" })
    assertEqual(profileChoiceSave(rows[4], 1, p).body, { creditsSkip: "auto" })
    r = apiRequest("setProfilePreferences", { profileId: 3 }, {}, profileChoiceSave(rows[3], 1, p).body)
    assertEqual(r.body, "{" + Chr(34) + "introSkip" + Chr(34) + ":" + Chr(34) + "auto" + Chr(34) + "}", "spelled as the spec spells it")
end sub

sub testAProfilesLanguageIsBlankUnlessItHasOne()
    assertEqual([profileLanguage(invalid), profileLanguage(""), profileLanguage("eng")], ["", "", "eng"])
end sub

sub testAutoplayIsOnUnlessTheProfileSaysOff()
    assertEqual(profileAutoplay({}), true)
    assertEqual(profileAutoplay({ autoplay: true }), true)
    assertEqual(profileAutoplay({ autoplay: false }), false)
end sub

sub testThisRokuHasSkipPinOnlyWhileRemembered()
    rows = profilePreferences("This TV", prefs(false, 10, 10, true, false))
    assertEqual(labels(rows), ["Remember profile", "Skip PIN"])
    assertEqual([rows[0].key, rows[0].box, rows[1].key, rows[1].box], ["remember", true, "skipPin", false])
    rows = profilePreferences("This TV", prefs(false, 10, 10, false, true))
    assertEqual(labels(rows), ["Remember profile"])
    assertEqual(rows[0].box, false)
end sub

sub testASkipAmountOpensItsFourAndABoxNothing()
    p = prefs(false, 20, 60, true, false)
    playback = profilePreferences("Playback", p)
    assertEqual(profileChoices(playback[0], p), [], "Autoplay is a box")
    playback.Shift()
    forward = profileChoices(playback[0], p)
    assertEqual([labels(forward), forward[1].checked], [["10 seconds", "20 seconds", "30 seconds", "60 seconds"], true])
    assertEqual(profileChoices(playback[1], p)[3].checked, true, "Skip back's own amount")
    assertEqual(profileChoices(profilePreferences("This TV", p)[0], p), [])
    assertEqual(profileChoices(profilePreferences("Browsing", p)[0], p), [])
end sub

sub testAHomeRowOpensItsActions()
    p = prefs(false, 10, 10, false, false)
    browsing = profilePreferences("Browsing", p)
    actions = profileChoices(browsing[2], p)
    assertEqual(labels(actions), ["Show on Home", "Move up", "Move down"])
    assertEqual([actions[0].box, actions[1].disabled, actions[2].disabled], [false, false, false], "Next up, off, second")
    assertEqual(profileChoices(browsing[1], p)[1].disabled, true, "the first cannot move up")
end sub

sub testAChosenAmountSavesItsSeconds()
    p = prefs(false, 10, 10, false, false)
    playback = profilePreferences("Playback", p)
    playback.Shift()
    assertEqual(profileChoiceSave(playback[0], 2, p).body, { skipForwardSeconds: 30 })
    assertEqual(profileChoiceSave(playback[1], 3, p).body, { skipBackSeconds: 60 })
end sub

sub testAHomeRowsActionSavesTheWholeNewList()
    p = prefs(false, 10, 10, false, false)
    browsing = profilePreferences("Browsing", p)
    off = profileChoiceSave(browsing[1], 0, p)
    assertEqual(off.body.homeRows[0], { kind: "recently_added", enabled: false })
    assertEqual([off.body.homeRows.Count(), off.index], [5, 0])
    down = profileChoiceSave(browsing[3], 2, p)
    assertEqual([down.body.homeRows[2].kind, down.body.homeRows[3].kind, down.index], ["occasion", "on_now", 3])
    assertEqual(p.homeRows[2].kind, "on_now", "the profile's list as it was until the save")
end sub

sub testTheActiveProfileElseTheAccount()
    who = { account: { id: uid(1), name: "Ada" }, profiles: [{ id: uid(1), name: "Ada" }, { id: uid(2), name: "Bea" }] }
    assertEqual(profileActive(who, uid(2)).name, "Bea")
    assertEqual(profileActive({ account: { id: uid(1), name: "Ada" }, profiles: [] }, uid(1)).name, "Ada")
end sub

sub testASkipAmountIsOneOfTheFourWithItsOwnChecked()
    rows = profileSkipOptions(30)
    assertEqual(labels(rows), ["10 seconds", "20 seconds", "30 seconds", "60 seconds"])
    assertEqual([rows[0].checked, rows[1].checked, rows[2].checked, rows[3].checked], [false, false, true, false])
    assertEqual([rows[0].seconds, rows[3].seconds], [10, 60])
end sub

sub testUnlockErrorsReadAsTheAppleBoardsWord()
    assertEqual(profileUnlockError({ ok: false, status: 403, code: "pin_locked", message: "locked" }), "Too many tries. Try again in 15 minutes.")
    assertEqual(profileUnlockError({ ok: false, status: 403, code: "forbidden", message: "no" }), "Wrong PIN.")
    assertEqual(profileUnlockError({ ok: false, status: 403, code: "pin_required", message: "needs" }), "This profile needs its PIN.")
    assertEqual(profileUnlockError({ ok: false, status: 0, code: "network", message: "Can't reach the server." }), "Can't reach the server.")
end sub

sub testAFailedSaveSaysWhyUnderItsRow()
    p = prefs(false, 10, 10, false, false)
    rows = profilePreferences("Browsing", p, { "Hide kids' content": "Can't reach the server." })
    assertEqual([rows[0].detail, rows[0].detailTone], ["Can't reach the server.", "accent"])
    assertEqual(rows[1].detailTone, invalid, "the others as they were")
    rows = profilePreferences("Browsing", p, { next_up: "Can't reach the server." })
    assertEqual([rows[2].detail, rows[2].detailTone], ["Can't reach the server.", "accent"], "a Home row by its kind")
    assertEqual(rows[0].detailTone, invalid, "Hide as it was")
    rows = profilePreferences("Playback", p, { "Skip back": "Can't reach the server." })
    assertEqual([rows[2].detail, rows[2].detailTone], ["Can't reach the server.", "accent"])
    assertEqual(rows[1].detailTone, invalid, "Skip forward as it was")
    assertEqual(profilePreferences("Browsing", p)[0].detailTone, invalid)
end sub

' Account.homeRows as the server sends it, in the profile's order.
function homeRows() as object
    return [{ kind: "recently_added", enabled: true }, { kind: "next_up", enabled: false }, { kind: "on_now", enabled: true }, { kind: "occasion", enabled: true }, { kind: "new_videos", enabled: true }]
end function

sub testHomeListsEachRowInTheProfilesOrderWithItsBoxAndNoResume()
    rows = profileHomeRows(homeRows())
    assertEqual(labels(rows), ["Recently added", "Next up", "On now", "Occasions", "New from your channels"])
    assertEqual([rows[0].box, rows[1].box, rows[2].box], [true, false, true])
    assertEqual(rows[1].more, true, "a row opens its actions")
    assertEqual(labels(profileHomeRows([])), [], "none sent, none listed")
end sub

sub testAHomeRowsActionsAreShowAndMovesWithinTheList()
    rows = homeRows()
    first = profileHomeActions(rows, 0)
    assertEqual(labels(first), ["Show on Home", "Move up", "Move down"])
    assertEqual([first[0].box, first[1].disabled, first[2].disabled], [true, true, false])
    last = profileHomeActions(rows, 4)
    assertEqual([last[1].disabled, last[2].disabled], [false, true])
    assertEqual(profileHomeActions(rows, 1)[0].box, false)
end sub

sub testShowingAndMovingAHomeRowMakeTheWholeNewList()
    rows = homeRows()
    off = profileHomeChange(rows, 0, "Show on Home")
    assertEqual(off.rows[0], { kind: "recently_added", enabled: false })
    assertEqual(off.index, 0)
    assertEqual(rows[0].enabled, true, "the profile's list as it was until the save")
    up = profileHomeChange(rows, 2, "Move up")
    assertEqual([up.rows[1].kind, up.rows[2].kind, up.index], ["on_now", "next_up", 1])
    down = profileHomeChange(rows, 2, "Move down")
    assertEqual([down.rows[2].kind, down.rows[3].kind, down.index], ["occasion", "on_now", 3])
    assertEqual(down.rows.Count(), 5, "every kind once")
end sub

sub testAHomeRowThatFailedToSaveSaysWhy()
    rows = profileHomeRows(homeRows(), { next_up: "Can't reach the server." })
    assertEqual([rows[1].detail, rows[1].detailTone], ["Can't reach the server.", "accent"])
    assertEqual(rows[0].detailTone, invalid)
end sub

function members() as object
    return [
        { id: uid(1), kind: "adult", name: "Jo", pending: false, color: "#3C4170", avatarUrl: "/api/v2/profiles/1/avatar" }
        { id: uid(2), kind: "adult", name: "Sam", pending: true, color: "#2E6B5B" }
        { id: uid(3), kind: "kid", name: "Ada", pending: false, color: "#6B3A2E" }
        { id: uid(4), kind: "adult", name: "Rex", pending: false, color: "#5B4A8A", revokedAt: "2026-11-01T00:00:00Z" }
        { id: uid(5), kind: "kid", name: "Mia", pending: false, color: "#8A5A2B" }
        { id: uid(6), kind: "adult", name: "Kim", pending: false, present: true, color: "#2E5B8A" }
    ]
end function

sub testTheHouseholdIsItsNameThenItsAdultsThenItsKids()
    rows = profileHousehold({ id: uid(9), name: "Jo's household" }, members())
    names = []
    for each r in rows
        names.Push(r.label)
    end for
    assertEqual(names, ["Jo's household", "Jo", "Sam", "Kim", "Ada", "Mia"], "revoked left out")
    assertEqual([rows[0].under, rows[3].under], ["Adults", "Kids"], "each heading over its own")
    assertEqual(rows[0].avatar, invalid, "the name has no disc")
    assertEqual([rows[1].avatar.name, rows[1].avatar.avatarUrl, rows[4].avatar.color], ["Jo", "/api/v2/profiles/1/avatar", "#6B3A2E"], "each member's disc")
    assertEqual([rows[1].verdict, rows[2].verdict, rows[2].tone], [invalid, "Invited", "dim"], "an invited adult says so")
    for each r in rows
        assertEqual([r.more, r.checked, r.disabled, r.key], [invalid, false, false, "household"], "read-only, " + r.label)
    end for
end sub

sub testNoKidsMeansNoKidsHeading()
    rows = profileHousehold({ id: uid(9), name: "Jo's household" }, [members()[0]])
    assertEqual(rows.Count(), 2)
    assertEqual(rows[1].under, invalid)
end sub

sub testASavedChoiceIsKeptOnItsProfileAlone()
    profiles = [{ id: uid(1), skipForwardSeconds: 10 }, { id: uid(2), skipForwardSeconds: 10 }]
    profileSaved(profiles, uid(2), { skipForwardSeconds: 30 })
    assertEqual([profiles[0].skipForwardSeconds, profiles[1].skipForwardSeconds], [10, 30])
end sub

sub testASavedHomeRowListReplacesTheProfilesWhole()
    p = prefs(false, 10, 10, false, false)
    save = profileChoiceSave(profilePreferences("Browsing", p)[3], 2, p)
    assertEqual(save.rows, save.body.homeRows, "the list kept is the list sent")
    profiles = [{ id: uid(1), homeRows: p.homeRows }]
    shown = profileHomeShown(profiles[0])
    profileSaved(profiles, uid(1), save.body)
    assertEqual(profiles[0].homeRows, save.rows)
    assertTrue(profileHomeShown(profiles[0]) <> shown, "Home asks for itself again")
    assertEqual(profileHomeShown({ id: uid(2) }), "[]", "none saved")
end sub

sub testAKidsSettingsAreTheSameWithoutHousehold()
    p = prefs(false, 30, 10, true, false)
    p.kid = true
    rows = profileSections(p)
    assertEqual(labels(rows), ["Browsing", "Playback", "Account", "Credits", "Troubleshooting", "What's new"], "no Household or This TV")
    assertEqual(rows.Peek().verdict, "1.0.250")
    assertEqual(labels(profilePreferences("Browsing", p)), ["Recently added", "Next up", "On now", "Occasions", "New from your channels"], "Home's rows alone")
    assertEqual(labels(profilePreferences("Playback", p)), ["Autoplay", "Skip forward", "Skip back", "Intros", "Credits", "Audio language", "Subtitle language"])
    assertEqual([profileSectionView(rows[3].label), profileSectionView(rows[4].label), profileSectionView(rows[5].label)], ["CreditsView", "TroubleshootingView", "WhatsNewView"])
end sub

' The Account page of an adult, or a kid, Jo with the server's Gravatar
' setting gravatar and Jo's own switch useGravatar (absent when invalid).
function account(gravatar as boolean, useGravatar as dynamic, kid as boolean) as object
    p = prefs(false, 10, 10, false, false)
    p.gravatar = gravatar
    p.kid = kid
    p.profile = { id: uid(1), kind: "adult", name: "Jo", color: "#2E6B5B" }
    if kid then p.profile.kind = "kid"
    if useGravatar <> invalid then p.profile.useGravatar = useGravatar
    return p
end function

sub testAccountStartsWithTheAvatarCardThenTheGravatarSwitchAndTheColorPicker()
    p = account(true, false, false)
    rows = profilePreferences("Account", p)
    assertEqual([rows[0].heading, rows[0].label, rows[0].avatar.id], [true, "Jo", uid(1)], "the avatar over the name, no row to focus")
    assertEqual(labels(rows), ["Jo", "Use Gravatar", "Monogram color"])
    assertEqual([rows[1].key, rows[1].box, rows[2].key, rows[2].more, rows[2].verdictColor, rows[2].verdict], ["useGravatar", false, "color", true, "0x2E6B5BFF", invalid])
    p.profile.Delete("color")
    assertEqual(profilePreferences("Account", p)[2].verdictColor, "0x3C4170FF", "no color, the first, as the avatar draws it")
    p.profile.color = "#4a6b2e"
    assertEqual(profilePreferences("Account", p)[2].verdictColor, "0x4A6B2EFF", "the case the server wrote")
end sub

sub testTheGravatarSwitchAndTheColorPickerShowByTheServerTheSwitchAndTheKind()
    ' server setting, the adult's switch (invalid: never set), kid -> the rows after the avatar
    cases = [
        [true, true, false, ["Use Gravatar"]]
        [true, invalid, false, ["Use Gravatar"]]
        [true, false, false, ["Use Gravatar", "Monogram color"]]
        [false, true, false, ["Monogram color"]]
        [false, invalid, false, ["Monogram color"]]
        [false, false, false, ["Monogram color"]]
        [true, true, true, ["Monogram color"]]
        [true, false, true, ["Monogram color"]]
        [false, true, true, ["Monogram color"]]
    ]
    for each c in cases
        rows = profilePreferences("Account", account(c[0], c[1], c[2]))
        rows.Shift()
        assertEqual(labels(rows), c[3], "server " + c[0].ToStr() + ", switch " + FormatJson(c[1]) + ", kid " + c[2].ToStr())
    end for
    assertEqual(profilePreferences("Account", account(true, invalid, false))[1].box, true, "on until set off")
end sub

sub testTheColorPickerIsADiscOfEachColorCheckedAtTheProfilesAndSavesTheChosen()
    p = account(false, invalid, false)
    row = profilePreferences("Account", p)[1]
    choices = profileChoices(row, p)
    swatches = []
    checked = []
    for each c in choices
        swatches.Push(c.swatch)
        checked.Push(c.checked)
    end for
    assertEqual(swatches, formatServerColors(), "the server's eight, in its order")
    assertEqual(checked, [false, true, false, false, false, false, false, false])
    assertEqual([profileChoiceSave(row, 0, p).body, profileChoiceSave(row, 5, p).body, profileChoiceSave(row, 7, p).body], [{ color: "#3C4170" }, { color: "#2E5B8A" }, { color: "#4A6B2E" }], "a disc saves its own color")
    p = account(false, invalid, true)
    assertEqual(profileChoiceSave(profilePreferences("Account", p)[1], 0, p).body, { color: "#3C4170" }, "a kid picks their own")
    p.profile.color = "#2e6b5b"
    assertEqual(profileChoices(row, p)[1].checked, true, "the case the server wrote")
end sub
