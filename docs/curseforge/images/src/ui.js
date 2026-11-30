// Builders for the addon's frames, drawn at their in-game pixel sizes.
// The numbers (widths, row heights, offsets, colours) are the ones in
// UI/Widgets.lua, UI/BGTargets.lua, UI/BGTimers.lua, UI/Cooldowns.lua,
// UI/MainFrame.lua and UI/MatchDialog.lua. Keep them in step with those files.
//
// Class and spell icons are stand-ins drawn here: in the game the addon shows
// the game's own icons, which are not ours to redistribute.
const BM = (() => {
	const CLASS = {
		1: { name: "Warrior", color: "#C79C6E", d: '<path d="M18 6L8.5 15.5M18 6h-3.2M18 6v3.2M6 13l5 5M7.5 16.5L5 19"/>' },
		2: { name: "Paladin", color: "#F58CBA", d: '<path d="M7 5h10v5.500H7zM12 10.500V20"/>' },
		3: { name: "Hunter", color: "#ABD473", d: '<path d="M5 19L19 5M19 5h-5.500M19 5v5.500M5 19l.800-4.500M5 19l4.500-.800"/>' },
		4: { name: "Rogue", color: "#FFF569", d: '<path d="M19 5l-9.500 7.500-1 3 3-1L19 5zM7.500 12.500l4 4M8 16l-3 3"/>' },
		5: { name: "Priest", color: "#FFFFFF", d: '<path d="M12 4.500v15M4.500 12h15" stroke-width="3.2"/>' },
		7: { name: "Shaman", color: "#0070DE", d: '<path d="M13.500 3L6 13.500h5L9.500 21 18 10.500h-5z" fill="currentColor" stroke-width="1"/>' },
		8: { name: "Mage", color: "#69CCF0", d: '<path d="M12 3v18M4.200 7.500l15.600 9M19.800 7.500l-15.600 9"/>' },
		9: { name: "Warlock", color: "#9482C9", d: '<path d="M12 3c1 4 5.500 5.500 5.500 10.500a5.500 5.500 0 0 1-11 0c0-2.200 1-3.400 2.200-4.400 0 2 .8 3 2 3 0-3-.7-5.100 1.300-9.100z"/>' },
		11: { name: "Druid", color: "#FF7D0A", d: '<path d="M5 19C5 10 10 5 19 5c0 9-5 14-14 14zM5 19l8.500-8.500"/>' },
	};

	// The addon's own glyphs (docs/media/*.svg), tinted by the text colour.
	const GLYPH = {
		skull: '<g transform="scale(1.3333)"><path d="M12 2.200a8 8 0 0 0-8 8c0 2.700 1.200 4.500 3 5.700v3.100a1 1 0 0 0 1 1h1.300v1.800h1.900v-1.800h1.600v1.800h1.900v-1.800H16a1 1 0 0 0 1-1v-3.100c1.800-1.200 3-3 3-5.700a8 8 0 0 0-8-8z" fill="currentColor"/><ellipse cx="8.700" cy="11" rx="2.200" ry="2.400" fill="#000" fill-opacity="0.85"/><ellipse cx="15.300" cy="11" rx="2.200" ry="2.400" fill="#000" fill-opacity="0.85"/></g>',
		coin: '<circle cx="16" cy="16" r="13" fill="#e2b93b" stroke="#8a6a12" stroke-width="2.600"/><circle cx="16" cy="16" r="7" fill="none" stroke="#fbe38a" stroke-width="2"/>',
		guild: '<g transform="scale(1.3333)"><path d="M12 2.500l7.500 2.600v5.600c0 4.800-3.200 8.300-7.500 10.600-4.300-2.300-7.500-5.800-7.500-10.600V5.100z" fill="none" stroke="currentColor" stroke-width="2.400" stroke-linejoin="round"/></g>',
		crosshair: '<g fill="none" stroke="currentColor" stroke-width="3.200" stroke-linecap="round"><circle cx="16" cy="16" r="9.500"/><path d="M16 2v6M16 24v6M2 16h6M24 16h6"/></g>',
		sword: '<g transform="scale(1.3333) rotate(45 12 12)" fill="currentColor"><path d="M12 0l2.600 4.500v10h-5.200v-10z"/><rect x="6.500" y="14.500" width="11" height="2.600"/><rect x="10.600" y="17.100" width="2.800" height="5.500"/></g>',
		stealth: '<g fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" transform="scale(1.3333)"><path d="M3 12c2.500-4.300 5.500-6.500 9-6.500s6.500 2.200 9 6.500c-2.500 4.300-5.500 6.500-9 6.500S5.500 16.300 3 12z"/><path d="M4 4l16 16"/></g>',
		check: '<g fill="none" stroke="currentColor" stroke-width="3.200" stroke-linecap="round" stroke-linejoin="round" transform="scale(1.3333)"><circle cx="12" cy="12" r="9"/><path d="M7.500 12.300l3 3 6-6.500"/></g>',
		chevrons: '<g fill="none" stroke="currentColor" stroke-width="3.400" stroke-linecap="round" stroke-linejoin="round" transform="scale(1.3333)"><path d="M5 8l7 5 7-5M5 14l7 5 7-5"/></g>',
		// drawn for these images only
		clock: '<g fill="none" stroke="currentColor" stroke-width="3.200" stroke-linecap="round" stroke-linejoin="round"><circle cx="16" cy="16" r="12"/><path d="M16 9v7.500l5 3"/></g>',
		book: '<g fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M6 5h17a3 3 0 0 1 3 3v19H9a3 3 0 0 1-3-3zM6 24a3 3 0 0 1 3-3h17M12 11h9M12 16h6"/></g>',
		flag: '<g fill="none" stroke="currentColor" stroke-width="3.200" stroke-linecap="round" stroke-linejoin="round"><path d="M7 28V4M7 6h17l-4 5.500 4 5.500H7"/></g>',
		list: '<g fill="none" stroke="currentColor" stroke-width="3.200" stroke-linecap="round"><path d="M5 8h2M12 8h15M5 16h2M12 16h15M5 24h2M12 24h15"/></g>',
	};

	// Stand-in spell icons for the cooldown tracker.
	const SPELL = {
		trinket: { bg: ["#7a5416", "#2b1c07"], fg: "#f6dc8c", d: '<circle cx="12" cy="14.500" r="5.500"/><path d="M9 3.500h6l-1.300 5.500h-3.400z"/><circle cx="12" cy="14.500" r="1.600" fill="currentColor"/>' },
		blink: { bg: ["#2a56a8", "#0f1f47"], fg: "#cfe6ff", d: '<path d="M3.500 12h9.500M9.500 7.500L14 12l-4.500 4.500M18 4.500v4M16 6.500h4M19 14.500v4M17 16.500h4"/>' },
		nova: { bg: ["#1f7fa8", "#0a2f45"], fg: "#dff6ff", d: '<circle cx="12" cy="12" r="8.500" stroke-dasharray="2.600 2.600"/><path d="M12 6v12M6.800 9l10.400 6M17.200 9L6.800 15"/>' },
		counter: { bg: ["#6a3ea8", "#241043"], fg: "#ecd9ff", d: '<circle cx="12" cy="12" r="7.500"/><path d="M6.700 6.700l10.600 10.600"/>' },
		block: { bg: ["#3a8fc2", "#10384f"], fg: "#f0fbff", d: '<path d="M12 3.500l7.500 4.200v8.600L12 20.500l-7.500-4.200V7.700zM12 12l7.500-4.300M12 12v8.500M12 12L4.500 7.700"/>' },
		snap: { bg: ["#2d6f8f", "#0c2633"], fg: "#e2f7ff", d: '<path d="M12 8v8M8.500 10l7 4M15.500 10l-7 4M19.500 12a7.500 7.500 0 1 1-2.200-5.300M19.800 3.800v3.400h-3.400"/>' },
		kidney: { bg: ["#a8791f", "#3d2a08"], fg: "#fff0c2", d: '<path d="M12 3l2 5.500 5.500-2-2 5.500 5 0-5 3 2 5.500-5.500-2.500L12 21l-2-3.500-5.500 2.500 2-5.500-5-3h5l-2-5.500 5.500 2z" stroke-width="1.500"/>' },
		evasion: { bg: ["#3f7d46", "#12301a"], fg: "#dcffe0", d: '<path d="M4.500 18c0-7 4.500-11.500 11.500-11.500M12.500 3.500L16 6.500l-3 3.500M9 20c0-4.500 3-7.500 7.500-7.500"/>' },
		sprint: { bg: ["#9a5a22", "#35200b"], fg: "#ffe6c7", d: '<path d="M5 6l6 6-6 6M12.500 6l6 6-6 6"/>' },
		blind: { bg: ["#55585f", "#1b1c20"], fg: "#f1f1f1", d: '<path d="M3 12c2.500-4.300 5.500-6.500 9-6.500s6.500 2.200 9 6.500c-2.500 4.300-5.500 6.500-9 6.500S5.500 16.300 3 12zM4.500 4.500l15 15"/>' },
		intercept: { bg: ["#a8791f", "#3d2a08"], fg: "#fff0c2", d: '<path d="M3 12h12.500M11 7l5 5-5 5M20.500 5v14"/>' },
		disarm: { bg: ["#7d7f86", "#26272b"], fg: "#f4f4f4", d: '<path d="M6 18L18 6M18 6h-3.500M18 6v3.500M5 5l5 5M14 14l5 5"/>' },
		rage: { bg: ["#a8322a", "#3d0f0b"], fg: "#ffd9d4", d: '<circle cx="12" cy="12" r="8.500"/><path d="M7 9.500l3.500 1.500M17 9.500L13.500 11M8.500 16.500c2-2.300 5-2.300 7 0"/>' },
		shout: { bg: ["#8f5a1c", "#301d07"], fg: "#ffe9c4", d: '<path d="M4.500 9.500v5h3l4.500 4V5.500l-4.500 4zM15.500 9.500a4 4 0 0 1 0 5M18 7a7.500 7.500 0 0 1 0 10"/>' },
		wish: { bg: ["#6b1f2a", "#22090d"], fg: "#ffd3d9", d: '<path d="M12 4a7 7 0 0 0-7 7c0 2.300 1 4 2.600 5v2.500h8.800V16c1.600-1 2.600-2.700 2.600-5a7 7 0 0 0-7-7zM10.500 18.500v-2M13.500 18.500v-2"/><circle cx="9.500" cy="11.500" r="1.200" fill="currentColor"/><circle cx="14.500" cy="11.500" r="1.200" fill="currentColor"/>' },
		vanish: { bg: ["#4a3f78", "#17132b"], fg: "#e6ddff", d: '<circle cx="12" cy="12" r="8" stroke-dasharray="3 3.200"/><path d="M8.500 14c1-3.500 6-3.500 7 0"/>' },
	};

	const LOGO = '<svg viewBox="0 0 64 64"><rect width="64" height="64" fill="#0b0c0f"/><g fill="none" stroke="#d4a94e" stroke-width="4" stroke-linecap="round"><circle cx="32" cy="32" r="21"/><path d="M32 3v10M32 51v10M3 32h10M51 32h10"/></g><polygon points="27.5,18 36.5,18 34.5,25 29.5,25" fill="#e0483d"/><polygon points="29.5,26.5 34.5,26.5 38,40 32,46.5 26,40" fill="#e0483d"/><polygon points="32,26.5 34.5,26.5 38,40 32,46.5" fill="#a32a22"/></svg>';

	const BRACKETS = '<i class="br tl"></i><i class="br tr"></i><i class="br bl"></i><i class="br rb"></i>';

	function shade(hex, k) {
		const n = parseInt(hex.slice(1), 16);
		const f = (v) => Math.round(Math.min(255, v * k));
		return `rgb(${f(n >> 16)},${f((n >> 8) & 255)},${f(n & 255)})`;
	}

	function ico(name, size, color) {
		return `<span class="ico" style="width:${size}px;height:${size}px;${color ? "color:" + color : ""}"><svg viewBox="0 0 32 32">${GLYPH[name]}</svg></span>`;
	}

	function cls(id, size) {
		const c = CLASS[id];
		return `<span class="cls" style="width:${size}px;height:${size}px"><svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="11.2" fill="${shade(c.color, 0.24)}" stroke="${c.color}" stroke-width="1.400"/><g transform="translate(12 12) scale(.66) translate(-12 -12)" fill="none" stroke="${c.color}" stroke-width="2.600" stroke-linecap="round" stroke-linejoin="round" color="${c.color}">${c.d}</g></svg></span>`;
	}

	function spell(key) {
		const s = SPELL[key];
		return `<span class="spell"><svg viewBox="0 0 24 24"><defs><linearGradient id="sg-${key}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${s.bg[0]}"/><stop offset="1" stop-color="${s.bg[1]}"/></linearGradient></defs><rect width="24" height="24" fill="url(#sg-${key})"/><g transform="translate(12 12) scale(.82) translate(-12 -12)" fill="none" stroke="${s.fg}" stroke-width="1.900" stroke-linecap="round" stroke-linejoin="round" color="${s.fg}">${s.d}</g></svg></span>`;
	}

	/** A player's name in their class colour, with the class icon in front. */
	function who(name, classId, size) {
		return `${cls(classId, size || 13)}<span style="color:${CLASS[classId].color}">${name}</span>`;
	}

	/** "9–3": kills green, deaths red (Fmt.Score). */
	function score(k, d) {
		if (k + d === 0) return '<span class="t-grey">–</span>';
		return `<span class="t-green">${k}</span><span class="t-grey">–</span><span class="t-red">${d}</span>`;
	}

	/** Place a frame of w x h game pixels at x, y on the slide, scaled by z. */
	function ui(id, x, y, z, frame) {
		return `<div class="ui shadow" id="${id}" style="left:${x}px;top:${y}px;width:${frame.w * z}px;height:${frame.h * z}px"><div class="scale" style="width:${frame.w}px;height:${frame.h}px;transform:scale(${z})">${frame.html}</div></div>`;
	}

	function panel(w, h, inner) {
		return { w, h, html: `<div class="panel" style="width:${w}px;height:${h}px">${BRACKETS}${inner}</div>` };
	}

	function btn(label, w, h, style, pos) {
		return `<div class="btn ${style || ""}" style="width:${w}px;height:${h}px;${pos || ""}">${label}</div>`;
	}

	// ------------------------------------------------------------ BG Targets

	function bgTargets(o) {
		const W = 240, TOP = 28, FC_H = 22, ROW_H = 21;
		const inner = W - 16;
		const row = (p, y, h, prefix, border) => {
			const color = CLASS[p.class].color;
			const tags = [];
			if (p.fc) tags.push('<span class="c t-gold">FC</span>');
			if (p.ally) tags.push('<span class="c t-blue">ALLY</span>');
			if (p.tag) tags.push(ico(p.tag, 11, { skull: "#ff8a80", guild: "#ffb347" }[p.tag]));
			return `<div class="trow" data-k="${p.k || ""}" style="top:${y}px;width:${inner}px;height:${h}px">`
				+ cls(p.class, h - 3)
				+ `<div class="bar" style="left:${h}px;height:${h - 2}px;border-color:${border || (p.ally ? "#3d73b8" : "var(--steel)")}">`
				+ `<div class="fill" style="width:${(p.hp == null ? 1 : p.hp) * 100}%;background:${shade(color, 0.78)}"></div>`
				+ `<div class="name g">${prefix || ""}<span>${p.name}</span></div>`
				+ `<div class="tags">${tags.join("")}</div></div></div>`;
		};
		let y = TOP, html = "";
		if (o.efc) { html += row({ ...o.efc, fc: true }, y, FC_H, '<span class="t-red">EFC</span>', "#e5484d"); y += FC_H + 3; }
		if (o.afc) { html += row({ ...o.afc, fc: true }, y, FC_H, '<span class="t-blue">AFC</span>', "#4799f5"); y += FC_H + 3; }
		if (o.efc || o.afc) y += 4;
		o.rows.forEach((p, i) => { html += row(p, y + i * ROW_H, ROW_H); });
		const H = Math.max(TOP + 26, y + o.rows.length * ROW_H + 8);
		const title = `<div class="hud-title c">${LOGO}<span>BG Targets · ${o.rows.length}</span></div>`;
		return panel(W, H, title + btn("X", 18, 16, "hud-x") + html);
	}

	// ------------------------------------------------------------- BG Timers

	const SIDE = { alliance: "#3471c7", horde: "#b83636", neutral: "#b49042", rez: "#4ca9bf" };

	function bgTimers(o) {
		const W = 260, TOP = 28, BAR_H = 20;
		let html = "";
		o.bars.forEach((b, i) => {
			html += `<div class="tbar" data-k="${b.k || ""}" style="top:${TOP + i * (BAR_H + 3)}px">`
				+ `<div class="fill" style="width:${b.frac * 100}%;background:${SIDE[b.side]}"></div>`
				+ `<div class="label g">${b.label}</div><div class="time c">${b.time}</div></div>`;
		});
		if (o.proj) html += `<div class="tproj c" data-k="proj">${o.proj}</div>`;
		const H = TOP + o.bars.length * (BAR_H + 3) + (o.proj ? 22 : 0) + 8;
		const title = `<div class="hud-title c">${LOGO}<span>BG Timers</span></div>`;
		return panel(W, H, title + btn("X", 18, 16, "hud-x") + html);
	}

	// ------------------------------------------------------- Enemy Cooldowns

	function cooldowns(o) {
		const ICON = 34, GAP = 5, PAD = 10;
		const W = PAD * 2 + 6 * ICON + 5 * GAP, H = 28 + ICON + 14;
		const badge = { duel: '<span class="t-gold"> [DUEL]</span>', world: '<span class="t-red"> [PVP]</span>', bg: '<span class="t-blue"> [BG]</span>' }[o.mode];
		let html = `<div class="hud-title c" style="top:8px"><span><span style="color:${CLASS[o.class].color}">${o.name}</span>${badge}</span></div>`;
		html += btn("R", 18, 16, "hud-r") + btn("X", 18, 16, "hud-x");
		o.slots.forEach((s, i) => {
			const onCd = s.cd != null;
			html += `<div class="slot ${onCd ? "cd" : ""} ${s.flash ? "flash" : ""}" data-k="slot${i + 1}" style="left:${PAD + i * (ICON + GAP)}px">`
				+ spell(s.icon)
				+ (onCd ? '<div class="shade"></div>' : "")
				+ `<div class="key c">${i + 1}</div>`
				+ (onCd ? `<div class="num c">${s.cd}</div><div class="drain" style="width:${s.frac * 32}px"></div>` : "")
				+ "</div>";
		});
		return panel(W, H, html);
	}

	// ----------------------------------------------------------- Main window

	const TABS = [["r", "Hit list"], ["g", "Guilds"], ["b", "Contracts"], ["m", "Ranks"], ["h", "History"], ["l", "Ledger"], ["a", "Medals"], ["u", "Comms"]];

	function heads(cols, left, top) {
		let x = 0, html = "";
		cols.forEach((c) => {
			html += `<div class="head c" style="left:${left + x + 4}px;top:${top}px">${c[0]}</div>`;
			x += c[1];
		});
		return html;
	}

	function rows(cols, list, rowH, kind) {
		let html = "";
		list.forEach((r, i) => {
			const state = [(i + 1) % 2 === 0 ? "alt" : "", r.sel ? "sel" : "", r.hover ? "hover" : "", r.side || "", kind || ""].join(" ");
			let x = 0, cells = "";
			cols.forEach((c, n) => {
				cells += `<div class="cell g" style="left:${x + 4}px;width:${c[1] - 8}px;line-height:${rowH}px">${r.cells[n] == null ? "" : r.cells[n]}</div>`;
				x += c[1];
			});
			html += `<div class="row ${state}" data-k="${r.k || ""}" style="top:${i * rowH}px;height:${rowH}px">${cells}</div>`;
		});
		return html;
	}

	function mainWindow(o) {
		const W = 980, H = 520, PAD = 14, ROW_H = 24, ROWS = 14, LIST_TOP = 118;
		let html = `<div class="win-title c" style="left:${PAD}px;top:9px">${LOGO}<span>Business Meeting <em>// PVP</em></span><small>HERE ON BUSINESS · &lt;${o.guild}&gt;</small></div>`;
		html += btn("X", 26, 22, "", `right:${PAD}px;top:9px`);
		html += btn("Options", 70, 22, "", `right:${PAD + 32}px;top:9px`);
		html += btn("Radar", 70, 22, "", `right:${PAD + 108}px;top:9px`);
		html += '<div class="rule" style="top:40px"></div>';
		TABS.forEach((t, i) => {
			html += btn(t[1], 70, 26, "tab" + (t[0] === o.tab ? " selected" : ""), `left:${PAD + i * 72}px;top:50px`);
		});
		if (o.add) html += btn(o.add, 130, 26, "danger", `right:${PAD}px;top:50px`);
		html += `<div class="search" style="right:${PAD + 140}px;top:50px;width:154px;height:26px"></div>`;
		html += `<div class="head c" style="right:${PAD + 300}px;top:58px">Search</div>`;
		html += `<div class="notice g" style="left:${PAD}px;top:82px">${o.notice || ""}</div>`;
		html += heads(o.cols, PAD, LIST_TOP - 16);
		html += `<div class="list" style="left:${PAD}px;top:${LIST_TOP}px;width:${W - PAD * 2 - 18}px;height:${ROWS * ROW_H}px">${rows(o.cols, o.rows, ROW_H)}</div>`;
		if (o.scroll) {
			html += `<div class="slider" style="right:${PAD}px;top:${LIST_TOP}px;height:${ROWS * ROW_H}px"><i style="top:${o.scroll[0]}px;height:36px"></i></div>`;
		}
		let x = PAD;
		(o.buttons || []).forEach((b) => {
			html += btn(b[0], b[1], 26, b[2] || "", `left:${x}px;bottom:34px`);
			x += b[1] + 6;
		});
		html += '<div class="rule" style="bottom:26px"></div>';
		html += `<div class="status g" style="left:${PAD}px;bottom:8px">${o.status || ""}</div>`;
		html += `<div class="status g" style="right:${PAD}px;bottom:8px">${o.sync || ""}</div>`;
		return panel(W, H, html);
	}

	// ----------------------------------------------------- Scoreboard dialog

	function matchDialog(o) {
		const W = 680, H = 440, ROW_H = 22, ROWS = 13, TOP = 104;
		const cols = [["Name", 210], ["KB", 52], ["Deaths", 62], ["HK", 56], ["Damage", 110], ["Healing", 110]];
		let html = `<div class="c" style="left:16px;top:12px;font-size:16px;color:var(--gold)">${o.map}&nbsp; · &nbsp;<span style="text-transform:none">${o.result}</span></div>`;
		html += `<div class="g" style="left:16px;top:34px">${o.sub}</div>`;
		html += btn("X", 26, 22, "", "right:14px;top:12px");
		["All", "Enemies", "Allies"].forEach((label, i) => {
			html += btn(label, 84, 22, "tab" + (i === 0 ? " selected" : ""), `left:${16 + i * 90}px;top:56px`);
		});
		html += heads(cols, 16, TOP - 16);
		html += `<div class="list" style="left:16px;top:${TOP}px;width:${W - 16 - 34}px;height:${ROWS * ROW_H}px">${rows(cols, o.rows, ROW_H)}</div>`;
		html += `<div class="slider" style="right:14px;top:${TOP}px;height:${ROWS * ROW_H}px"><i style="top:0;height:32px"></i></div>`;
		return panel(W, H, html);
	}

	// A cut-out of the main window's list in another mode: its summary line,
	// column headers and rows, without the window around it.
	function excerpt(o) {
		const ROW_H = 24, PAD = 12;
		const top = o.notice ? 30 : 10;
		const W = o.cols.reduce((s, c) => s + c[1], 0) + PAD * 2;
		const H = top + 16 + o.rows.length * ROW_H + 10;
		let html = o.notice ? `<div class="notice g" style="left:${PAD}px;top:11px">${o.notice}</div>` : "";
		html += heads(o.cols, PAD, top);
		html += `<div class="list" style="left:${PAD}px;top:${top + 16}px;width:${W - PAD * 2}px;height:${o.rows.length * ROW_H}px">${rows(o.cols, o.rows, ROW_H)}</div>`;
		return panel(W, H, html);
	}

	/** The game's tooltip. lines: [text, colour]; the first is the heading. */
	function tip(lines) {
		const body = lines.map((l, i) => `<div class="${i === 0 ? "t1" : ""}" style="color:${l[1] || "#fff"}">${l[0]}</div>`).join("");
		return { w: 200, h: 20 + lines.length * 18, html: `<div class="tip" style="position:relative;display:inline-grid">${body}</div>` };
	}

	// ------------------------------------------------------- Slide furniture

	const RETICLE = '<svg viewBox="0 0 400 400"><g fill="none" stroke="#d4a94e" stroke-width="10" stroke-linecap="round"><circle cx="200" cy="200" r="150"/><path d="M200 10v70M200 320v70M10 200h70M320 200h70"/></g></svg>';

	function chrome(o) {
		o = o || {};
		return (o.reticle ? `<div class="reticle" style="left:${o.reticle[0]}px;top:${o.reticle[1]}px">${RETICLE}</div>` : "")
			+ '<div class="frame"><i></i><i></i><i></i><i></i></div>'
			+ `<div class="brand">${LOGO}<span>Business Meeting <em>// PvP</em></span></div>`
			+ '<div class="tag">New in 0.6.0</div>'
			+ '<div class="footnote"><span>An addon for World of Warcraft: Forever</span>'
			+ "<span>Illustration with example data · in the game, class and spell icons are the game's own</span></div>";
	}

	function add(html) {
		document.querySelector(".slide").insertAdjacentHTML("beforeend", html);
	}

	function el(target) {
		return typeof target === "string" ? document.querySelector(target) : target;
	}

	/** A note beside a part of a frame, joined to it by a line.
	 *  o.side: where the note sits relative to the part ("left", "right", "below"). */
	function callout(target, o) {
		const r = el(target).getBoundingClientRect();
		const width = o.width || 330;
		const gap = o.gap || 100;
		const text = `<b>${o.title}</b>` + (o.text ? `<span>${o.text}</span>` : "");
		const small = o.small ? " small" : "";
		const cy = r.top + r.height / 2 + (o.dy || 0);
		if (o.side === "left") {
			const x2 = r.left - 10, x1 = x2 - gap;
			add(`<div class="leader" style="left:${x1}px;top:${cy - 1}px;width:${gap}px"></div><div class="dot" style="left:${x2}px;top:${cy}px"></div>`
				+ `<div class="callout left-of" style="left:${x1 - 18 - width}px;top:${cy - 11}px;width:${width}px">${text}</div>`);
		} else if (o.side === "right") {
			const x1 = r.right + 10, x2 = x1 + gap;
			add(`<div class="leader flip" style="left:${x1}px;top:${cy - 1}px;width:${gap}px"></div><div class="dot" style="left:${x1}px;top:${cy}px"></div>`
				+ `<div class="callout right-of" style="left:${x2 + 18}px;top:${cy - 11}px;width:${width}px">${text}</div>`);
		} else {
			const cx = r.left + r.width / 2 + (o.dx || 0), y1 = r.bottom + 10;
			add(`<div class="leader down" style="left:${cx - 1}px;top:${y1}px;height:${gap}px"></div><div class="dot" style="left:${cx}px;top:${y1}px"></div>`
				+ `<div class="callout${small}" style="left:${cx - width / 2}px;top:${y1 + gap + 12}px;width:${width}px;text-align:center">${text}</div>`);
		}
	}

	return { CLASS, ico, cls, spell, who, score, ui, panel, btn, bgTargets, bgTimers, cooldowns, mainWindow, matchDialog, excerpt, tip, chrome, add, callout, el, LOGO };
})();
