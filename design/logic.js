class Component extends DCLogic {
  state = {};

  lib() {
    if (this._lib) return this._lib;
    const T0 = Date.UTC(2026, 11, 27);
    const DAY = ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'];
    const dt = (o) => { const d = new Date(T0 + o * 864e5); return { w: DAY[d.getUTCDay()], d: d.getUTCDate(), s: d.getUTCDate() + '/' + (d.getUTCMonth() + 1) }; };
    const I = __ICONS__;
    const CAT = {
      rau: { n: 'Rau củ', bg: '#E1F0DA', fg: '#2C651D', d: I['carrot'], s: { mat: 4, da: 60, ke: 2 } },
      thit: { n: 'Thịt', bg: '#FADFDC', fg: '#9B2A20', d: I['beef'], s: { mat: 2, da: 90, ke: null } },
      ca: { n: 'Cá, hải sản', bg: '#DBE9F6', fg: '#1E5788', d: I['fish'], s: { mat: 1, da: 60, ke: null } },
      trung: { n: 'Trứng, sữa, đậu', bg: '#FAEDBE', fg: '#705000', d: I['egg'], s: { mat: 10, da: null, ke: 5 } },
      qua: { n: 'Trái cây', bg: '#FDE4CD', fg: '#984500', d: I['apple'], s: { mat: 7, da: 90, ke: 4 } },
      kho: { n: 'Gạo, mì, đồ khô', bg: '#ECE4D9', fg: '#64472A', d: I['wheat'], s: { mat: null, da: null, ke: null } },
      giavi: { n: 'Gia vị', bg: '#EAE2F4', fg: '#5B3B87', d: I['soup'], s: { mat: null, da: null, ke: null } },
    };
    const ART = __ART__;
    const LOC = { mat: 'Ngăn mát', da: 'Ngăn đá', ke: 'Kệ bếp' };
    const FOOD = {};
    ('thitbo|Thịt bò thăn|thit|g|500|mat;bachi|Thịt ba chỉ|thit|g|500|mat;suon|Sườn non|thit|g|600|mat;ga|Thịt gà ta|thit|kg|1|da;tom|Tôm sú|ca|g|300|da;caloc|Cá lóc|ca|g|800|mat;' +
     'trung|Trứng gà|trung|quả|10|mat;sua|Sữa tươi không đường|trung|hộp|4|mat;dauphu|Đậu phụ|trung|miếng|3|mat;' +
     'raumuong|Rau muống|rau|bó|1|mat;cachua|Cà chua|rau|g|500|mat;hanhtay|Hành tây|rau|củ|3|ke;hanhla|Hành lá|rau|g|100|mat;khoaitay|Khoai tây|rau|g|500|ke;carot|Cà rốt|rau|củ|3|mat;bido|Bí đỏ|rau|g|800|ke;caingot|Cải ngọt|rau|bó|2|mat;toi|Tỏi|rau|củ|5|ke;gung|Gừng|rau|g|100|ke;nam|Nấm rơm|rau|g|200|mat;' +
     'chuoi|Chuối|qua|nải|1|ke;cam|Cam sành|qua|kg|1|mat;tao|Táo|qua|kg|1|mat;dua|Dứa|qua|quả|1|ke;' +
     'gao|Gạo ST25|kho|kg|5|ke;mi|Mì trứng|kho|gói|3|ke;pho|Bánh phở khô|kho|gói|2|ke;' +
     'nuocmam|Nước mắm|giavi|chai|1|ke;dauan|Dầu ăn|giavi|chai|1|ke;duong|Đường|giavi|kg|1|ke;muoi|Muối i-ốt|giavi|gói|1|ke;me|Me chua|giavi|g|100|ke')
      .split(';').forEach((r) => { const [id, n, c, u, q, l] = r.split('|'); FOOD[id] = { id, n, c, u, q: +q, l }; });
    const REC = {
      canhchua: { n: 'Canh chua cá lóc', sv: 4, ing: [['caloc', 800, 'g'], ['cachua', 200, 'g'], ['dua', 0.5, 'quả'], ['me', 50, 'g'], ['hanhla', 30, 'g']], st: ['Làm sạch cá, cắt khúc, ướp muối 10 phút.', 'Nấu me với nước, lọc lấy nước chua.', 'Cho cá vào nấu chín, thêm dứa và cà chua.', 'Nêm vừa ăn, rắc hành lá rồi tắt bếp.'] },
      boxao: { n: 'Thịt bò xào hành tây', sv: 4, ing: [['thitbo', 500, 'g'], ['hanhtay', 2, 'củ'], ['toi', 2, 'củ']], st: ['Thái bò lát mỏng, ướp tỏi và nước mắm 15 phút.', 'Xào bò lửa lớn 2 phút, trút ra đĩa.', 'Xào hành tây vừa chín, cho bò vào đảo nhanh.'] },
      raumuong: { n: 'Rau muống xào tỏi', sv: 4, ing: [['raumuong', 1, 'bó'], ['toi', 1, 'củ']], st: ['Nhặt và rửa rau, để ráo.', 'Phi thơm tỏi, cho rau vào xào lửa lớn 3 phút.'] },
      suonram: { n: 'Sườn ram mặn', sv: 4, ing: [['suon', 600, 'g'], ['hanhla', 20, 'g']], st: ['Chần sườn, rửa sạch.', 'Ướp nước mắm, đường 20 phút.', 'Ram lửa nhỏ đến khi nước sánh lại.'] },
      trungchien: { n: 'Trứng chiên cà chua', sv: 2, ing: [['trung', 4, 'quả'], ['cachua', 150, 'g']], st: ['Xào cà chua cho mềm.', 'Đổ trứng đã đánh vào, chiên vàng hai mặt.'] },
      canhkhoai: { n: 'Canh khoai tây cà rốt', sv: 4, ing: [['khoaitay', 300, 'g'], ['carot', 2, 'củ']], st: ['Gọt vỏ, cắt miếng vừa ăn.', 'Nấu đến khi khoai mềm rồi nêm.'] },
      gaham: { n: 'Gà hầm cà rốt', sv: 4, ing: [['ga', 1, 'kg'], ['carot', 300, 'g']], st: ['Chặt gà miếng lớn, ướp 20 phút.', 'Hầm lửa nhỏ 40 phút, thêm cà rốt 15 phút cuối.'] },
    };
    const fmt = (q) => String(Math.round(q * 100) / 100).replace('.', ',');
    const qty = (q, u) => (u === 'g' && q >= 1000 ? fmt(q / 1000) + ' kg' : fmt(q) + ' ' + u);
    const step = (u) => (u === 'g' || u === 'ml' ? 50 : u === 'kg' ? 0.5 : 1);
    const base = (q, u) => (u === 'kg' ? [q * 1000, 'g'] : [q, u]);
    const plain = (s) => s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd');
    const life = (food, loc) => CAT[FOOD[food].c].s[loc];
    const memo = {}; const tl = (key, c) => memo[key] || (memo[key] = { ...CAT[c], ...(ART[key] || ART[{ rau: 'carot', thit: 'thitbo', ca: 'caloc', trung: 'trung', qua: 'tao', kho: 'gao', giavi: 'muoi' }[c]]) });
    const ft = (k) => tl(k, FOOD[k].c), fc = (c) => tl('c_' + c, c), fr = (id, r) => (ART['r_' + id] ? tl('r_' + id, FOOD[r.ing[0][0]].c) : ft(r.ing[0][0]));
    this._lib = { ft, fc, fr, dt, I, CAT, LOC, FOOD, REC, fmt, qty, step, base, plain, life };
    return this._lib;
  }

  seed() {
    if (this._seed) return this._seed;
    const { FOOD } = this.lib();
    const order = 'raumuong cachua hanhtay hanhla khoaitay carot bido toi nam caingot thitbo bachi ga caloc tom trung sua dauphu chuoi cam tao dua gao mi pho nuocmam dauan duong muoi me'.split(' ');
    const got = { caingot: 1, nam: 1, tom: 1, dauphu: 1, chuoi: 1, tao: 1, pho: 1, muoi: 1, duong: 1 };
    const mk = (ids, all) => ids.map((f, i) => ({ id: f + i, f, q: FOOD[f].q, u: FOOD[f].u, b: all || got[f] ? { q: FOOD[f].q, loc: FOOD[f].l } : null }));
    const lot = (id, f, q, u, l, e, est) => ({ id, f, q, u, l, e, est: !!est });
    this._seed = {
      screen: 'login', sheet: null, hist: [], toast: null, offline: false,
      f: { email: 'lan@example.com', pass: 'matkhau123', rname: '', remail: '', rpass: '', code: '', femail: 'lan@example.com', rcode: '', npass: '', famname: 'Nhà mình', lname: 'Đi chợ 27/12', qa: '', fs: '', rs: '', ms: '', ads: '', price: '', inv: '', recn: '', recst: '', adn: '', adc: '', uf: '' }, err: {},
      lists: [
        { id: 'l1', name: 'Đi chợ cuối tuần', a: 0, b: 0, st: 'shop', items: mk(order) },
        { id: 'l2', name: 'Đồ ăn sáng', a: 2, b: 2, st: 'draft', items: mk(['trung', 'sua', 'mi', 'chuoi', 'cam']).map((x) => ({ ...x, b: null })) },
        { id: 'l3', name: 'Đi chợ tuần trước', a: -7, b: -1, st: 'done', items: mk(order.slice(0, 18), true) },
        { id: 'l4', name: 'Mua đồ nướng', a: -9, b: -9, st: 'cancel', items: mk(['bachi', 'tom', 'nam']).map((x) => ({ ...x, b: null })) },
      ],
      lid: 'l1', openDone: false, line: null, buy: null, pick: {}, qcat: 'all', qmode: 'list', nd: 0, nmode: 'day',
      lots: [
        lot('a1', 'dauphu', 2, 'miếng', 'mat', -1, 1), lot('a2', 'sua', 2, 'hộp', 'mat', 0), lot('a3', 'raumuong', 1, 'bó', 'mat', 1, 1), lot('a4', 'suon', 400, 'g', 'mat', 1, 1), lot('a5', 'thitbo', 200, 'g', 'mat', 2, 1),
        lot('a6', 'cachua', 300, 'g', 'mat', 5, 1), lot('a7', 'cam', 1, 'kg', 'mat', 6, 1), lot('a8', 'trung', 6, 'quả', 'mat', 12), lot('a9', 'hanhtay', 4, 'củ', 'ke', 20), lot('b1', 'toi', 6, 'củ', 'ke', 30), lot('b2', 'ga', 1, 'kg', 'da', 60, 1), lot('b3', 'tom', 300, 'g', 'da', 45, 1),
        lot('b4', 'gao', 4, 'kg', 'ke', null), lot('b5', 'nuocmam', 1, 'chai', 'ke', null), lot('b6', 'muoi', 1, 'gói', 'ke', null),
      ],
      floc: 'all', fcat: {}, fexp: 'all', ed: null, lim: 3,
      plan: [
        { id: 'p1', d: 0, m: 'Tối', r: 'canhchua', n: 4 }, { id: 'p2', d: 0, m: 'Tối', r: 'raumuong', n: 4 }, { id: 'p3', d: 1, m: 'Tối', r: 'boxao', n: 6 }, { id: 'p4', d: 2, m: 'Tối', r: 'suonram', n: 4 },
        { id: 'p5', d: 3, m: 'Trưa', r: 'trungchien', n: 4 }, { id: 'p6', d: 4, m: 'Tối', r: 'canhkhoai', n: 4 }, { id: 'p7', d: 5, m: 'Tối', r: 'gaham', n: 4 },
      ],
      wk: 0, meal: null, am: { d: 3, m: 'Tối', r: null, n: 4 }, rid: 'boxao', rsv: 4, redit: null, recs: {}, gone: {},
      ga: 0, gb: 6, gq: {}, goff: {}, gopen: false,
      mem: [{ n: 'Lan', e: 'lan@example.com', o: true }, { n: 'Minh', e: 'minh@example.com' }, { n: 'Hoa', e: 'hoa@example.com' }], pend: ['tuan@example.com'], who: null, invited: true,
      adt: 'food', ade: null, hid: { pho: true }, days: {},
    };
    return this._seed;
  }

  preset(p) {
    const s = this.seed();
    const err = (e) => ({ err: e });
    const P = {
      login: {}, register: { screen: 'register' },
      registerErr: { screen: 'register', f: { ...s.f, rname: 'Minh', remail: 'minh@example', rpass: '1234' }, ...err({ remail: 'Email chưa đúng, ví dụ ten@gmail.com', rpass: 'Mật khẩu cần ít nhất 8 ký tự' }) },
      verify: { screen: 'verify' }, forgot: { screen: 'forgot' }, reset: { screen: 'reset' }, join: { screen: 'join' }, family: { screen: 'family' }, invite: { screen: 'family', sheet: 'invite' }, limit: { screen: 'family', sheet: 'limit' },
      lists: { screen: 'lists' }, listsEmpty: { screen: 'lists', lists: [] }, newList: { screen: 'lists', sheet: 'newList' }, quick: { screen: 'quick', pick: { trung: 10, raumuong: 1, thitbo: 500 }, lid: 'l2' },
      draft: { screen: 'list', lid: 'l2' }, shop: { screen: 'list' }, buy: { screen: 'list', sheet: 'buy', buy: { i: 'thitbo10', q: 500, loc: 'mat', e: 2, est: true } }, offline: { screen: 'list', offline: true, toast: { m: 'Đã mua Rau muống, cất vào Ngăn mát', a: 'Sửa', k: 'stay' }, justBought: true },
      fridge: { screen: 'fridge' }, filter: { screen: 'fridge', sheet: 'filter' }, item: { screen: 'item', ed: { id: 'a5', q: 200, u: 'g', l: 'mat', e: 2, est: true } }, takeout: { screen: 'item', sheet: 'takeout', ed: { id: 'a5', q: 200, u: 'g', l: 'mat', e: 2, est: true } },
      quickFridge: { screen: 'quick', qmode: 'fridge', pick: { thitbo: 500, cam: 1 } }, fridgeEmpty: { screen: 'fridge', lots: [] }, fridgeNone: { screen: 'fridge', f: { ...s.f, fs: 'bơ lạt' } },
      plan: { screen: 'plan' }, addMeal: { screen: 'addMeal', am: { d: 3, m: 'Tối', r: 'boxao', n: 4 } }, recipes: { screen: 'recipes' }, recipe: { screen: 'recipe', rsv: 6 }, recipeEdit: { screen: 'recipeEdit', redit: { id: 'boxao', sv: 4, ing: [['thitbo', 500, 'g'], ['hanhtay', 2, 'củ'], ['toi', 2, 'củ']] }, f: { ...s.f, recn: 'Thịt bò xào hành tây', recst: this.lib().REC.boxao.st.join('\n') } },
      genDate: { screen: 'genDate' }, gen: { screen: 'gen' }, genNone: { screen: 'gen', ga: 9, gb: 11 }, genEnough: { screen: 'gen', plan: [{ id: 'x', d: 0, m: 'Tối', r: 'raumuong', n: 4 }, { id: 'y', d: 5, m: 'Tối', r: 'trungchien', n: 2 }], ga: 0, gb: 0 },
      foodNew: { screen: 'quick', lid: 'l2', sheet: 'newFood', nf: { c: 'rau', u: 'bó' }, f: { ...s.f, qa: 'Rau dền' } }, mealMove: { screen: 'plan', sheet: 'meal', meal: { id: 'p3', d: 2, m: 'Tối', r: 'boxao', n: 6 } },
      admin: { screen: 'admin' }, adminFood: { screen: 'adminFood', ade: { id: 'hanhtay', c: 'rau', u: 'củ', k: 150 }, f: { ...s.f, adn: 'Hành tây' } }, adminCat: { screen: 'admin', adt: 'cat', sheet: 'adCat', ade: { id: 'thit', mat: 2, da: 90, ke: null }, f: { ...s.f, adc: 'Thịt' } }, adminUnit: { screen: 'admin', adt: 'unit' },
    };
    return P[p] || {};
  }

  get() {
    const s = Object.assign({}, this.seed(), this.preset(this.props.start), this.state);
    if (s.justBought && !this.state.lists) s.lists = s.lists.map((l) => (l.id === 'l1' ? { ...l, items: l.items.map((x) => (x.f === 'raumuong' ? { ...x, b: { q: 1, loc: 'mat' } } : x)) } : l));
    return s;
  }

  componentWillUnmount() { clearTimeout(this._t); }

  gen(s) {
    const { FOOD, REC, base } = this.lib();
    const stock = s.lots.map((l) => { const [q, u] = base(l.q, l.u); return { f: l.f, q, u, e: l.e }; }).sort((a, b) => (a.e ?? 1e9) - (b.e ?? 1e9));
    const by = {};
    const meals = s.plan.filter((p) => p.d >= s.ga && p.d <= s.gb).sort((a, b) => a.d - b.d);
    meals.forEach((p) => {
      const r = s.recs[p.r] || REC[p.r];
      r.ing.forEach(([f, q0, u0]) => {
        const [q, u] = base((q0 * p.n) / r.sv, u0);
        const k = f + '|' + u;
        const x = (by[k] = by[k] || { k, f, u, need: 0, have: 0, late: 0 });
        x.need += q;
        let left = q;
        stock.forEach((l) => {
          if (l.f !== f || l.u !== u || l.q <= 0 || left <= 0) return;
          if (l.e !== null && l.e < p.d) { if (l.e >= 0) x.late = Math.max(x.late, l.q); return; }
          const t = Math.min(left, l.q); l.q -= t; left -= t; x.have += t;
        });
      });
    });
    const all = Object.values(by).map((x) => { let b = x.need - x.have; if (x.u !== 'g' && x.u !== 'ml') b = Math.ceil(b - 1e-9); return { ...x, buy: Math.max(0, Math.round(b)) }; });
    const cnt = {}; all.forEach((x) => { cnt[x.f] = (cnt[x.f] || 0) + 1; });
    const ord = Object.keys(this.lib().CAT);
    all.forEach((x) => { x.clash = cnt[x.f] > 1; });
    all.sort((a, b) => b.clash - a.clash || ord.indexOf(FOOD[a.f].c) - ord.indexOf(FOOD[b.f].c));
    return { meals: meals.length, buy: all.filter((x) => x.buy > 0), enough: all.filter((x) => x.buy <= 0) };
  }

  renderVals() {
    const L = this.lib(); const { ft, fc, fr, dt, CAT, LOC, FOOD, fmt, qty, step, plain, life } = L;
    const s = this.get();
    const set = (o) => this.setState(o);
    const say = (m, a, fn) => { clearTimeout(this._t); this._t = setTimeout(() => this.setState({ toast: null }), 10000); return { toast: { m, a: a || null, fn } }; };
    const go = (screen, o) => set({ screen, sheet: null, toast: null, err: {}, hist: s.hist.concat(s.screen).slice(-12), ...(o || {}) });
    const tab = (screen, o) => set({ screen, sheet: null, toast: null, err: {}, hist: [], ...(o || {}) });
    const back = () => { const h = s.hist.slice(); const def = { list: 'lists', quick: s.qmode === 'fridge' ? 'fridge' : 'list', item: 'fridge', addMeal: 'plan', recipe: 'recipes', recipeEdit: 'recipes', genDate: 'plan', gen: 'genDate', admin: 'family', adminFood: 'admin', register: 'login', verify: 'register', forgot: 'login', reset: 'forgot', join: 'login' }; set({ screen: h.pop() || def[s.screen] || 'lists', hist: h, sheet: null, toast: null, err: {} }); };
    const G = '#14613A', INK = '#17211B', MUT = '#55625A';
    const REC = {}; Object.keys(L.REC).concat(Object.keys(s.recs)).forEach((k) => { if (!s.gone[k]) REC[k] = s.recs[k] || L.REC[k]; });
    const chip = (on) => ({ on, bg: on ? G : '#FFFFFF', fg: on ? '#FFFFFF' : INK, bd: on ? G : '#C9D3CB' });
    const v = { back, is: {}, sh: {}, G };
    ['login', 'register', 'verify', 'forgot', 'reset', 'join', 'lists', 'list', 'quick', 'fridge', 'item', 'plan', 'addMeal', 'recipes', 'recipe', 'recipeEdit', 'genDate', 'gen', 'family', 'admin', 'adminFood'].forEach((k) => { v.is[k] = s.screen === k; });
    ['newList', 'line', 'buy', 'listMenu', 'finish', 'filter', 'takeout', 'meal', 'recMenu', 'recDel', 'invite', 'limit', 'kick', 'adCat', 'adUnit', 'logout', 'ingr', 'cancelList', 'rq', 'newFood'].forEach((k) => { v.sh[k] = s.sheet === k; });
    v.close = () => set({ sheet: null });
    v.f = {}; Object.keys(s.f).forEach((k) => { v.f[k] = { v: s.f[k], err: s.err[k] || null, bd: s.err[k] ? '#9E1C1C' : '#B9C5BC', bad: !!s.err[k], good: !s.err[k], on: (e) => { const x = e.target.value; this.setState((st) => ({ f: { ...(st.f || s.f), [k]: x }, err: { ...(st.err || s.err), [k]: null } })); } }; });
    const F = (o) => ({ f: { ...s.f, ...o } });
    const mailOk = (x) => /^\S+@\S+\.\S+$/.test(x);
    const check = (e, fn) => { const bad = Object.fromEntries(Object.entries(e).filter(([, m]) => m)); Object.keys(bad).length ? set({ err: bad }) : fn(); };

    /* tài khoản */
    v.showPw = !!s.showPw; v.pwType = s.showPw ? 'text' : 'password'; v.togglePw = () => set({ showPw: !s.showPw }); v.pwLabel = s.showPw ? 'Ẩn' : 'Hiện';
    v.login = () => check({ email: mailOk(s.f.email) ? '' : 'Email chưa đúng, ví dụ ten@gmail.com', pass: s.f.pass ? '' : 'Nhập mật khẩu' }, () => tab('lists'));
    v.toRegister = () => go('register'); v.toForgot = () => go('forgot'); v.toLogin = () => tab('login');
    v.register = () => check({ rname: s.f.rname ? '' : 'Nhập tên để người nhà nhận ra bạn', remail: mailOk(s.f.remail) ? '' : 'Email chưa đúng, ví dụ ten@gmail.com', rpass: s.f.rpass.length >= 8 ? '' : 'Mật khẩu cần ít nhất 8 ký tự' }, () => go('verify'));
    v.verify = () => check({ code: /^\d{6}$/.test(s.f.code) ? '' : 'Mã gồm 6 chữ số' }, () => go('join'));
    v.resend = () => set(say('Đã gửi lại mã. Kiểm tra cả thư rác.'));
    v.sendReset = () => check({ femail: mailOk(s.f.femail) ? '' : 'Email chưa đúng, ví dụ ten@gmail.com' }, () => go('reset'));
    v.reset = () => check({ rcode: /^\d{6}$/.test(s.f.rcode) ? '' : 'Mã gồm 6 chữ số', npass: s.f.npass.length >= 8 ? '' : 'Mật khẩu cần ít nhất 8 ký tự' }, () => tab('login', say('Đã đổi mật khẩu. Đăng nhập lại nhé.')));
    v.mailTo = s.f.remail || 'minh@example.com'; v.mailReset = s.f.femail;
    v.invited = s.invited; v.accept = () => tab('lists', say('Bạn đã vào gia đình Nhà mình')); v.decline = () => set({ invited: false, ...say('Đã từ chối lời mời') });
    v.createFam = () => check({ famname: s.f.famname ? '' : 'Đặt tên cho gia đình' }, () => tab('lists', { lists: [], ...say('Đã tạo gia đình ' + s.f.famname) }));

    /* thanh dưới */
    v.nav = [['lists', 'Đi chợ', 'shopping-basket'], ['fridge', 'Tủ lạnh', 'refrigerator'], ['plan', 'Bữa ăn', 'utensils'], ['family', 'Gia đình', 'users']].map(([k, n, i]) => { const on = s.screen === k || (k === 'plan' && s.screen === 'recipes'); return { n, d: L.I[i], cur: on ? 'page' : null, bg: on ? '#DDEDE2' : 'transparent', fg: on ? '#0F4D2E' : MUT, w: on ? 600 : 500, go: () => tab(k) }; });

    /* danh sách mua */
    const ST = { shop: ['Đang mua', '#0F4D2E', '#DDEDE2'], draft: ['Nháp', '#3F4B44', '#E6EBE7'], done: ['Hoàn thành', '#3F4B44', '#E6EBE7'], cancel: ['Đã hủy', '#3F4B44', '#E6EBE7'] };
    const span = (l) => (l.a === l.b ? dt(l.a).w + ' ' + dt(l.a).s : dt(l.a).s + ' đến ' + dt(l.b).s);
    const row = (l) => { const n = l.items.length, b = l.items.filter((x) => x.b).length; return { name: l.name, sub: span(l) + ' · ' + (l.st === 'shop' ? 'đã mua ' + b + '/' + n : n + ' món'), st: ST[l.st][0], fg: ST[l.st][1], bg: ST[l.st][2], pct: n ? Math.round((b / n) * 100) + '%' : '0%', shop: l.st === 'shop', open: () => go('list', { lid: l.id, openDone: l.st === 'done' }) }; };
    v.nowLists = s.lists.filter((l) => l.st === 'shop' || l.st === 'draft').map(row); v.oldLists = s.lists.filter((l) => l.st === 'done' || l.st === 'cancel').map(row);
    v.noLists = !s.lists.length; v.hasOld = v.oldLists.length > 0; v.hasNow = v.nowLists.length > 0;
    v.openNew = () => set({ sheet: 'newList', nd: 0, nmode: 'day', ...F({ lname: 'Đi chợ ' + dt(0).s }) });
    v.nm = { day: { ...chip(s.nmode === 'day'), go: () => set({ nmode: 'day' }) }, week: { ...chip(s.nmode === 'week'), go: () => set({ nmode: 'week' }) } };
    v.nIsDay = s.nmode === 'day'; v.nWeek = dt(0).s + ' đến ' + dt(6).s; v.nIsWeek = !v.nIsDay;
    v.nDays = [0, 1, 2, 3, 4, 5, 6].map((d) => ({ w: d ? dt(d).w : 'Nay', d: dt(d).d, ...chip(s.nd === d), go: () => set({ nd: d, ...(/^Đi chợ \d/.test(s.f.lname) ? F({ lname: 'Đi chợ ' + dt(d).s }) : {}) }) }));
    v.createList = () => { const l = { id: 'n' + Date.now(), name: s.f.lname || 'Đi chợ', a: v.nIsDay ? s.nd : 0, b: v.nIsDay ? s.nd : 6, st: 'draft', items: [] }; set({ lists: [l].concat(s.lists), lid: l.id, screen: 'quick', qmode: 'list', pick: {}, qcat: 'all', sheet: null, hist: ['lists', 'list'], toast: null, ...F({ qa: '' }) }); };
    v.fromPlan = () => go('genDate');

    const cur = s.lists.find((l) => l.id === s.lid) || { name: '', a: 0, b: 0, st: 'draft', items: [] };
    const upd = (fn) => s.lists.map((l) => (l.id === cur.id ? fn(l) : l));
    const lotOf = (it, q, loc, e, est) => ({ id: 'z' + it.id + Date.now(), f: it.f, q, u: it.u, l: loc, e, est });
    const buyIt = (it, d) => { const lot = lotOf(it, d.q, d.loc, d.e, d.est); const lists = upd((l) => ({ ...l, items: l.items.map((x) => (x.id === it.id ? { ...x, b: { ...d, lot: lot.id } } : x)) })); const old = it.b && it.b.lot; return { lists, lots: s.lots.filter((x) => x.id !== old).concat(lot) }; };
    const defBuy = (it) => { const loc = FOOD[it.f].l; const e = life(it.f, loc); return { q: it.q, loc, e, est: e !== null }; };
    const openBuy = (it, st) => { const b = it.b && it.b.e !== undefined ? it.b : { ...defBuy(it), ...(it.b ? { q: it.b.q } : {}) }; return { sheet: 'buy', buy: { i: it.id, q: b.q, loc: b.loc, e: b.e, est: b.est }, toast: null, f: { ...((st || s).f || s.f), price: b.price || '' } }; };
    const shop = cur.st === 'shop', draft = cur.st === 'draft';
    const li = (it) => ({
      n: FOOD[it.f].n, t: ft(it.f), q: qty(it.b ? it.b.q : it.q, it.u), id: it.id, shop, plainRow: !shop, got: !!it.b,
      label: (it.b ? 'Bỏ đánh dấu ' : 'Đánh dấu đã mua ') + FOOD[it.f].n,
      tick: () => {
        if (it.b) { set({ lists: upd((l) => ({ ...l, items: l.items.map((x) => (x.id === it.id ? { ...x, b: null } : x)) })), lots: s.lots.filter((x) => x.id !== it.b.lot), ...say('Đã bỏ đánh dấu ' + FOOD[it.f].n) }); return; }
        const d = defBuy(it); const r = buyIt(it, d); const nit = r.lists.find((l) => l.id === cur.id).items.find((x) => x.id === it.id);
        set({ ...r, ...say('Đã mua ' + FOOD[it.f].n + ', cất vào ' + LOC[d.loc], 'Sửa', () => this.setState((st) => openBuy(nit, st))) });
      },
      open: () => { if (shop) set(openBuy(it)); else if (draft) set({ sheet: 'line', line: { i: it.id, q: it.q } }); },
    });
    const group = (items) => Object.keys(CAT).map((c) => ({ c, t: fc(c), n: CAT[c].n, items: items.filter((x) => FOOD[x.f].c === c).map(li) })).filter((g) => g.items.length);
    const left = cur.items.filter((x) => !x.b), done = cur.items.filter((x) => x.b);
    v.li = { name: cur.name, sub: span(cur) + ' · ' + ST[cur.st][0], n: cur.items.length, left: left.length, done: done.length, pct: cur.items.length ? Math.round((done.length / cur.items.length) * 100) + '%' : '0%', shop, notShop: !shop, draft, closed: !shop && !draft, live: shop || draft, empty: !cur.items.length, hasDone: done.length > 0, allDone: shop && !left.length && cur.items.length > 0, groups: group(left), bought: done.map(li), open: s.openDone, tog: () => set({ openDone: !s.openDone }), rot: s.openDone ? '90deg' : '0deg', closedMsg: cur.st === 'cancel' ? 'Danh sách đã hủy, chỉ xem được.' : 'Danh sách đã hoàn thành, chỉ xem được.' };
    v.li.start = v.li.draft && !v.li.empty; v.li.fresh = v.li.draft && v.li.empty;
    v.startShop = () => set({ lists: upd((l) => ({ ...l, st: 'shop' })), ...say('Chạm vào vòng tròn khi mua xong món') });
    v.addMore = () => go('quick', { qmode: 'list', pick: {}, qcat: 'all', ...F({ qa: '' }) });
    v.finish = () => { if (left.length) set({ sheet: 'finish' }); else v.finishYes(); };
    v.finishYes = () => set({ lists: upd((l) => ({ ...l, st: 'done' })), screen: 'lists', sheet: null, hist: [], ...say('Đã hoàn thành ' + cur.name) });
    v.listMenu = () => set({ sheet: 'listMenu', ...F({ lname: cur.name }) });
    v.renameList = () => set({ lists: upd((l) => ({ ...l, name: s.f.lname || l.name })), sheet: null });
    v.askCancel = () => set({ sheet: 'cancelList' });
    v.cancelList = () => set({ lists: upd((l) => ({ ...l, st: 'cancel' })), screen: 'lists', sheet: null, hist: [], ...say('Đã hủy ' + cur.name) });
    v.delList = () => { const keep = s.lists; set({ lists: s.lists.filter((l) => l.id !== cur.id), screen: 'lists', sheet: null, hist: [], ...say('Đã xóa ' + cur.name, 'Hoàn tác', () => this.setState({ lists: keep, toast: null })) }); };
    v.offline = s.offline;

    /* ô số lượng: bấm cộng trừ hoặc gõ tay */
    const UN = ['g', 'kg', 'ml', 'lít', 'quả', 'củ', 'bó', 'hộp', 'gói', 'miếng', 'chai', 'nải'];
    const qin = (o, u, put) => ({ u, raw: o.qs !== undefined ? o.qs : fmt(o.q), badQ: o.qs !== undefined && !(parseFloat(o.qs.replace(',', '.')) > 0), type: (e) => { const t = e.target.value; const n = parseFloat(t.replace(',', '.')); put({ qs: t, ...(n > 0 ? { q: n } : {}) }); }, dec: () => put({ qs: undefined, q: Math.max(step(u), o.q - step(u)) }), inc: () => put({ qs: undefined, q: o.q + step(u) }) });
    const unitChips = (now, put) => UN.map((u) => ({ n: u, ...chip(now === u), go: () => put(u) }));
    /* sửa dòng nháp */
    const ln = s.line && cur.items.find((x) => x.id === s.line.i);
    v.ln = ln ? { n: FOOD[ln.f].n, t: ft(ln.f), ...qin(s.line, s.line.u || ln.u, (o) => set({ line: { ...s.line, ...o } })), units: unitChips(s.line.u || ln.u, (u) => set({ line: { ...s.line, u } })), save: () => { if (!v.ln.badQ) set({ lists: upd((l) => ({ ...l, items: l.items.map((x) => (x.id === ln.id ? { ...x, q: s.line.q, u: s.line.u || x.u } : x)) })), sheet: null }); }, del: () => { const keep = s.lists; set({ lists: upd((l) => ({ ...l, items: l.items.filter((x) => x.id !== ln.id) })), sheet: null, ...say('Đã bỏ ' + FOOD[ln.f].n, 'Hoàn tác', () => this.setState({ lists: keep, toast: null })) }); } } : {};

    /* hạn dùng: dùng chung cho lúc mua và lúc sửa đồ trong tủ */
    const exp = (o, food, put) => ({ has: o.e !== null, none: o.e === null, d: o.e === null ? 'Không ghi hạn' : dt(o.e).w + ' ' + dt(o.e).s, hint: o.e === null ? 'Món này không cần theo dõi hạn' : o.est ? 'Ước tính theo loại và nơi cất' : 'Bạn đã nhập', dec: () => put({ e: Math.max(0, o.e - 1), est: false }), inc: () => put({ e: o.e + 1, est: false }), clear: () => put({ e: null, est: false }), add: () => { const x = life(food, o.loc || o.l); put({ e: x === null ? 7 : x, est: x !== null }); } });
    const locs = (now, put) => Object.keys(LOC).map((k) => ({ n: LOC[k], ...chip(now === k), go: () => put(k) }));

    const bi = s.buy && cur.items.find((x) => x.id === s.buy.i);
    if (bi) {
      const put = (o) => set({ buy: { ...s.buy, ...o } });
      v.bu = { n: FOOD[bi.f].n, t: ft(bi.f), want: 'Cần mua ' + qty(bi.q, bi.u), ...qin(s.buy, bi.u, put), locs: locs(s.buy.loc, (k) => { const e = life(bi.f, k); put({ loc: k, ...(s.buy.est || s.buy.e === null ? { e, est: e !== null } : {}) }); }), e: exp(s.buy, bi.f, put), save: () => v.bu.badQ || set({ ...buyIt(bi, { q: s.buy.q, loc: s.buy.loc, e: s.buy.e, est: s.buy.est, price: s.f.price }), sheet: null, ...say('Đã cất ' + FOOD[bi.f].n + ' vào ' + LOC[s.buy.loc]) }) };
    } else v.bu = { e: {}, t: {}, locs: [] };

    /* thêm nhanh */
    const inF = s.qmode === 'fridge';
    const q0 = plain(s.f.qa.trim());
    const freq = 'trung raumuong thitbo cachua sua chuoi hanhla dauphu bachi cam caingot toi'.split(' ');
    let foods = q0 ? Object.keys(FOOD).filter((k) => plain(FOOD[k].n).includes(q0)) : s.qcat === 'all' ? freq : Object.keys(FOOD).filter((k) => FOOD[k].c === s.qcat);
    foods = foods.filter((k) => !s.hid[k]);
    const atHome = (k) => { const m = {}; s.lots.forEach((l) => { if (l.f !== k || (l.e !== null && l.e < 0)) return; const [q, u] = L.base(l.q, l.u); m[u] = (m[u] || 0) + q; }); const t = Object.keys(m).map((u) => qty(m[u], u)); return t.length ? 'Nhà còn ' + t.join(' và ') : ''; };
    v.qk = {
      canAdd: !foods.length && q0.length > 0, addNew: () => set({ sheet: 'newFood', nf: { c: 'rau', u: 'g' } }), addLb: 'Thêm “' + s.f.qa.trim() + '”',
      title: inF ? 'Cất đồ vào tủ' : 'Thêm món', none: !foods.length, term: s.f.qa,
      cats: [{ n: 'Hay mua', ...chip(s.qcat === 'all' && !q0), go: () => set({ qcat: 'all', ...F({ qa: '' }) }) }].concat(Object.keys(CAT).map((c) => ({ n: CAT[c].n, ...chip(s.qcat === c && !q0), go: () => set({ qcat: c, ...F({ qa: '' }) }) }))),
      items: foods.map((k) => { const x = FOOD[k], n = s.pick[k], on = n !== undefined; const e = life(k, x.l); const p = (o) => set({ pick: { ...s.pick, ...o } }); const drop = () => { const c = { ...s.pick }; delete c[k]; set({ pick: c }); };
        return { n: x.n, t: ft(k), on, off: !on, bg: on ? '#EEF6F0' : '#FFFFFF', sub: inF ? LOC[x.l] + (e === null ? ' · không cần hạn' : ' · hạn ' + dt(e).s + ' ước tính') : [cur.items.some((i) => i.f === k) ? 'Đã ghi' : '', atHome(k)].filter(Boolean).join(' · ') || 'Lần trước ' + qty(x.q, x.u), q: qty(on ? n : x.q, x.u), add: () => p({ [k]: x.q }), inc: () => p({ [k]: n + step(x.u) }), dec: () => (n - step(x.u) > 0 ? p({ [k]: n - step(x.u) }) : drop()), la: 'Thêm ' + x.n, li: 'Tăng ' + x.n, ld: 'Giảm ' + x.n }; }),
    };
    const nf = s.nf || { c: 'rau', u: 'g' };
    v.nf = { n: s.f.qa.trim(), cats: Object.keys(CAT).map((c) => ({ n: CAT[c].n, ...chip(nf.c === c), go: () => set({ nf: { ...nf, c } }) })), units: UN.map((u) => ({ n: u, ...chip(nf.u === u), go: () => set({ nf: { ...nf, u } }) })), save: () => { const k = 'my' + Date.now(); const q = nf.u === 'g' || nf.u === 'ml' ? 500 : 1; FOOD[k] = { id: k, n: s.f.qa.trim(), c: nf.c, u: nf.u, q, l: CAT[nf.c].s.mat === null ? 'ke' : 'mat' }; set({ sheet: null, qcat: nf.c, pick: { ...s.pick, [k]: q }, ...F({ qa: '' }), ...say('Đã thêm ' + FOOD[k].n + ', chỉ nhà mình thấy') }); } };
    const pk = Object.keys(s.pick);
    v.qk.btn = pk.length ? (inF ? 'Cất ' + pk.length + ' món vào tủ' : 'Thêm ' + pk.length + ' món') : 'Chạm vào món để chọn';
    v.qk.dis = !pk.length; v.qk.bb = pk.length ? G : '#DCE3DD'; v.qk.bf = pk.length ? '#FFFFFF' : '#4B5850';
    v.qk.save = () => {
      if (!pk.length) return;
      if (inF) { set({ lots: s.lots.concat(pk.map((k, i) => { const e = life(k, FOOD[k].l); return { id: 'q' + Date.now() + i, f: k, q: s.pick[k], u: FOOD[k].u, l: FOOD[k].l, e, est: e !== null }; })), pick: {}, screen: 'fridge', hist: [], ...say('Đã cất ' + pk.length + ' món vào tủ') }); return; }
      const items = cur.items.slice();
      pk.forEach((k, i) => { const j = items.findIndex((x) => x.f === k && x.u === FOOD[k].u && !x.b); if (j >= 0) items[j] = { ...items[j], q: items[j].q + s.pick[k] }; else items.push({ id: k + Date.now() + i, f: k, q: s.pick[k], u: FOOD[k].u, b: null }); });
      set({ lists: upd((l) => ({ ...l, items })), pick: {}, screen: 'list', hist: ['lists'], ...say('Đã thêm ' + pk.length + ' món') });
    };

    /* tủ lạnh */
    const when = (e) => (e === null ? '' : e < 0 ? 'Quá hạn ' + -e + ' ngày' : e === 0 ? 'Hết hạn hôm nay' : e <= 14 ? 'Còn ' + e + ' ngày' : 'Hạn ' + dt(e).s);
    const cls = (l) => (l.e === null ? 'none' : l.e < 0 ? 'over' : l.e <= s.lim ? 'soon' : 'ok');
    const fq = plain(s.f.fs.trim()); const anyCat = Object.values(s.fcat).some(Boolean);
    const seen = s.lots.filter((l) => (s.floc === 'all' || l.l === s.floc) && (!anyCat || s.fcat[FOOD[l.f].c]) && (s.fexp === 'all' || cls(l) === s.fexp) && (!fq || plain(FOOD[l.f].n).includes(fq))).sort((a, b) => (a.e ?? 1e9) - (b.e ?? 1e9));
    const lotRow = (l) => { const c = cls(l); return { n: FOOD[l.f].n, t: ft(l.f), q: qty(l.q, l.u), loc: LOC[l.l], when: when(l.e), est: l.est && l.e !== null, fg: c === 'over' ? '#9E1C1C' : c === 'soon' ? '#8F4000' : MUT, w: c === 'over' || c === 'soon' ? 600 : 400, open: () => go('item', { ed: { id: l.id, q: l.q, u: l.u, l: l.l, e: l.e, est: l.est } }) }; };
    v.fr = { groups: [['over', 'Quá hạn', '#9E1C1C'], ['soon', 'Sắp hết hạn', '#8F4000'], ['ok', 'Còn hạn', INK], ['none', 'Không ghi hạn', INK]].map(([k, n, fg]) => ({ n, fg, items: seen.filter((l) => cls(l) === k).map(lotRow) })).map((g) => ({ ...g, c: g.items.length })).filter((g) => g.c), empty: !s.lots.length, none: s.lots.length > 0 && !seen.length, any: s.lots.length > 0, locs: [{ n: 'Tất cả', ...chip(s.floc === 'all'), go: () => set({ floc: 'all' }) }].concat(locs(s.floc, (k) => set({ floc: k }))), act: anyCat || s.fexp !== 'all', count: 'Xem ' + seen.length + ' món' };
    v.fr.fbg = v.fr.act ? '#DDEDE2' : '#FFFFFF'; v.fr.flabel = v.fr.act ? 'Lọc, đang bật' : 'Lọc';
    v.openFilter = () => set({ sheet: 'filter' }); v.clearFilter = () => set({ fcat: {}, fexp: 'all', floc: 'all', ...F({ fs: '' }) });
    v.fCats = Object.keys(CAT).map((c) => ({ n: CAT[c].n, ...chip(!!s.fcat[c]), go: () => set({ fcat: { ...s.fcat, [c]: !s.fcat[c] } }) }));
    v.fExps = [['all', 'Tất cả'], ['soon', 'Sắp hết hạn'], ['over', 'Quá hạn'], ['none', 'Không ghi hạn']].map(([k, n]) => ({ n, ...chip(s.fexp === k), go: () => set({ fexp: k }) }));
    v.addFridge = () => go('quick', { qmode: 'fridge', pick: {}, qcat: 'all', ...F({ qa: '' }) });
    const ed = s.ed, elot = ed && s.lots.find((l) => l.id === ed.id);
    if (elot) {
      const put = (o) => set({ ed: { ...ed, ...o } }); const nm = FOOD[elot.f].n;
      const out = (why) => { const keep = s.lots; set({ lots: s.lots.filter((l) => l.id !== ed.id), screen: 'fridge', sheet: null, hist: [], ...say(nm + ': ' + why, 'Hoàn tác', () => this.setState({ lots: keep, toast: null })) }); };
      v.ed = { n: nm, t: ft(elot.f), cat: CAT[FOOD[elot.f].c].n, ...qin(ed, ed.u, put), locs: locs(ed.l, (k) => { const e = life(elot.f, k); put({ l: k, ...(ed.est ? { e, est: e !== null } : {}) }); }), e: exp(ed, elot.f, put), save: () => v.ed.badQ || tab('fridge', { lots: s.lots.map((l) => (l.id === ed.id ? { ...l, ...ed, qs: undefined } : l)), ...say('Đã lưu ' + nm) }), ask: () => set({ sheet: 'takeout' }), used: () => out('đã dùng'), waste: () => out('bỏ đi') };
    } else v.ed = { e: {}, t: {}, locs: [] };

    /* bữa ăn */
    v.seg = { plan: { ...chip(s.screen === 'plan'), go: () => tab('plan') }, rec: { ...chip(s.screen === 'recipes'), go: () => tab('recipes') } };
    ['plan', 'rec'].forEach((k) => { const on = v.seg[k].on; v.seg[k].bg = on ? '#FFFFFF' : 'transparent'; v.seg[k].w = on ? 600 : 500; v.seg[k].fg = on ? INK : '#3F4B44'; });
    const w0 = s.wk * 7;
    v.wk = { label: dt(w0).s + ' đến ' + dt(w0 + 6).s, prev: () => set({ wk: s.wk - 1 }), next: () => set({ wk: s.wk + 1 }), days: [0, 1, 2, 3, 4, 5, 6].map((i) => { const d = w0 + i, m = s.plan.filter((p) => p.d === d && REC[p.r]).sort((a, b) => ['Sáng', 'Trưa', 'Tối'].indexOf(a.m) - ['Sáng', 'Trưa', 'Tối'].indexOf(b.m)); return { w: d === 0 ? 'Nay' : dt(d).w, d: dt(d).d, fg: d === 0 ? '#0F4D2E' : INK, bg: d === 0 ? '#DDEDE2' : 'transparent', none: !m.length, la: 'Thêm món ngày ' + dt(d).s, add: () => go('addMeal', { am: { d, m: 'Tối', r: null, n: 4 }, ...F({ ms: '' }) }), meals: m.map((p) => ({ n: REC[p.r].n, t: fr(p.r, REC[p.r]), sub: p.m + ' · ' + p.n + ' người', open: () => set({ sheet: 'meal', meal: p }) })) }; }) };
    v.toGen = () => go('genDate');
    const ml = s.meal;
    v.ml = ml && REC[ml.r] ? { n: REC[ml.r].n, sub: ml.m + ' ' + dt(ml.d).w + ' ' + dt(ml.d).s, q: ml.n + ' người', days: [0, 1, 2, 3, 4, 5, 6].map((i) => { const d = (ml.d >= 0 ? Math.floor(ml.d / 7) * 7 : ml.d) + i; return { w: d === 0 ? 'Nay' : dt(d).w, d: dt(d).d, ...chip(ml.d === d), go: () => set({ meal: { ...ml, d } }) }; }), dec: () => set({ meal: { ...ml, n: Math.max(1, ml.n - 1) } }), inc: () => set({ meal: { ...ml, n: ml.n + 1 } }), save: () => { const was = s.plan.find((p) => p.id === ml.id), keep = s.plan; set({ plan: s.plan.map((p) => (p.id === ml.id ? ml : p)), sheet: null, ...(was && was.d !== ml.d ? say('Đã dời ' + REC[ml.r].n + ' sang ' + dt(ml.d).w + ' ' + dt(ml.d).s, 'Hoàn tác', () => this.setState({ plan: keep, toast: null })) : {}) }); }, view: () => go('recipe', { rid: ml.r, rsv: ml.n }), del: () => { const keep = s.plan; set({ plan: s.plan.filter((p) => p.id !== ml.id), sheet: null, ...say('Đã bỏ ' + REC[ml.r].n, 'Hoàn tác', () => this.setState({ plan: keep, toast: null })) }); } } : {};
    const am = s.am, mq = plain(s.f.ms.trim()); const aw = am.d >= 0 ? Math.floor(am.d / 7) * 7 : am.d;
    v.am = { days: [0, 1, 2, 3, 4, 5, 6].map((i) => ({ w: aw + i === 0 ? 'Nay' : dt(aw + i).w, d: dt(aw + i).d, ...chip(am.d === aw + i), go: () => set({ am: { ...am, d: aw + i } }) })), slots: ['Sáng', 'Trưa', 'Tối'].map((m) => ({ n: m, ...chip(am.m === m), go: () => set({ am: { ...am, m } }) })), q: am.n + ' người', dec: () => set({ am: { ...am, n: Math.max(1, am.n - 1) } }), inc: () => set({ am: { ...am, n: am.n + 1 } }), recs: Object.keys(REC).filter((k) => !mq || plain(REC[k].n).includes(mq)).map((k) => ({ n: REC[k].n, on: am.r === k, bg: am.r === k ? '#EEF6F0' : '#FFFFFF', rb: am.r === k ? G : '#7C8A81', go: () => set({ am: { ...am, r: k } }) })), dis: !am.r, bb: am.r ? G : '#DCE3DD', bf: am.r ? '#FFFFFF' : '#4B5850', btn: am.r ? 'Thêm vào kế hoạch' : 'Chọn một món', save: () => { if (am.r) tab('plan', { wk: Math.floor(am.d / 7), plan: s.plan.concat({ id: 'm' + Date.now(), ...am }), ...say('Đã thêm ' + REC[am.r].n + ' vào ' + dt(am.d).w + ' ' + dt(am.d).s) }); } };
    v.am.none = !v.am.recs.length;

    /* công thức */
    const rq = plain(s.f.rs.trim());
    v.recs = Object.keys(REC).filter((k) => !rq || plain(REC[k].n).includes(rq)).map((k) => ({ n: REC[k].n, sub: REC[k].sv + ' người · ' + REC[k].ing.length + ' nguyên liệu', t: fr(k, REC[k]), open: () => go('recipe', { rid: k, rsv: REC[k].sv }) }));
    v.noRecs = !v.recs.length;
    const rc = REC[s.rid] || Object.values(REC)[0];
    v.rc = { n: rc.n, q: s.rsv + ' người', dec: () => set({ rsv: Math.max(1, s.rsv - 1) }), inc: () => set({ rsv: s.rsv + 1 }), ing: rc.ing.map(([f, q, u]) => ({ n: FOOD[f].n, t: ft(f), q: qty((q * s.rsv) / rc.sv, u) })), st: rc.st.map((t, i) => ({ t, i: i + 1 })), menu: () => set({ sheet: 'recMenu' }), plan: () => go('addMeal', { am: { d: 0, m: 'Tối', r: s.rid, n: s.rsv } }) };
    const used = s.plan.filter((p) => p.r === s.rid);
    v.rc.warn = used.length ? 'Món này đang có trong kế hoạch ngày ' + used.map((p) => dt(p.d).s).join(', ') + '. Xóa công thức sẽ bỏ món khỏi những ngày đó.' : 'Công thức sẽ mất khỏi danh sách.';
    v.rc.edit = () => go('recipeEdit', { redit: { id: s.rid, sv: rc.sv, ing: rc.ing.map((x) => x.slice()) }, ...F({ recn: rc.n, recst: rc.st.join('\n') }) });
    v.rc.askDel = () => set({ sheet: 'recDel' }); v.rc.del = () => tab('recipes', { gone: { ...s.gone, [s.rid]: true }, plan: s.plan.filter((p) => p.r !== s.rid), ...say('Đã xóa ' + rc.n) });
    v.newRec = () => go('recipeEdit', { redit: { id: null, sv: 4, ing: [] }, ...F({ recn: '', recst: '' }) });
    const re = s.redit || { sv: 4, ing: [] }; const rput = (o) => set({ redit: { ...re, ...o }, err: { ...s.err, ing: null } });
    v.re = { title: re.id ? 'Sửa công thức' : 'Công thức mới', q: re.sv + ' người', dec: () => rput({ sv: Math.max(1, re.sv - 1) }), inc: () => rput({ sv: re.sv + 1 }), err: s.err.ing || null, ing: re.ing.map(([f, q, u], i) => ({ n: FOOD[f].n, t: ft(f), q: qty(q, u), open: () => set({ sheet: 'rq', iq: { i, q, u } }), inc: () => rput({ ing: re.ing.map((x, j) => (j === i ? [f, q + step(u), u] : x)) }), dec: () => rput({ ing: q - step(u) > 0 ? re.ing.map((x, j) => (j === i ? [f, q - step(u), u] : x)) : re.ing.filter((x, j) => j !== i) }), li: 'Tăng ' + FOOD[f].n, ld: 'Giảm ' + FOOD[f].n })), add: () => set({ sheet: 'ingr', ...F({ ms: '' }) }), pick: Object.keys(FOOD).filter((k) => !re.ing.some((x) => x[0] === k) && (!mq || plain(FOOD[k].n).includes(mq))).slice(0, 5).map((k) => ({ n: FOOD[k].n, t: ft(k), q: qty(FOOD[k].q, FOOD[k].u), go: () => set({ redit: { ...re, ing: re.ing.concat([[k, FOOD[k].q, FOOD[k].u]]) }, sheet: null, err: { ...s.err, ing: null } }) })), save: () => check({ recn: s.f.recn.trim() ? '' : 'Đặt tên cho món', ing: re.ing.length ? '' : 'Thêm ít nhất một nguyên liệu' }, () => { const id = re.id || 'r' + Date.now(); set({ recs: { ...s.recs, [id]: { n: s.f.recn.trim(), sv: re.sv, ing: re.ing, st: s.f.recst.split('\n').filter((x) => x.trim()) } }, rid: id, rsv: re.sv, screen: 'recipe', hist: ['recipes'], ...say('Đã lưu công thức') }); }) };
    const iq = s.iq && re.ing[s.iq.i];
    v.rq = iq ? { n: FOOD[iq[0]].n, ...qin(s.iq, s.iq.u, (o) => set({ iq: { ...s.iq, ...o } })), units: unitChips(s.iq.u, (u) => set({ iq: { ...s.iq, u } })), save: () => { if (!v.rq.badQ) set({ redit: { ...re, ing: re.ing.map((x, j) => (j === s.iq.i ? [x[0], s.iq.q, s.iq.u] : x)) }, sheet: null }); }, del: () => set({ redit: { ...re, ing: re.ing.filter((x, j) => j !== s.iq.i) }, sheet: null }) } : {};
    v.re.noPick = !v.re.pick.length;

    /* tạo danh sách từ kế hoạch */
    const inR = (d) => d >= s.ga && d <= s.gb;
    v.gd = { days: Array.from({ length: 14 }, (_, d) => { const edge = d === s.ga || d === s.gb; const has = s.plan.some((p) => p.d === d); return { w: d ? dt(d).w : 'Nay', d: dt(d).d, has, bg: edge ? G : inR(d) ? '#DDEDE2' : '#FFFFFF', fg: edge ? '#FFFFFF' : INK, dot: has ? (edge ? '#FFFFFF' : G) : 'transparent', on: inR(d), la: dt(d).w + ' ' + dt(d).s + (has ? ', có món' : ''), go: () => { if (s.ghalf && d > s.ga) set({ gb: d, ghalf: false, gq: {}, goff: {}, gforce: {} }); else set({ ga: d, gb: d, ghalf: true, gq: {}, goff: {}, gforce: {} }); } }; }), label: s.ga === s.gb ? dt(s.ga).w + ' ' + dt(s.ga).s : dt(s.ga).w + ' ' + dt(s.ga).s + ' đến ' + dt(s.gb).w + ' ' + dt(s.gb).s, half: !!s.ghalf, next: () => go('gen', { ghalf: false }) };
    const g = this.gen({ ...s, recs: { ...L.REC, ...s.recs } });
    const force = s.gforce || {}; g.enough.filter((x) => force[x.k]).forEach((x) => g.buy.push({ ...x, buy: x.u === 'g' || x.u === 'ml' ? Math.round(x.need) : Math.ceil(x.need - 1e-9), forced: true })); g.enough = g.enough.filter((x) => !force[x.k]);
    v.gd.count = g.meals ? g.meals + ' món đã lên kế hoạch' : 'Chưa có món nào trong những ngày này';
    v.gd.dup = s.lists.some((l) => l.auto && (l.st === 'draft' || l.st === 'shop') && l.a <= s.gb && l.b >= s.ga);
    const kept = g.buy.filter((x) => !s.goff[x.k]);
    v.ge = {
      label: v.gd.label, none: !g.meals, enough: g.meals > 0 && !g.buy.length, some: g.buy.length > 0, clash: g.buy.some((x) => x.clash), hasEnough: g.meals > 0 && g.enough.length > 0, nEnough: g.enough.length, open: s.gopen, rot: s.gopen ? '90deg' : '0deg', tog: () => set({ gopen: !s.gopen }),
      items: g.buy.map((x) => { const q = s.gq[x.k] ?? x.buy, off = !!s.goff[x.k]; return { n: FOOD[x.f].n, t: ft(x.f), q: qty(q, x.u), on: !off, off, clash: x.clash, why: x.forced ? 'Bạn chọn vẫn mua' : x.late ? 'Cần ' + qty(x.need, x.u) + '. Tủ có ' + qty(x.late, x.u) + ' nhưng hết hạn trước ngày nấu' : x.have ? 'Cần ' + qty(x.need, x.u) + ', tủ còn ' + qty(x.have, x.u) : '', op: off ? '#55625A' : INK, deco: off ? 'line-through' : 'none', cbg: off ? '#FFFFFF' : G, cbd: off ? '#7C8A81' : G, tog: () => set({ goff: { ...s.goff, [x.k]: !off } }), inc: () => set({ gq: { ...s.gq, [x.k]: q + step(x.u) } }), dec: () => set({ gq: { ...s.gq, [x.k]: Math.max(step(x.u), q - step(x.u)) } }), la: 'Mua ' + FOOD[x.f].n, li: 'Tăng ' + FOOD[x.f].n, ld: 'Giảm ' + FOOD[x.f].n }; }),
      have: g.enough.map((x) => ({ n: FOOD[x.f].n, why: 'Cần ' + qty(x.need, x.u) + ', tủ còn đủ', la: 'Vẫn mua ' + FOOD[x.f].n, force: () => set({ gforce: { ...force, [x.k]: true } }) })),
      btn: kept.length ? 'Lưu ' + kept.length + ' món thành danh sách' : 'Chọn ít nhất một món', dis: !kept.length, bb: kept.length ? G : '#DCE3DD', bf: kept.length ? '#FFFFFF' : '#4B5850',
      save: () => { if (!kept.length) return; const l = { id: 'g' + Date.now(), auto: true, name: 'Mua cho ' + (s.ga === s.gb ? dt(s.ga).s : dt(s.ga).s + ' đến ' + dt(s.gb).s), a: s.ga, b: s.gb, st: 'draft', items: kept.map((x, i) => ({ id: x.f + i, f: x.f, q: s.gq[x.k] ?? x.buy, u: x.u, b: null })) }; set({ lists: [l].concat(s.lists), lid: l.id, screen: 'list', hist: ['lists'], gq: {}, goff: {}, gforce: {}, ...say('Đã lưu danh sách nháp') }); },
      toPlan: () => tab('plan'),
    };

    /* gia đình */
    const AV = ['#DDEDE2', '#DBE9F6', '#FDE4CD', '#EAE2F4'];
    v.fam = { name: s.f.famname, mem: s.mem.map((m, i) => ({ n: m.n, e: m.e, o: !!m.o, can: !m.o, i: m.n[0], bg: AV[i % 4], la: 'Xóa ' + m.n + ' khỏi gia đình', ask: () => set({ sheet: 'kick', who: m }) })), pend: s.pend.map((e) => ({ e, del: () => set({ pend: s.pend.filter((x) => x !== e), ...say('Đã hủy lời mời') }) })), lim: 'Trước ' + s.lim + ' ngày', openLim: () => set({ sheet: 'limit' }), openInv: () => set({ sheet: 'invite', ...F({ inv: '' }) }), who: s.who ? s.who.n : '', kick: () => set({ mem: s.mem.filter((m) => m !== s.who), sheet: null, ...say('Đã xóa ' + (s.who ? s.who.n : '')) }), invite: () => check({ inv: mailOk(s.f.inv) ? '' : 'Email chưa đúng, ví dụ ten@gmail.com' }, () => set({ pend: s.pend.concat(s.f.inv), sheet: null, ...say('Đã gửi lời mời') })), dec: () => set({ lim: Math.max(1, s.lim - 1) }), inc: () => set({ lim: Math.min(14, s.lim + 1) }), limq: s.lim + ' ngày', askOut: () => set({ sheet: 'logout' }), out: () => tab('login'), admin: () => go('admin', { adt: 'food' }) };

    /* quản trị */
    const UNIT = [['g', 'Khối lượng', 'Đơn vị gốc'], ['kg', 'Khối lượng', '1 kg = 1000 g'], ['ml', 'Thể tích', 'Đơn vị gốc'], ['lít', 'Thể tích', '1 lít = 1000 ml'], ['quả', 'Đếm', 'Tùy thực phẩm'], ['củ', 'Đếm', 'Tùy thực phẩm'], ['bó', 'Đếm', 'Tùy thực phẩm'], ['hộp', 'Đếm', 'Tùy thực phẩm']];
    const aq = plain(s.f.ads.trim()); const nD = (x) => (x === null ? 'không cất' : x + ' ngày'); const day = (c, l) => (s.days[c] ? s.days[c][l] : CAT[c].s[l]);
    v.ad = {
      tabs: [['food', 'Thực phẩm'], ['cat', 'Loại'], ['unit', 'Đơn vị']].map(([k, n]) => ({ n, on: s.adt === k, bg: s.adt === k ? '#FFFFFF' : 'transparent', w: s.adt === k ? 600 : 500, go: () => set({ adt: k }) })), food: s.adt === 'food', cat: s.adt === 'cat', unit: s.adt === 'unit',
      foods: Object.values(FOOD).filter((x) => !aq || plain(x.n).includes(aq)).map((x) => ({ n: x.n, t: ft(x.id), sub: CAT[x.c].n + ' · ' + x.u, hid: !!s.hid[x.id], open: () => go('adminFood', { ade: { id: x.id, c: x.c, u: x.u, k: x.id === 'hanhtay' ? 150 : 0 }, ...F({ adn: x.n }) }) })),
      cats: Object.keys(CAT).map((c) => ({ n: CAT[c].n, t: fc(c), sub: ['mat', 'da', 'ke'].every((l) => day(c, l) === null) ? 'Không cần hạn' : 'Mát ' + nD(day(c, 'mat')) + ' · Đá ' + nD(day(c, 'da')), hid: !!s.hid['c:' + c], open: () => set({ sheet: 'adCat', err: {}, ...F({ adc: CAT[c].n }), ade: { id: c, mat: day(c, 'mat'), da: day(c, 'da'), ke: day(c, 'ke') } }) })),
      units: UNIT.map(([n, g2, r]) => ({ n, g: g2, r, hid: !!s.hid['u:' + n], open: () => set({ sheet: 'adUnit', err: {}, ade: { id: n, kind: g2 }, ...F({ adn: n, uf: g2 === 'Đếm' ? '' : r === 'Đơn vị gốc' ? '1' : '1000' }) }) })), btn: s.adt === 'food' ? 'Thêm thực phẩm' : s.adt === 'cat' ? 'Thêm loại' : 'Thêm đơn vị',
      add: () => (s.adt === 'food' ? go('adminFood', { ade: { id: null, c: 'rau', u: 'g', k: 0 }, ...F({ adn: '' }) }) : s.adt === 'cat' ? set({ sheet: 'adCat', err: {}, ...F({ adc: '' }), ade: { id: null, mat: 3, da: 30, ke: null } }) : set({ sheet: 'adUnit', err: {}, ade: { id: null, kind: 'Đếm' }, ...F({ adn: '', uf: '' }) })),
    };
    let ad = s.ade || { c: 'rau' }; if (!CAT[ad.c]) ad = { ...ad, c: 'rau' }; const aput = (o) => set({ ade: { ...ad, ...o } });
    v.af = { title: ad.id ? 'Sửa thực phẩm' : 'Thực phẩm mới', has: !!ad.id, cats: Object.keys(CAT).map((c) => ({ n: CAT[c].n, ...chip(ad.c === c), go: () => aput({ c }) })), units: ['g', 'kg', 'ml', 'lít', 'quả', 'củ', 'bó', 'hộp'].map((u) => ({ n: u, ...chip(ad.u === u), go: () => aput({ u, k: ['quả', 'củ', 'bó', 'hộp'].includes(u) ? ad.k || 0 : 0 }) })), conv: ['quả', 'củ', 'bó', 'hộp'].includes(ad.u), one: '1 ' + ad.u + ' bằng khoảng', k: ad.k ? ad.k + ' g' : 'Chưa đặt', dec: () => aput({ k: Math.max(0, (ad.k || 0) - 10) }), inc: () => aput({ k: (ad.k || 0) + 10 }), hid: !!s.hid[ad.id], hl: s.hid[ad.id] ? 'Hiện lại' : 'Ẩn thực phẩm này', hide: () => tab('admin', { hist: ['family'], adt: 'food', hid: { ...s.hid, [ad.id]: !s.hid[ad.id] }, ...say(s.hid[ad.id] ? 'Đã hiện lại' : 'Đã ẩn, món cũ vẫn giữ nguyên') }), save: () => check({ adn: s.f.adn.trim() ? '' : 'Nhập tên thực phẩm' }, () => tab('admin', { hist: ['family'], adt: 'food', ...say('Đã lưu ' + s.f.adn) })) };
    const dayRows = ['mat', 'da', 'ke'].map((l) => ({ n: LOC[l], q: ad[l] == null ? 'Không cất' : ad[l] + ' ngày', dec: () => aput({ [l]: ad[l] == null || ad[l] <= 1 ? null : ad[l] - 1 }), inc: () => aput({ [l]: (ad[l] || 0) + 1 }), li: 'Tăng số ngày ' + LOC[l], ld: 'Giảm số ngày ' + LOC[l] }));
    const cs = (l) => day(ad.c, l), own = ad.own !== undefined;
    Object.assign(v.af, { own, shared: !own, ownl: own ? 'Theo loại' : 'Đặt riêng', rows: dayRows, sum: ['mat', 'da', 'ke'].every((l) => cs(l) === null) ? 'Theo loại ' + CAT[ad.c].n + ': không cần hạn' : 'Theo loại ' + CAT[ad.c].n + ': mát ' + nD(cs('mat')) + ', đá ' + nD(cs('da')) + ', kệ ' + nD(cs('ke')), ownTog: () => { if (own) { const c = { ...ad }; delete c.own; set({ ade: c }); } else aput({ own: 1, mat: cs('mat'), da: cs('da'), ke: cs('ke') }); } });
    v.ac = { title: ad.id && CAT[ad.id] ? CAT[ad.id].n : 'Loại mới', rows: dayRows, has: !!ad.id, hl: s.hid['c:' + ad.id] ? 'Hiện lại' : 'Ẩn loại này', hide: () => set({ sheet: null, hid: { ...s.hid, ['c:' + ad.id]: !s.hid['c:' + ad.id] }, ...say(s.hid['c:' + ad.id] ? 'Đã hiện lại' : 'Đã ẩn, món cũ vẫn giữ nguyên') }), save: () => check({ adc: s.f.adc.trim() ? '' : 'Nhập tên loại' }, () => set({ sheet: null, ...(ad.id ? { days: { ...s.days, [ad.id]: { mat: ad.mat, da: ad.da, ke: ad.ke } } } : {}), ...say('Đã lưu ' + s.f.adc) })) };
    const kd = ad.kind || 'Đếm';
    v.au = { title: ad.id ? 'Sửa đơn vị' : 'Đơn vị mới', has: !!ad.id, kinds: ['Đếm', 'Khối lượng', 'Thể tích'].map((k) => ({ n: k, ...chip(kd === k), go: () => aput({ kind: k }) })), conv: kd !== 'Đếm', count: kd === 'Đếm', flabel: '1 đơn vị bằng bao nhiêu ' + (kd === 'Thể tích' ? 'ml' : 'g'), hl: s.hid['u:' + ad.id] ? 'Hiện lại' : 'Ẩn đơn vị này', hide: () => set({ sheet: null, hid: { ...s.hid, ['u:' + ad.id]: !s.hid['u:' + ad.id] }, ...say(s.hid['u:' + ad.id] ? 'Đã hiện lại' : 'Đã ẩn, món cũ vẫn giữ nguyên') }), save: () => check({ adn: s.f.adn.trim() ? '' : 'Nhập tên đơn vị', uf: kd === 'Đếm' || parseFloat(s.f.uf.replace(',', '.')) > 0 ? '' : 'Hệ số phải lớn hơn 0' }, () => set({ sheet: null, ...say('Đã lưu đơn vị ' + s.f.adn) })) };

    v.toast = s.toast ? { m: s.toast.m, a: s.toast.a, has: !!s.toast.a, fn: s.toast.fn || (() => set({ toast: null })) } : null; v.hasToast = !!s.toast;
    v.tb = ['lists', 'fridge', 'plan', 'recipes', 'family'].includes(s.screen) ? '156px' : '92px';
    return v;
  }
}
