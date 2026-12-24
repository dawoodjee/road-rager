// The small live parts of the landing page: the version line, the Android link, and a surprise.
(function () {
	const one = (id) => document.querySelector('[data-id="' + id + '"]');
	fetch('/games/rager/version.json', { cache: 'no-cache' }).then((r) => r.json()).then((v) => {
		one('version').textContent = 'Version ' + v.version;
		one('android').href = v.android;
	}).catch(() => { /* the links still go to the latest release */ });

	const css = document.createElement('style');
	css.textContent = `
[data-id=road] { position: relative; height: 84px; overflow: hidden; background: #434853; border-block: 4px solid #1a2340; }
[data-id=road]::before { content: ""; position: absolute; inset: 36px 0 auto; height: 4px; background: repeating-linear-gradient(90deg, #fff3d6 0 22px, transparent 0 44px); }
[data-id=truck] { position: absolute; top: 8px; left: calc(50% - 49px); width: 98px; height: 60px; padding: 0; border: 0; background: url(/games/rager/truck.png) center / 100% 100% no-repeat; cursor: pointer; -webkit-tap-highlight-color: transparent; }
[data-id=truck]:focus-visible { outline: 3px solid #ffc94d; }
[data-id=page], [data-id=page] * { transition: background-color .6s, color .6s; }
.night [data-id=page] { background: #141b33 !important; }
.night [data-ink] { color: #fff3d6 !important; }
.night [data-id=truck]::after { content: ""; position: absolute; left: 94%; top: -14px; width: 190px; height: 88px; pointer-events: none; background: linear-gradient(90deg, #ffe49a99, transparent); clip-path: polygon(0 28%, 100% 0, 100% 100%, 0 72%); }`;
	document.head.append(css);

	// Tap the parked truck: it honks, drives off, and comes back at night. Again for day.
	let sound;
	function honk() {
		try {
			sound = sound || new (window.AudioContext || window.webkitAudioContext)();
			[0, 0.17].forEach((at, i) => [392, 494].forEach((hz) => {
				const o = sound.createOscillator(), g = sound.createGain(), t = sound.currentTime + at;
				o.type = 'square'; o.frequency.value = hz;
				g.gain.setValueAtTime(0.04, t); g.gain.setValueAtTime(0, t + (i ? 0.3 : 0.1));
				o.connect(g).connect(sound.destination); o.start(t); o.stop(t + 0.35);
			}));
		} catch (e) { /* no sound, still drives */ }
	}
	const truck = one('truck'), flip = () => document.documentElement.classList.toggle('night');
	let away = false;
	truck.addEventListener('click', async () => {
		if (away) return;
		honk();
		if (matchMedia('(prefers-reduced-motion: reduce)').matches) { flip(); return; }
		away = true;
		const far = innerWidth / 2 + 320;
		await truck.animate([{ transform: 'none' }, { transform: 'translateX(-8px)', offset: 0.2 }, { transform: `translateX(${far}px)` }], { duration: 900, easing: 'ease-in' }).finished;
		flip();
		await truck.animate([{ transform: `translateX(${-far}px)` }, { transform: 'none' }], { duration: 1100, easing: 'cubic-bezier(.2,.7,.3,1)' }).finished;
		away = false;
	});
}());
