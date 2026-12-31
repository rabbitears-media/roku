sub testARetryWaitDoublesFromOneSecondUpToThirty()
    waits = []
    wait = 0
    for i = 1 to 7
        wait = limitBackoffMs(wait)
        waits.Push(wait)
    end for
    assertEqual(waits, [1000, 2000, 4000, 8000, 16000, 30000, 30000])
    assertEqual(limitBackoffMs(999), 1000, "below a second starts at one")
    assertEqual(limitBackoffMs(14000), 28000)
    assertEqual(limitBackoffMs(15000), 30000)
    assertEqual(limitBackoffMs(45000), 30000, "never past thirty")
end sub

sub testAReloadReadsRowsUpToTheOneItKeepsInFocus()
    assertEqual(limitRowsTo(400, invalid), 400, "a fresh open reads the first batch")
    assertEqual(limitRowsTo(400, 0), 400)
    assertEqual(limitRowsTo(400, 399), 400, "the first batch reaches it")
    assertEqual(limitRowsTo(400, 400), 401, "past it, rows to it")
    assertEqual(limitRowsTo(2000, 1999), 2000)
    assertEqual(limitRowsTo(2000, 2000), 2001)
    assertEqual(limitRowsTo(2000, 4350), 4351)
end sub
