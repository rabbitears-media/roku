' possessive.json is the server's fixtures/possessive.json, which make spec
' copies and brs.test.mjs puts at pkg:/: the cases every client shares.
sub testPossessiveMatchesTheServersCases()
    cases = ParseJson(ReadAsciiFile("pkg:/possessive.json")).cases
    assertTrue(cases.Count() > 0, "possessive.json has cases")
    for each c in cases
        assertEqual(possessive(c.name), c.possessive, c.case)
    end for
end sub
