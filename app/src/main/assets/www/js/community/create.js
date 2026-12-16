/* New post or story: pick a photo or write on a colour, preview it, share it. */
page('create', { tab: 'community', group: 'com', bar: true, render: () => renderCreate() });

const newPost = { kind: 'post', file: null, url: '', mood: null, bg: 0, busy: false };
function renderCreate() {
  const ready = com.st === 'ready', canW = ready && !com.ro, ok = canW && joined();
  $('#crGate').hidden = ok || !(ready || com.st === 'signin') || com.ro;
  $('#crForm').hidden = !ok;
  if (!ok) return;
  const story = newPost.kind === 'story', pic = !!newPost.url;
  $$('#crKind [data-k]').forEach(b => b.setAttribute('aria-pressed', b.dataset.k === newPost.kind));
  const pv = $('#crPrev');
  pv.classList.toggle('story', story);
  pv.classList.toggle('pic', pic);
  pv.style.background = pic ? '' : story ? PG[newPost.bg] : 'linear-gradient(140deg,#1846d1,#5fb8ff)';
  $('#crImg').hidden = !pic;
  if (pic && $('#crImg').getAttribute('src') !== newPost.url) $('#crImg').src = newPost.url;
  crText();
  $('#crPick').hidden = !com.assets;
  $('#crPhotoOff').hidden = !!com.assets;
  $('#crNoPic').hidden = !pic;
  $('#crText').maxLength = story ? C.LIM.story : C.LIM.post;
  $('#crText').placeholder = t(story ? 'c.storyText' : 'c.caption');
  $('#crMoods').hidden = story;
  if (!$('#crMoods').contains(document.activeElement)) $('#crMoods').innerHTML = C.MOODS.map(m => `<button class="chip" type="button" data-mood="${m}" aria-pressed="${newPost.mood === m}">${esc(t('mood.' + m))}</button>`).join('');
  $('#crBgs').hidden = !story || pic;
  $('#crBgs').innerHTML = PG.map((g, i) => `<button type="button" data-bg="${i}" aria-pressed="${newPost.bg === i}" style="background:${g}" aria-label="${i + 1}"></button>`).join('');
  $('#crGo').disabled = newPost.busy;
  $('#crGo').textContent = t(newPost.busy ? 'c.uploading' : 'c.share');
}
function crText() {
  const v = $('#crText').value;
  $('#crPrevT').textContent = v;
  $('#crPrev').style.setProperty('--fs', fsOf(v));
}
function crReset() {
  if (newPost.url) URL.revokeObjectURL(newPost.url);
  Object.assign(newPost, { file: null, url: '', mood: null, busy: false });
  $('#crText').value = ''; $('#crFile').value = '';
}
async function crSubmit(e) {
  e.preventDefault();
  if (newPost.busy || needJoin()) return;
  const story = newPost.kind === 'story';
  const text = cleanText($('#crText').value, story ? C.LIM.story : C.LIM.post);
  if (!text && !newPost.file) { $('#crText').focus(); return; }
  if (!story && Date.now() - com.lastPost < 20000) { toast(t('com.wait')); return; }
  newPost.busy = true; renderCreate();
  let img = null;
  if (newPost.file) {
    try { img = await uploadPic(newPost.file, story ? 1280 : 1080); } catch (err) { newPost.busy = false; renderCreate(); toast(t('c.photoErr')); return; }
  }
  const at = Date.now(), s = state.profile ? stats() : null;
  const ok = await writeMine(d => {
    if (story) {
      d.stories = d.stories.filter(x => at - x.at < C.STORY_MS);
      d.stories.push({ id: C.uid(), at, text, img, bg: newPost.bg });
    } else d.posts.unshift({ id: C.uid(), at, text, img, mood: newPost.mood, day: s && s.started ? s.d + 1 : null });
    d.last = at;
    return d;
  });
  newPost.busy = false;
  if (!ok) { if (img) dropPic(img); renderCreate(); return; }
  if (!story) com.lastPost = at;
  crReset();
  toast(t('com.posted'));
  go('community');
}

onInit(() => {
  $('#crKind').addEventListener('click', e => { const b = e.target.closest('[data-k]'); if (b) { newPost.kind = b.dataset.k; renderCreate(); } });
  $('#crText').addEventListener('input', crText);
  $('#crFile').addEventListener('change', e => {
    const f = e.target.files && e.target.files[0];
    if (!f) return;
    if (!/^image\//.test(f.type)) { toast(t('c.photoErr')); return; }
    if (newPost.url) URL.revokeObjectURL(newPost.url);
    newPost.file = f; newPost.url = URL.createObjectURL(f);
    renderCreate();
  });
  $('#crNoPic').addEventListener('click', () => { if (newPost.url) URL.revokeObjectURL(newPost.url); newPost.file = null; newPost.url = ''; $('#crFile').value = ''; renderCreate(); });
  $('#crMoods').addEventListener('click', e => {
    const b = e.target.closest('[data-mood]');
    if (!b) return;
    newPost.mood = newPost.mood === b.dataset.mood ? null : b.dataset.mood;
    $$('#crMoods [data-mood]').forEach(x => x.setAttribute('aria-pressed', x.dataset.mood === newPost.mood));
  });
  $('#crBgs').addEventListener('click', e => { const b = e.target.closest('[data-bg]'); if (b) { newPost.bg = +b.dataset.bg; renderCreate(); } });
  $('#crForm').addEventListener('submit', crSubmit);
});
