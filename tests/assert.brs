' Each failed check prints one FAIL line, which tests/brs.test.mjs reports.
sub assertEqual(actual as dynamic, expected as dynamic, label = "" as string)
    a = FormatJson({ v: actual })
    e = FormatJson({ v: expected })
    ' FormatJson gives "" for a value it cannot serialize, whatever the value.
    if a = "" or e = "" then
        print "FAIL " + GetGlobalAA().test + " " + label + ": cannot compare a value brs cannot serialize"
    else if a <> e then
        print "FAIL " + GetGlobalAA().test + " " + label + ": got " + a + ", want " + e
    end if
end sub

sub assertTrue(actual as boolean, label = "" as string)
    if not actual then print "FAIL " + GetGlobalAA().test + " " + label
end sub

' A UUIDv7 as the server gives ids, its last digits n, for fixtures.
function uid(n as integer) as string
    digits = n.ToStr()
    return "019ac3e0-5b2a-7c3d-8e4f-" + string(12 - Len(digits), "0") + digits
end function

' The label of each row.
function labels(rows as object) as object
    out = []
    for each r in rows
        out.Push(r.label)
    end for
    return out
end function
