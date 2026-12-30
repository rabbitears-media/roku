' Downloads each url wanted, eight at a time, into a cachefs: file that a
' later launch reuses, and sets
' the uri of every poster that wants it to the file once it lands; a poster
' whose download fails is left as it is. Runs for the app's life.
sub init()
    m.top.functionName = "work"
end sub

sub work()
    port = CreateObject("roMessagePort")
    m.top.observeField("want", port)
    m.top.observeField("forget", port)
    ' A transfer is reused only as set up for the token and mode in use.
    m.global.observeField("token", port)
    m.global.observeField("trust", port)
    ' shortcut: a fixed 16 MB of cachefs:, which is RAM; measure on the
    ' smallest Roku before raising it.
    s = artNew(16 * 1024 * 1024)
    fs = CreateObject("roFileSystem")
    fs.CreateDirectory(artDir())
    for each name in ListDir(artDir())
        if Left(name, 2) <> "r-"
            DeleteFile(artDir() + name)
        else
            stat = fs.Stat(artDir() + name)
            if stat <> invalid and stat.size <> invalid then artAdopt(s, artDir() + name, stat.size)
        end if
    end for
    for each old in artTrim(s, "")
        DeleteFile(old)
    end for
    active = {}
    ' Transfers done with a download, free for the next, as each new one may
    ' cost a TLS handshake; era counts the changes of token or mode.
    idle = []
    era = 0
    serial = 0
    while true
        msg = Wait(0, port)
        if Type(msg) = "roSGNodeEvent" and msg.getField() = "forget"
            artForget(s, artExists)
        else if Type(msg) = "roSGNodeEvent" and msg.getField() <> "want"
            idle = []
            era = era + 1
        else if Type(msg) = "roSGNodeEvent"
            w = msg.getData()
            file = artWant(s, w.url, w.poster)
            ' The system may have freed the file since it was kept.
            if file <> "" and not fs.Exists(file)
                artLost(s, w.url)
                file = artWant(s, w.url, w.poster)
            end if
            if file <> "" then w.poster.uri = file
        else if Type(msg) = "roUrlEvent" and msg.GetInt() = 1
            id = msg.GetSourceIdentity().ToStr()
            t = active[id]
            active.Delete(id)
            if t <> invalid
                landed(s, t, msg)
                if t.era = era then idle.Push(t.xfer)
            end if
        end if
        while active.Count() < 8
            url = artNext(s, artAlive)
            if url = "" then exit while
            serial = serial + 1
            xfer = idle.Pop()
            if xfer = invalid then xfer = artFetch(port)
            xfer.SetUrl(url)
            t = { url: url, file: artDir() + "t-" + serial.ToStr(), xfer: xfer, era: era }
            if t.xfer.AsyncGetToFile(t.file)
                active[t.xfer.GetIdentity().ToStr()] = t
            else
                artDone(s, url, "", 0)
            end if
        end while
    end while
end sub

' A poster no longer in the scene, as one scrolled away and redrawn, needs
' nothing.
function artAlive(poster as object) as boolean
    return poster.getParent() <> invalid
end function

function artExists(file as string) as boolean
    return CreateObject("roFileSystem").Exists(file)
end function

function artFetch(port as object) as object
    xfer = CreateObject("roUrlTransfer")
    xfer.SetMessagePort(port)
    trustSetup(xfer, m.global.trust)
    headers = trustHeaders(CreateObject("roAppInfo"), CreateObject("roDeviceInfo"), m.global.token, m.global.trust)
    for each name in headers
        xfer.AddHeader(name, headers[name])
    end for
    return xfer
end function

' A Poster reads an image file by its extension.
sub landed(s as object, t as object, msg as object)
    if msg.GetResponseCode() <> 200
        DeleteFile(t.file)
        artDone(s, t.url, "", 0)
        return
    end if
    kind = ""
    headers = msg.GetResponseHeaders()
    if headers <> invalid and headers["content-type"] <> invalid then kind = headers["content-type"]
    file = artDir() + cacheName(t.url) + artExtension(kind)
    MoveFile(t.file, file)
    stat = CreateObject("roFileSystem").Stat(file)
    bytes = 0
    if stat <> invalid and stat.size <> invalid then bytes = stat.size
    out = artDone(s, t.url, file, bytes)
    for each p in out.posters
        p.uri = file
    end for
    for each old in out.evict
        DeleteFile(old)
    end for
end sub
