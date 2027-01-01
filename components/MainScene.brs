sub init()
    m.top.backgroundURI = ""
    m.top.backgroundColor = uiColor("ground")
    ' stateVersion rises on a resync, for a write of this device's that
    ' moves no watch state nor a playlist, as a star, and for a queued one
    ' the server refused; views that show the profile's state reload;
    ' shownVersion rises as a view is uncovered. locked holds while Who's watching shows.
    m.global.addFields({ server: "", serverName: "", serverVersion: "", token: "", discovered: false, me: {}, profileId: "", servers: [], decoder: {}, stateVersion: 0, shownVersion: 0, locked: false, signedOut: false })
    ' server is the base in use and trust how it is reached, as
    ' lib/trust.brs names the modes; hint is the base kept, which differs
    ' only while a public server is reached on this network. serverId and
    ' serverCert are its key. proofs is what ApiTasks keep of each base's
    ' Health, as trustProved reads it. An ApiTask that finds the server
    ' lost sets rediscover to { since }, and the scene answers each search
    ' it runs on rediscovered, { gen, found, at }, at the second it ended.
    ' health is the Health the server last answered, which serverHas reads;
    ' empty until it answers, so a feature stays off until then.
    m.global.addFields({ trust: enumTrustModes().stock, hint: "", serverId: "", serverCert: "", proofs: {}, health: {} })
    m.global.addField("rediscover", "assocarray", true)
    m.global.addField("rediscovered", "assocarray", true)
    m.global.rediscovered = { gen: 0, found: false }
    m.global.observeFieldScoped("rediscover", "onRediscover")
    m.finding = false
    ' Fetches artwork the scene's HTTP agent cannot, through uiServerImage,
    ' which asks only while the server is reached other than with the stock
    ' certificates; onTrust starts it the first time that is so.
    m.global.addFields({ art: CreateObject("roSGNode", "ArtTask") })
    m.global.observeFieldScoped("trust", "onTrust")
    m.global.observeFieldScoped("locked", "onLocked")
    m.global.observeFieldScoped("signedOut", "onSignedOutHere")
    ' The server's live events: stationVersion, playlistVersion and
    ' libraryVersion rise for a batch naming their kind, and with
    ' stateVersion for a resync; live holds each batch as { events }, for
    ' the player and details to read their own from.
    m.global.addFields({ stationVersion: 0, playlistVersion: 0, libraryVersion: 0, hideVersion: 0 })
    ' requestScreens counts the open Requests screens; the poll follows
    ' request events only while it is above zero.
    m.global.addFields({ requestScreens: 0 })
    m.followsRequests = false
    m.global.observeFieldScoped("requestScreens", "onRequestScreens")
    m.global.addField("live", "assocarray", true)
    ' watch holds { ids } of the titles, playlists and collections whose
    ' watch state moved, for the views that show them. A view sets wrote to
    ' { request, data, status } of a write of its own the server took, or
    ' the queue kept (202), as netWrote.
    m.global.addField("watch", "assocarray", true)
    m.global.addField("wrote", "assocarray", true)
    m.global.observeFieldScoped("wrote", "onWrote")
    m.wrote = {}
    ' What ApiTask keeps: cacheExpired is the second of the last write the
    ' server answered.
    m.global.addFields({ cacheExpired: 0 })
    ' The last local check, as lib/localcheck.brs reads it.
    m.global.addFields({ home: { url: "", at: 0 } })
    ' HomeView says each answer of the server's Home as it draws it.
    m.global.addField("homeLoaded", "boolean", true)
    m.global.observeFieldScoped("homeLoaded", "onHomeLoaded")
    ' An ApiTask sets clientError to an error to report.
    m.global.addField("clientError", "assocarray", true)
    m.global.observeFieldScoped("clientError", "onClientError")
    m.reported = {}
    ' The last 10 errors reported, which Troubleshooting lists.
    m.global.addField("recentErrors", "array", false)
    m.live = { cursor: "", waitMs: 1000 }
    m.held = invalid
    m.liveTimer = uiTimer(1, false, "follow")
    m.sayTimer = uiTimer(4, false, "onSaid")
    ' Music plays on under every view until a video plays or Who's watching shows.
    m.global.addFields({ music: m.top.CreateChild("MusicPlayer") })
    ' Writes wait in the queue for the server; ApiTask hands them over.
    m.global.addFields({ queue: CreateObject("roSGNode", "QueueTask") })
    m.global.queue.observeFieldScoped("notice", "onQueueNotice")
    m.global.queue.control = "run"
    m.stack = []
    m.pending = invalid
    m.launch = { launched: false, inDialog: false }
    registryDropStale()
    s = sessionRead()
    ' SignInView says why a stored server that is not secure goes unused.
    if not apiSecure(s.server) then s.token = ""
    sessionUse(s.server, s.token)
    m.global.hint = s.server
    m.global.discovered = s.discovered
    m.global.serverName = s.serverName
    m.global.serverVersion = s.serverVersion
    m.global.serverId = s.serverId
    m.global.serverCert = s.serverCert
    if s.pinned and s.serverCert <> "" then m.global.trust = enumTrustModes().pin
    ' Signed in, the server's name is asked once Me answers.
    if s.server <> "" and s.token = "" then brandRefresh()
    m.discovery = invalid
    if s.token = "" or not s.discovered then discover()
    ' The views go under the Join banner and the launch's splash, which
    ' holds focus until it lifts.
    m.screens = m.top.CreateChild("Group")
    ' The mini player rides over the views and under the banner; place sets
    ' where, and whether it shows, as the music and the views change.
    m.chipLayer = m.top.CreateChild("Group")
    m.chip = m.chipLayer.CreateChild("NowChip")
    m.chip.translation = [uiMargin(), 48]
    m.chip.visible = false
    m.global.music.observeFieldScoped("now", "place")
    m.banner = m.top.CreateChild("Group")
    m.offers = []
    m.offer = invalid
    ' The ids of the Watch togethers dismissed until the app restarts.
    m.dismissed = {}
    m.splash = m.top.CreateChild("LaunchSplash")
    m.splash.observeFieldScoped("lifted", "onLifted")
    m.splash.setFocus(true)
    ' The launch's failed reply, kept for cantReach until the splash lifts.
    m.unreached = invalid
    if s.token = ""
        root("SignInView", {})
    else
        m.splash.stages = ["account", "home"]
        m.splash.begin = "account"
        meAsk()
    end if
end sub

' The views pushed under it take focus, and say their beacons, only now.
sub onLifted()
    m.splash = invalid
    for each v in m.stack
        beacons(v.subtype())
    end for
    if m.stack.Count() > 0 then m.stack.Peek().setFocus(true)
    if m.unreached <> invalid then cantReach(m.unreached)
end sub

sub onHomeLoaded()
    if m.splash <> invalid then m.splash.handOff = true
end sub

' Asks once a run what answers on this network: at launch, unless signed in
' to a server that answered here before, else as sign-in opens.
sub discover()
    if m.discovery <> invalid then return
    m.discovery = CreateObject("roSGNode", "DiscoveryTask")
    m.discovery.observeFieldScoped("servers", "onServers")
    m.discovery.control = "run"
end sub

' A server counts as on this network once it answered discovery here, and
' is saved as such for later launches.
sub onServers(event as object)
    m.global.servers = event.getData()
    if m.global.discovered or not discoveryFound(m.global.server, m.global.servers) then return
    sessionDiscovered()
end sub

' The server's key from its Me: kept for a session that lacks it, and a
' plain HTTP session moves to https with it once the server presents it.
sub keyFrom(me as object)
    key = trustKey(me)
    if key = invalid or m.global.server <> m.global.hint then return
    if serverPlain(m.global.server)
        m.upgrade = { base: trustUpgrade(m.global.server, key), key: key }
        netLoad("trust", m.upgrade, "onUpgraded")
    else if key.serverId <> m.global.serverId or key.certificate <> m.global.serverCert
        sessionKeep(key)
        sessionStore()
    end if
end sub

' Drops the plain HTTP opt-in kept with the old base.
sub onUpgraded(event as object)
    if not event.getData().ok or m.global.server <> m.global.hint then return
    sessionMove(m.upgrade.base, enumTrustModes().pin)
    sessionKeep(m.upgrade.key)
    sessionStore()
end sub

' A poster is drawn only from an answer of the server, which comes after
' the mode it is reached in is set, so the loader runs before the first
' poster asks it.
sub onTrust()
    if m.global.trust = enumTrustModes().stock then return
    m.global.unobserveFieldScoped("trust")
    m.global.art.control = "run"
end sub

' One search at a time, and none for the requests a search already
' answered: those began before it ended.
sub onRediscover(event as object)
    if not trustRuns(event.getData().since, m.global.rediscovered.gen, m.finding) then return
    m.finding = true
    m.finder = CreateObject("roSGNode", "DiscoveryTask")
    m.finder.serverId = m.global.serverId
    m.finder.observeFieldScoped("found", "onFound")
    m.finder.control = "run"
end sub

' A server kept by a public https address is reached where it was found
' for now; any other's new address is kept.
sub onFound(event as object)
    base = event.getData()
    m.finding = false
    if base <> ""
        public = trustPublic(m.global.hint, sessionRead().pinned)
        sessionMove(base, enumTrustModes().pin)
        if not public then sessionStore()
    end if
    m.global.rediscovered = { gen: m.global.rediscovered.gen + 1, found: base <> "", at: CreateObject("roDateTime").AsSeconds() }
end sub

sub meAsk()
    netLoad("checked", { op: "getMe", params: {}, query: {}, reads: "me" }, "onMe")
end sub

sub onMe(event as object)
    r = event.getData()
    if r.ok
        keyFrom(r.data)
        brandRefresh()
        sessionMe(r.data)
        start = rememberLaunch(rememberRead(r.data), r.data)
        if start.go = "who"
            pick({})
        else if start.go = "pin"
            pick({ pinFor: start.profile })
        else if start.go = "unlock"
            if m.splash <> invalid then m.splash.begin = "profile"
            netCall("unlockProfile", { profileId: start.profile.id }, {}, {}, "onRemembered")
        else
            home()
        end if
    else if apiSignedOut(r)
        forgotten()
    else if m.splash <> invalid
        ' Asked once the splash has lifted, over the scene's ground.
        m.unreached = r
        m.splash.handOff = true
    else
        cantReach(r)
    end if
end sub

' r, the launch's failed reply, names the server's mismatch when it
' answered with what this build can't use; else the server is out of
' reach. Either way the sign-in is kept.
sub cantReach(r as object)
    m.unreached = invalid
    d = CreateObject("roSGNode", "StandardMessageDialog")
    d.title = "Can't reach your server"
    d.message = [serverShown(m.global.server)]
    if r.code = enumAppErrors().mismatch
        d.title = r.title
        d.message = [r.detail]
    end if
    d.buttons = ["Try again", "Sign out"]
    d.observeFieldScoped("buttonSelected", "onRetry")
    ' Back on the dialog is Try again, which keeps the sign-in.
    d.observeFieldScoped("wasClosed", "onRetry")
    m.top.dialog = d
    beacons("StandardMessageDialog")
end sub

sub onRemembered(event as object)
    if event.getData().ok then home() else pick({})
end sub

' The launch found the profile unlocked, whatever a reply said before.
sub home()
    m.global.locked = false
    root("TabsView", {})
    route()
end sub

sub onRetry(event as object)
    d = event.getRoSGNode()
    d.unobserveFieldScoped("wasClosed")
    d.close = true
    if event.getField() = "wasClosed" or event.getData() = 0
        meAsk()
    else
        ' The server can't be told, so this device forgets its token alone.
        sessionClear()
        root("SignInView", {})
    end if
end sub

sub onDeepLink(event as object)
    m.pending = deepLinkRoute(event.getData())
    if m.global.me.Count() > 0 and not m.global.locked then route()
end sub

' Who's watching is the only view while the device is locked, so Back
' leaves the app rather than return to browsing.
sub pick(params as object)
    root("WhoView", params)
    m.global.locked = true
end sub

' The server signed this device out, as when it was removed elsewhere.
sub onSignedOutHere()
    if not m.global.signedOut then return
    m.global.signedOut = false
    forgotten()
end sub

' Once however many replies say so: the first clears the token.
sub forgotten()
    if m.global.token = "" then return
    sessionClear()
    m.global.me = {}
    m.global.locked = false
    root("SignInView", {})
end sub

' Before the launch's first view, the launch decides whether Who's watching shows.
sub onLocked()
    if m.stack.Count() = 0 then return
    if m.global.locked and m.stack.Peek().subtype() <> "WhoView" then pick({})
end sub

' Follows the server's live events while a profile is active, one held
' poll after another, from when the tabs open; a call drops the poll in
' flight.
sub follow()
    m.liveTimer.control = "stop"
    if m.global.locked or m.global.token = "" then return
    netCall("listEvents", {}, liveQuery(m.live.cursor, m.global.requestScreens > 0), invalid, "onEvents")
end sub

' The first Requests screen to open, and the last to close, change the
' kinds the poll names, so the held one asks again.
sub onRequestScreens()
    following = m.global.requestScreens > 0
    if following = m.followsRequests then return
    m.followsRequests = following
    follow()
end sub

sub onEvents(event as object)
    took = liveStep(m.live, event.getData())
    m.live = took.state
    if took.events <> invalid then tell(took.events)
    if took.done then return
    if took.waitMs > 0
        m.liveTimer.duration = took.waitMs / 1000
        m.liveTimer.control = "start"
    else
        follow()
    end if
end sub

' Views reload as their counter rises, and those a watch change touches as
' watch names it. Under the player they wait for it to close, so that a
' library is not read again while a title plays; it is told then what was
' heard, as liveHeld keeps it.
sub tell(events as object)
    if m.global.locked or m.global.me.device = invalid then return
    events = liveUnechoed(events, m.wrote, UpTime(0))
    if events = invalid then return
    m.global.live = { events: events }
    if m.stack.Peek().subtype() = "PlayerView"
        m.held = liveHeld(m.held, events)
        return
    end if
    watched = liveWatched(events)
    ' The views it reaches read from the server, not what is kept.
    if watched <> invalid or events.Count() = 0 then m.global.cacheExpired = CreateObject("roDateTime").AsSeconds()
    if watched <> invalid then m.global.watch = watched
    if liveMoves(events) then m.global.stateVersion = m.global.stateVersion + 1
    if liveNames(events, "station") then m.global.stationVersion = m.global.stationVersion + 1
    if liveNames(events, "playlist") then m.global.playlistVersion = m.global.playlistVersion + 1
    if liveNames(events, "library") then m.global.libraryVersion = m.global.libraryVersion + 1
    if liveNames(events, "household") then netCall("getMe", {}, {}, invalid, "onPreferences")
    if liveNames(events, "watch_together") then offersAsk()
end sub

' A write of this device's reaches the views that show what it moved at
' once, and its echo from the server is dropped; the echo of one the queue
' only kept is told, as it has the views read what the server derived from
' it once sent. One that moves no watch state nor a playlist, as a star or
' an audience, has every view that shows the profile's state read again.
sub onWrote(event as object)
    w = event.getData()
    wrote = liveWrote(w.request, w.data)
    now = UpTime(0)
    for each id in m.wrote.Keys()
        if now - m.wrote[id] > limitSeconds("echo") then m.wrote.Delete(id)
    end for
    if w.status <> 202
        for each id in wrote.ids
            m.wrote[id] = now
        end for
    end if
    if wrote.kind = "watch"
        m.global.watch = { ids: wrote.ids }
    else if wrote.kind = "playlist"
        m.global.playlistVersion = m.global.playlistVersion + 1
    else
        m.global.stateVersion = m.global.stateVersion + 1
    end if
end sub

' The Join banner over every view but the player: the newest Watch
' together this TV is not in and has not dismissed. It pushes the views
' down, and takes focus only from Up at a view's top.
sub offersAsk()
    if m.global.locked or m.global.token = "" then return
    netCall("listWatchTogethers", {}, {}, invalid, "onOffers")
end sub

sub onOffers(event as object)
    r = event.getData()
    if r.ok then m.offers = r.data.items
    bannerDraw()
end sub

sub bannerDraw()
    top = ""
    if m.stack.Count() > 0 then top = m.stack.Peek().subtype()
    w = togetherBannerFor(top, m.offers, m.global.profileId, m.dismissed)
    focused = m.banner.isInFocusChain()
    uiClear(m.banner)
    m.offer = w
    if w = invalid
        place()
        if focused then m.stack.Peek().setFocus(true)
        return
    end if
    uiRect(m.banner, 0, 0, uiScreenWidth(), 120, uiColor("ground"))
    uiRect(m.banner, 0, 0, uiScreenWidth(), 120, uiColor("accentTint"))
    m.join = uiButton(m.banner, "join", "Join", "p", 0, 28, true)
    m.dismiss = uiButton(m.banner, "dismiss", "Dismiss", "s", 0, 28, true)
    right = 1824 - Int(m.dismiss.boundingRect().width)
    m.dismiss.translation = [right, 28]
    right = right - 24 - Int(m.join.boundingRect().width)
    m.join.translation = [right, 28]
    x = uiMargin()
    for each p in togetherPeople(w)
        uiAvatar(m.banner, togetherFace(p, m.global.me.profiles), x, 28, 64)
        x = x + 76
    end for
    x = x + 12
    l = uiLabel(m.banner, togetherBanner(w), 30, false, "text", x, 0, right - x - 48)
    l.height = 120
    l.vertAlign = "center"
    l.maxLines = 2
    place()
    if focused then m.join.setFocus(true)
end sub

' The Join banner pushes the views and the mini player down; the mini
' player pushes the views, but the tab bar, further.
sub place()
    top = ""
    if m.stack.Count() > 0 then top = m.stack.Peek().subtype()
    down = 0
    if m.offer <> invalid then down = 120
    now = m.global.music.now
    m.chip.visible = chipShown(top, now)
    m.chipLayer.translation = [0, down]
    m.screens.translation = [0, down + chipRoom(top, now)]
    if not m.chip.visible and m.chip.isInFocusChain() and m.stack.Count() > 0 then m.stack.Peek().setFocus(true)
end sub

' Up from a view's top reaches the mini player, OK on it opens Now playing,
' and Down or Back return to the view.
function chipKeyed(key as string) as boolean
    if m.splash <> invalid or m.stack.Count() = 0 or m.banner.isInFocusChain() then return false
    act = chipKey(key, m.chip.isInFocusChain(), m.chip.visible, m.offer <> invalid)
    if act = "focus" then m.chip.setFocus(true)
    if act = "view" then m.stack.Peek().setFocus(true)
    if act = "open"
        leaveBehind(m.stack.Peek())
        push("details", { to: "details", view: "NowPlayingView" })
    end if
    return act <> ""
end function

' Up from a view's top reaches Join; on the banner Left and Right move, OK
' acts, and Down or Back go back to the view.
function bannerKey(key as string) as boolean
    if m.offer = invalid or m.splash <> invalid then return false
    act = togetherBannerKey(key, m.banner.isInFocusChain(), m.join.hasFocus(), m.dismiss.hasFocus())
    if act = "join" then m.join.setFocus(true)
    if act = "dismiss" then m.dismiss.setFocus(true)
    if act = "view" then m.stack.Peek().setFocus(true)
    if act = "joinOffer" then joinOffer()
    if act = "dismissOffer" then dismissOffer()
    return act <> ""
end function

sub joinOffer()
    netCall("joinWatchTogether", { watchTogetherId: m.offer.id }, {}, invalid, "onJoinedOffer")
end sub

' Joined, the title's details open; one that plays opens the player from
' there.
sub onJoinedOffer(event as object)
    r = event.getData()
    if r.ok
        if m.stack.Count() > 0 then leaveBehind(m.stack.Peek())
        push("details", togetherDetails(r.data))
    else
        say(r.message)
    end if
    offersAsk()
end sub

sub dismissOffer()
    m.dismissed.AddReplace(m.offer.id, true)
    bannerDraw()
end sub

' The household as another device left it: names, colors, PINs and new
' profiles show at once. A profile's Hide kids' content saved there applies
' here as one saved in Preferences does: the tabs rebuild as the server now
' answers.
sub onPreferences(event as object)
    r = event.getData()
    if not r.ok or m.global.locked or m.global.me.activeProfileId = invalid then return
    if r.data.activeProfileId <> m.global.me.activeProfileId then return
    moved = liveHideMoved(m.global.me, r.data)
    m.global.me = r.data
    if moved then m.global.hideVersion = m.global.hideVersion + 1
end sub

' Only a signed-in device reports, and each error once a run.
sub onClientError(event as object)
    if m.global.token = "" then return
    e = event.getData()
    at = CreateObject("roDateTime").ToISOString()
    m.global.recentErrors = troubleKeep(m.global.recentErrors, e, at)
    if not reportFresh(m.reported, e) then return
    body = reportBody(CreateObject("roAppInfo").GetVersion(), CreateObject("roDeviceInfo").GetOSVersion(), e, at)
    netCall("reportClientErrors", {}, {}, body, "onErrorsSent")
end sub

sub onQueueNotice(event as object)
    say(event.getData())
end sub

' A report is sent once, whatever the answer.
sub onErrorsSent()
end sub

' A line over whatever is up for a few seconds, as Moved to Living Room.
sub say(text as string)
    onSaid()
    m.said = m.top.CreateChild("Group")
    shape = uiShape(m.said, 16, 0, 0, 0, 88, uiColor("raised"))
    l = uiLabel(m.said, text, 36, true, "text", 40, 0)
    l.height = 88
    l.vertAlign = "center"
    w = Int(l.boundingRect().width) + 80
    shape.width = w
    m.said.translation = [(uiScreenWidth() - w) \ 2, 900]
    m.sayTimer.control = "start"
end sub

sub onSaid()
    if m.said <> invalid then m.top.removeChild(m.said)
    m.said = invalid
end sub

' Opens a waiting deep link once a profile is active.
sub route()
    if m.pending = invalid then return
    netCall("getItem", { itemId: m.pending.itemId }, {}, invalid, "onDeepItem")
end sub

sub onDeepItem(event as object)
    r = event.getData()
    link = m.pending
    m.pending = invalid
    if not r.ok or link = invalid then return
    while m.stack.Count() > 1
        pop()
    end while
    push(deepLinkView(link, r.data), { item: r.data, itemId: r.data.id })
end sub

' The views behind the player hear what its end moved as the server's
' playback event.
sub onEnded()
end sub

sub onLeft()
end sub

sub onNavigate(event as object)
    n = event.getData()
    release(n)
    if n.to = "back"
        ' Requests turned off under a Requests screen: Me says so again.
        if n.requestsOff = true then netCall("getMe", {}, {}, invalid, "onPreferences")
        v = event.getRoSGNode()
        if v.isSameNode(m.stack.Peek()) then pop() else unstack(v)
        if n.notice <> invalid then say(n.notice)
    else if n.to = "details" or n.to = "player"
        ' A replacing view takes the asking one's place, so Back skips it.
        if n.replace <> invalid and n.replace then pop()
        ' A details page covered by another one leaves its Watch together; a player follows it.
        if n.to = "details" and m.stack.Count() > 0 then leaveBehind(m.stack.Peek())
        push(n.to, n)
    else if n.to = "WhoView"
        pick({})
    else if n.to = "next"
        ' The player takes its own place: the views behind stay covered,
        ' and hear what it moved once the last one closes.
        drop(m.stack.Pop())
        push("player", n)
    else
        root(n.to, n)
        if n.to = "TabsView" then route()
    end if
end sub

' Ends what a leaving view held open, { endSession, endPositionMs,
' leaveTogether, leaveScope }. The player may be gone before its session's end is sent.
sub release(n as object)
    if n.endSession <> invalid then netCall("endPlayback", { sessionId: n.endSession }, { positionMs: n.endPositionMs }, invalid, "onEnded")
    leaving = togetherLeaveCall(n)
    if leaving <> invalid then netCall(leaving.op, leaving.params, leaving.query, invalid, "onLeft")
end sub

' A covered view that leaves, as Now playing does when the music stops,
' goes from under the views over it.
sub unstack(v as object)
    for i = 0 to m.stack.Count() - 1
        if m.stack[i].isSameNode(v)
            m.stack.Delete(i)
            drop(v)
            return
        end if
    end for
end sub

function make(name as string, params as object) as object
    if name = "details"
        name = "DetailsView"
        if params.item <> invalid and params.item.kind = enumKinds().season then name = "SeasonView"
        if params.view <> invalid then name = params.view
    else if name = "player"
        name = "PlayerView"
    end if
    v = CreateObject("roSGNode", name)
    v.observeFieldScoped("navigate", "onNavigate")
    v.params = params
    return v
end function

sub push(name as string, params as object)
    if name = "player" then m.global.music.command = { op: "hold" }
    v = make(name, params)
    if m.stack.Count() > 0 then m.stack.Peek().visible = false
    m.screens.appendChild(v)
    m.stack.Push(v)
    bannerDraw()
    if m.splash <> invalid then return
    v.setFocus(true)
    beacons(name)
end sub

sub beacons(view as string)
    for each b in launchBeacons(m.launch, view)
        m.top.signalBeacon(b)
    end for
end sub

sub pop()
    if m.stack.Count() < 2 then return
    drop(m.stack.Pop())
    top = m.stack.Peek()
    top.visible = true
    m.global.shownVersion = m.global.shownVersion + 1
    top.setFocus(true)
    bannerDraw()
    if m.held = invalid then return
    held = m.held
    m.held = invalid
    tell(held)
end sub

' A view taken off the screen may still hear an answer or an observer;
' whatever it asks for then is not followed. One with a close function
' stops there and names what it held open.
sub drop(v as object)
    v.unobserveFieldScoped("navigate")
    held = v.callFunc("close")
    if held <> invalid then release(held)
    leaveBehind(v)
    m.screens.removeChild(v)
end sub

' A view with a leaveTogether function names the Watch together it is in.
sub leaveBehind(v as object)
    held = v.callFunc("leaveTogether")
    if held <> invalid then release(held)
end sub

sub root(name as string, params as object)
    m.global.music.command = { op: "stop" }
    for each v in m.stack
        drop(v)
    end for
    m.stack = []
    m.offers = []
    m.held = invalid
    if name = "SignInView"
        ' A session's poll and cursor mean nothing to the next sign-in.
        m.liveTimer.control = "stop"
        netDrop("onEvents")
        m.live = { cursor: "", waitMs: 1000 }
        discover()
    end if
    push(name, params)
    if name = "TabsView"
        follow()
        offersAsk()
    end if
    ' Home's own answer hands the launch off; any other view is where it ends.
    if m.splash = invalid then return
    if name = "TabsView" then m.splash.begin = "home" else m.splash.handOff = true
end sub

' Back climbs one level; at the bottom of the stack it leaves the app.
' Transport keys no view used go to the music.
function onKeyEvent(key as string, press as boolean) as boolean
    op = { play: "toggle", rewind: "previous", fastforward: "next" }[key]
    if press and op <> invalid and m.global.music.now.song <> invalid
        m.global.music.command = { op: op }
        return true
    end if
    if press and chipKeyed(key) then return true
    if press and bannerKey(key) then return true
    if not press or key <> "back" then return false
    if m.stack.Count() > 1
        pop()
    else
        m.top.exit = true
    end if
    return true
end function

' Deletes what rememberStale and registryLegacy name from the registry.
sub registryDropStale()
    r = registryOpen()
    keys = r.GetKeyList()
    stale = rememberStale(keys)
    stale.Append(registryLegacy(keys))
    for each key in stale
        r.Delete(key)
    end for
    if stale.Count() > 0 then r.Flush()
end sub
