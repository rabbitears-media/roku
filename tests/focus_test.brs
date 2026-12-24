function detailsLayout() as object
    return [["play", "watched"], ["audio"], ["cast"]]
end function

sub testLeftAndRightStayInTheRow()
    assertEqual(focusMove(detailsLayout(), "play", "right"), "watched")
    assertEqual(focusMove(detailsLayout(), "watched", "right"), "")
    assertEqual(focusMove(detailsLayout(), "play", "left"), "")
end sub

sub testUpAndDownKeepTheColumnWhereTheyCan()
    layout = [["seek"], ["pill", "subtitles", "next"]]
    assertEqual(focusMove(layout, "seek", "down"), "pill")
    assertEqual(focusMove(detailsLayout(), "watched", "down"), "audio")
    keypad = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["delete", "0", "done"]]
    assertEqual(focusMove(keypad, "5", "down"), "8")
    assertEqual(focusMove(keypad, "8", "down"), "0")
    assertEqual(focusMove(keypad, "3", "up"), "")
end sub

sub testEmptyRowsAreSkipped()
    layout = [["play"], [], ["cast"]]
    assertEqual(focusMove(layout, "play", "down"), "cast")
    assertEqual(focusMove(layout, "cast", "up"), "play")
end sub

sub testUnknownCurrentOrKey()
    assertEqual(focusMove(detailsLayout(), "nope", "down"), "")
    assertEqual(focusMove(detailsLayout(), "play", "OK"), "")
end sub

sub testRowsOfColumnsMakeAGridWhoseEdgesLeaveIt()
    ids = ["0", "1", "2", "3", "4", "5", "6", "7"]
    grid = focusRows(ids, 4)
    assertEqual(grid, [["0", "1", "2", "3"], ["4", "5", "6", "7"]])
    assertEqual([focusMove(grid, "1", "right"), focusMove(grid, "1", "down"), focusMove(grid, "6", "up"), focusMove(grid, "6", "left")], ["2", "5", "2", "5"])
    ' "" hands the key on: left from the first column, right from the last, up
    ' from the top row, down from the bottom.
    assertEqual([focusMove(grid, "4", "left"), focusMove(grid, "3", "right"), focusMove(grid, "2", "up"), focusMove(grid, "7", "down")], ["", "", "", ""])
    ids.Push("8")
    assertEqual(focusRows(ids, 4)[2], ["8"], "a short last row")
    assertEqual(focusMove(focusRows(ids, 4), "6", "down"), "8")
    assertEqual(focusRows([], 4), [])
end sub
