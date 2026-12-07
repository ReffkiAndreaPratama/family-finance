/* Keuangan Keluarga */
(function () {
  'use strict';

  const state = { month: '', entries: [], summary: null };

  const $ = (sel) => document.querySelector(sel);
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  }[c]));

  const rupiah = (n) => 'Rp ' + Math.round(Number(n) || 0).toLocaleString('id-ID');

  let toastTimer = null;
  function toast(message, isError) {
    const el = $('#toast');
    el.textContent = message;
    el.classList.toggle('error', !!isError);
    el.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove('show'), 2400);
  }

  async function api(url, opts) {
    const res = await fetch(url, opts);
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(data.message || 'HTTP ' + res.status);
    return data;
  }

  function renderSummary() {
    const s = state.summary;
    if (!s) { $('#summary').innerHTML = ''; return; }
    $('#summary').innerHTML = `
      <div class="sum-card in">
        <div class="label">Pemasukan</div>
        <div class="value">${rupiah(s.income)}</div>
      </div>
      <div class="sum-card out">
        <div class="label">Pengeluaran</div>
        <div class="value">${rupiah(s.expense)}</div>
      </div>
      <div class="sum-card balance ${s.balance < 0 ? 'neg' : ''}">
        <div class="label">Saldo</div>
        <div class="value">${rupiah(s.balance)}</div>
      </div>
      ${s.categories && s.categories.length ? `<div class="sum-card cats">
        <div class="label">Per kategori</div>
        ${s.categories.slice(0, 5).map((c) => {
          const max = s.categories[0].total || 1;
          return `<div class="cat-row"><span>${esc(c.category)}</span><span class="cat-bar"><i style="width:${Math.round(c.total / max * 100)}%"></i></span><span class="cat-val">${rupiah(c.total)}</span></div>`;
        }).join('')}
      </div>` : ''}`;
  }

  function renderEntries() {
    const target = $('#entries');
    if (!state.entries.length) {
      target.innerHTML = '<p class="empty">Belum ada transaksi di periode ini.</p>';
      return;
    }
    target.innerHTML = state.entries.map((e) => `
      <div class="entry-row">
        <span class="entry-type ${e.type === 'in' ? 'in' : 'out'}">${e.type === 'in' ? 'MASUK' : 'KELUAR'}</span>
        <span class="entry-main">
          <div class="entry-note">${esc(e.note || e.category || '-')}</div>
          <div class="entry-sub">${esc(e.date)} · ${esc(e.category || 'Lainnya')}</div>
        </span>
        <span class="entry-amount ${e.type === 'in' ? 'in' : 'out'}">${e.type === 'in' ? '+' : '−'} ${rupiah(e.amount)}</span>
        <button class="mini-del" data-del="${esc(e.id)}" aria-label="Hapus">✕</button>
      </div>`).join('');

    target.querySelectorAll('[data-del]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        if (!confirm('Hapus transaksi ini?')) return;
        try {
          await api('/api/entries?id=' + encodeURIComponent(btn.dataset.del), { method: 'DELETE' });
          toast('Transaksi dihapus');
          load();
        } catch (err) {
          toast('Gagal: ' + err.message, true);
        }
      });
    });
  }

  async function load() {
    const monthQuery = state.month ? '?month=' + encodeURIComponent(state.month) : '';
    try {
      const [entries, summary] = await Promise.all([
        api('/api/entries' + monthQuery),
        api('/api/summary' + monthQuery),
      ]);
      state.entries = entries.entries || [];
      state.summary = summary;
      renderSummary();
      renderEntries();
    } catch (err) {
      $('#entries').innerHTML = '<p class="empty">Gagal memuat.</p>';
    }
  }

  $('#addBtn').addEventListener('click', async () => {
    const payload = {
      type: $('#typeInput').value,
      amount: Number($('#amountInput').value || 0),
      category: $('#categoryInput').value.trim(),
      note: $('#noteInput').value.trim(),
      date: $('#dateInput').value || new Date().toISOString().slice(0, 10),
    };
    if (!payload.amount || payload.amount <= 0) { toast('Isi nominal dulu', true); return; }
    try {
      await api('/api/entries', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      ['#amountInput', '#categoryInput', '#noteInput'].forEach((s) => { $(s).value = ''; });
      toast('Transaksi tersimpan');
      load();
    } catch (err) {
      toast('Gagal: ' + err.message, true);
    }
  });

  $('#monthInput').addEventListener('change', (e) => {
    state.month = e.target.value;
    load();
  });
  $('#allMonthsBtn').addEventListener('click', () => {
    state.month = '';
    $('#monthInput').value = '';
    load();
  });
  $('#refreshBtn').addEventListener('click', load);

  function tickClock() {
    const now = new Date();
    $('#clock').textContent = String(now.getHours()).padStart(2, '0') + ':' + String(now.getMinutes()).padStart(2, '0');
  }

  // init
  const now = new Date();
  state.month = now.getFullYear() + '-' + String(now.getMonth() + 1).padStart(2, '0');
  $('#monthInput').value = state.month;
  $('#dateInput').value = now.toISOString().slice(0, 10);
  tickClock();
  setInterval(tickClock, 15000);
  load();
})();
