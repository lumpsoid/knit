/// What the player is doing with the loaded clip. "Nothing loaded" is not a
/// phase: it is [PlaybackIdle].
enum PlaybackPhase { loading, playing, paused, completed }
