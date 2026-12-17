// Apple Music streams the queue into one media element, so Chrome reports the
// stream's length and position over MPRIS. Report the current track's instead.
(() => {
    const session = navigator.mediaSession;
    const native = session.setPositionState.bind(session);
    let music, reported;

    function report() {
        const duration = music.currentPlaybackDuration;
        if (!(duration > 0)) return;
        const position = Math.min(Math.max(music.currentPlaybackTime || 0, 0), duration);
        const playbackRate = music.playbackRate || 1;
        // currentPlaybackTime is whole seconds, so it is only exact at the moment it
        // changes. Resending it later makes the progress (and lyrics) jump back;
        // Chrome counts on by itself between reports.
        const key = `${duration} ${position} ${playbackRate}`;
        if (key === reported) return;
        reported = key;
        native({ duration, position, playbackRate });
    }

    // Keep the page's own stream-wide values from overriding the track's.
    session.setPositionState = state => {
        if (!(music?.currentPlaybackDuration > 0)) native(state);
    };

    // MusicKit is configured some time after the page loads. Its event, unlike
    // a timer, isn't slowed down while the window is hidden.
    const wait = setInterval(() => {
        music = window.MusicKit?.getInstance?.();
        if (!music) return;
        clearInterval(wait);
        music.addEventListener('playbackTimeDidChange', report);
        report();
    }, 500);
})();
