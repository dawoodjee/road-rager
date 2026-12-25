// The small live parts of the landing page: the version line, the Android link, the line that gets louder, and a surprise.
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
.loud { display: grid; align-items: center; }
.loud > span { grid-area: 1 / 1; text-wrap: balance; }
.loud i { display: inline-block; font-style: normal; opacity: 0; }
.loud > :nth-child(1) { font-size: 22px; font-weight: 500; }
.loud > :nth-child(2) { font-size: 28px; font-weight: 700; }
.loud > :nth-child(3) { font-size: min(36px, 8.2vw); text-transform: uppercase; }
.loud > :nth-child(4) { font-size: min(46px, 8.8vw); text-transform: uppercase; text-shadow: 3px 3px 0 #ff6b4a; }
.night [data-id=page] { background: #141b33 !important; }
.night [data-ink] { color: #fff3d6 !important; }
.night [data-id=truck]::after { content: ""; position: absolute; left: 94%; top: -14px; width: 190px; height: 88px; pointer-events: none; background: linear-gradient(90deg, #ffe49a99, transparent); clip-path: polygon(0 28%, 100% 0, 100% 100%, 0 72%); }`;
	document.head.append(css);

	// One question, asked four times, louder each time: murmured, spoken, stamped, then roared so
	// hard that the logo and buttons jump. With reduced motion the line simply stays on the page.
	const shout = one('shout'), wait = (ms) => new Promise((r) => setTimeout(r, ms));
	const gone = (transform) => ({ opacity: 0, transform }), here = { opacity: 1, transform: 'none' };
	const shake = (px) => [0, -px, px, -px * 0.8, px * 0.8, -px * 0.4, 0].map((x) => ({ transform: `translateX(${x}px) rotate(${x / 4}deg)` }));
	const levels = [
		{ says: 'Are you not entertained?', frames: [gone('translateY(8px)'), here], ms: 600, gap: 130, hold: 1300 },
		{ says: 'Are you not entertained?!', frames: [gone('translateY(-40px)'), { opacity: 1, transform: 'translateY(6px)', offset: 0.7 }, here], ms: 380, gap: 110, hold: 1300 },
		{ says: 'Are you not entertained?!!', frames: [gone('scale(2.2)'), { opacity: 1, transform: 'scale(.94)', offset: 0.7 }, here], ms: 320, gap: 190, hold: 1400, shake: 5 },
		{ says: 'Are you not entertained?!?!', frames: [gone('scale(3.2) rotate(-7deg)'), { opacity: 1, transform: 'scale(.9) rotate(2deg)', offset: 0.7 }, here], ms: 300, gap: 300, hold: 2600, shake: 9, kick: true },
	];
	async function shouting() {
		const all = (words, frames, how, gap) => Promise.all(words.map((w, i) => w.animate(frames, { fill: 'forwards', delay: i * gap, ...how }).finished));
		shout.setAttribute('aria-label', shout.textContent.trim());
		shout.innerHTML = levels.map((l) => '<span aria-hidden="true">' + l.says.split(' ').map((w) => '<i>' + w + '</i>').join(' ') + '</span>').join('');
		shout.classList.add('loud');
		const others = [...shout.parentElement.children].filter((e) => e !== shout);
		for (;;) {
			for (const [n, l] of levels.entries()) {
				const line = shout.children[n], words = [...line.children];
				await all(words, l.frames, { duration: l.ms, easing: l.shake ? 'ease-in' : 'ease-out' }, l.gap);
				if (l.kick) others.forEach((e) => e.animate(shake(4), 420));
				if (l.shake) await line.animate(shake(l.shake), 420).finished;
				await wait(l.hold);
				await all(words, [here, gone(l.kick ? 'translateY(30px) rotate(6deg)' : 'scale(.9)')], { duration: 200, easing: 'ease-in' }, l.kick ? 60 : 0);
			}
			await wait(500);
		}
	}
	if (shout && !matchMedia('(prefers-reduced-motion: reduce)').matches) shouting();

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
