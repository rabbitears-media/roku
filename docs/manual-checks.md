# Manual checks
Checks that need a person, judged on the images `make screenshots` writes,
plus anything a device must show.

------------------------------------------------------------------------
## Roku
- The Search tab reads clearly over Home's hero art.
  `screenshots/tv/01-home.png`
- Each avatar on Who's watching is its profile's own color.
  `screenshots/tv/05-whos-watching.png`
- Now Playing shows the whole title when there is room for it, and its time
  readouts and controls sit fully on screen. `screenshots/tv/04-now-playing.png`
- The player shows the paused picture under its controls on the TV itself;
  the screenshot tool captures video as black, so `make screenshots` lays the
  stream's frame in. Pause Sprite Fright at 2:48 on the Roku.
- When someone else in the household opens Watch Together, the banner on the
  Roku names that person. Open one as Theo on another client.
- While a song plays, the mini player sits top left on every screen but Now
  playing: level with the tabs on a tab, and above the content on a detail
  page, which moves down 60 px for it. Up from a view's top reaches it, OK
  opens Now playing, and a detail page's bottom row still scrolls fully on
  screen.
- A season's poster, titles, facts and both button rows are centered in its
  left column, with Play alone on the first, and the episodes fill the right.
- The remote's Play key presses a focused Play, Resume, Play together or
  the Up next card's Play now. On a tile or row whose menu has Play or
  Resume, in Home, the library grids, Search, a season, an occasion, a
  person or a song list, it does what that row does, artists and music
  playlists included, as it does on a channel's videos, an artist's albums,
  a title's related titles and a video's next, previous and More cards; on
  any playlist's row or a collection's movie it plays the playlist or
  collection from there, resuming that movie's place; on a channel, show or
  season tile or result it plays what that page's Play plays, a show with
  nothing watched from its first episode; on a station tile it tunes in.
  Anywhere else it pauses or resumes the music, and in the player it pauses
  or resumes once per press.
- A channel with a video in progress reads Resume and resumes that video,
  from its page or its tile; otherwise Play plays its newest video.
- An artist's Play, on its page or its tile, plays its albums oldest to
  newest, each in disc and track order.
- Play on a song in an album, an artist's Popular or Songs plays as OK on
  it does, on through that list.
- OK on a Next up tile, a collection's movie or a playlist's row opens its
  page and plays nothing; on a song row it still plays.
- In Search, OK on a song plays that song alone, and Play on a song, movie,
  episode or video plays it alone; neither goes on to the other results. A
  movie, episode or video played from Search, or the one episode or video a
  show, season or channel there plays, ends with no Up next card and shows
  no Next button; an album or artist plays its own songs and stops.
- A kid's Settings lists Browsing (Home's rows, no Hide kids' content),
  Playback, This TV, Troubleshooting (Send to server log, no Clear cached
  data or Reset) and What's new, and nothing else.
- Settings' sections are ruled into three groups, each row's icon the
  group's color, and Account opens on the profile's picture over its name.
  Use Gravatar shows for an adult only while the server offers Gravatar, and
  Monogram color while it is off, the adult's switch is off, or the profile is
  a kid's; picking a color redraws the browse bar's picture.
- Monogram color's row shows the profile's color as a small disc before its
  chevron. It opens a grid of eight color discs, four to a row, the
  profile's ticked and focus ringed on it; the d-pad moves the ring across
  and down the grid, OK ticks the disc and the grid stays open, and Left from
  the first column or Back returns to Account.
- Credits lists the server's services, then the open-source software, each
  opening its license, which scrolls with up and down; Back from a license
  returns to the list.
- Play/Pause in a station's player shows its controls with a dimmed pause
  just left of the quality pill, which focus never reaches, and the station
  keeps playing.
- A started title's watched mark, on its tile, its row and its page's
  Watched button, is the amber ring with a solid slice for the share left,
  starting at 12 o'clock and shrinking clockwise as more is watched; an
  unwatched one is the solid amber dot, and a watched one's Watched button is
  the empty ring in the text color of the unstarred Favorite star beside it.
  A show's season tiles and a season's Watched button match the server's
  steps, and against a server older than 0.59.0 the marks fall back to the
  dot, a half slice and the ring.
- With the server's Skip segments on, an episode's intro shows Skip Intro
  above the bar's right end, and its credits Skip Credits, with the controls
  hidden too. Over hidden controls it is ringed and OK skips without showing
  them; with the controls up focus stays where it was, Up from the bar reaches
  it, and Play/Pause, Left, Right and Instant Replay behave as before. It
  hides while scrubbing, on the chapter strip, in a menu and under Up next.
  Skipping credits that run to the end brings the Up next card. With Intros
  or Credits set to Skip automatically in Settings, Playback, play skips the
  segment once by itself; a scrub into it shows the button instead, as does
  Watch Together, where a skip moves both TVs.
- Requests, in the profile menu after Settings, shows only for an adult whose
  server has requests on. Browse's tiles wear a status badge over the art
  bottom left, in the status's own color, and a tile in the library reads
  Available. The keyboard, the rows, the view tabs and My requests' rows take
  focus with a ring and no filled row; a season or collection movie held by
  the library or a request is dimmed with its box filled. Request on a title
  page, a request made from another client and a withdrawal change the open
  page without a spinner or a jump in its list.


------------------------------------------------------------------------
*End of Manual checks*
