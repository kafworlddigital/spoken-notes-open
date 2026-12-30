// The switch only controls this film. A sample note lasts until the next try or film change.
(() => {
  const video = document.getElementById('film');
  const short = document.getElementById('short');
  const long = document.getElementById('long');
  const toggle = document.querySelector('.sn-switch');
  const status = document.getElementById('sn-status');
  const jump = document.getElementById('jump');
  const instructions = status.textContent;
  let pending;

  function show(on, message) {
    toggle.setAttribute('aria-checked', String(on));
    toggle.textContent = on ? 'On' : 'Off';
    status.textContent = message;
    jump.hidden = true;
    jump.textContent = '';
    jump.onclick = null;
  }

  function choose(tour) {
    pending = undefined;
    show(false, instructions);
    video.pause();
    video.src = 'media/Spoken-Notes-' + (tour ? '60' : '20') + 's.mp4';
    long.setAttribute('aria-pressed', String(tour));
    short.setAttribute('aria-pressed', String(!tour));
  }

  function pin() {
    if (toggle.getAttribute('aria-checked') !== 'true') return;
    // Leave the film playing. The jump uses the exact time, even between seconds.
    const pinnedTime = video.currentTime;
    const minutes = Math.floor(pinnedTime / 60);
    const seconds = String(Math.floor(pinnedTime % 60)).padStart(2, '0');
    show(false, '“Hold this shot a little longer.”');
    jump.textContent = 'Back to ' + minutes + ':' + seconds;
    jump.onclick = () => {
      video.pause();
      video.currentTime = pinnedTime;
    };
    jump.hidden = false;
  }

  function unavailable() {
    pending = undefined;
    show(false, 'The film couldn’t play. Switch on to try again.');
  }

  toggle.addEventListener('click', async () => {
    if (toggle.getAttribute('aria-checked') === 'true') return pin();
    if (pending) {
      pending = undefined;
      video.pause();
      show(false, instructions);
      return;
    }
    if (video.error) video.load();
    if (video.ended) video.currentTime = 0;
    // A second click or film change can cancel a play request before playback starts.
    const attempt = Symbol();
    pending = attempt;
    show(false, 'Starting the film…');
    try {
      await video.play();
      if (pending !== attempt) return;
      pending = undefined;
      if (video.paused) show(false, instructions);
      else show(true, 'Switch off to pin a note. The film keeps playing.');
    } catch {
      if (pending === attempt) unavailable();
    }
  });

  video.addEventListener('pause', () => {
    if (!video.paused) return;
    if (pending) {
      pending = undefined;
      show(false, instructions);
    }
    pin();
  });
  video.addEventListener('ended', pin);
  video.addEventListener('error', unavailable);
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) video.pause();
  });
  short.addEventListener('click', () => choose(false));
  long.addEventListener('click', () => choose(true));
  if (new URLSearchParams(location.search).has('tour')) choose(true);
  document.getElementById('film-heading').textContent = 'Try the switch';
  document.querySelector('.sn-demo').hidden = false;
})();
