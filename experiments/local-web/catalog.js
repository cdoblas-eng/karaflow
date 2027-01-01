// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

'use strict';

const DEFAULT_PAGE_SIZE = 20;
const PAGE_SIZE_KEY = 'karaflow-catalog-page-size';

class CatalogSearch {
  constructor(request, onChange) {
    this.request = request;
    this.onChange = onChange;
    this.panel = document.getElementById('catalog-search');
    this.input = document.getElementById('song-query');
    this.summary = document.getElementById('catalog-summary');
    this.language = document.getElementById('filter-language');
    this.genre = document.getElementById('filter-genre');
    this.decade = document.getElementById('filter-decade');
    this.format = document.getElementById('filter-format');
    this.pageSizeSelect = document.getElementById('catalog-page-size');
    this.pageIndicator = document.getElementById('catalog-page-indicator');
    this.facetsKey = '';
    for (const select of [this.language, this.genre, this.decade, this.format]) {
      if (select) select.addEventListener('change', () => this.load(0));
    }
    this.pageSize = this.initialPageSize();
    if (this.pageSizeSelect) {
      this.pageSizeSelect.addEventListener('change', () => {
        const selected = Number(this.pageSizeSelect.value);
        if (!Number.isInteger(selected) || selected < 1) return;
        this.pageSize = selected;
        try {
          sessionStorage.setItem(PAGE_SIZE_KEY, String(selected));
        } catch {}
        this.load(0);
      });
    }
    this.previous = document.getElementById('catalog-previous');
    this.next = document.getElementById('catalog-next');
    this.pages = document.getElementById('guest-catalog-pages');
    this.results = [];
    this.offset = 0;
    this.key = '';
    this.serial = 0;
    this.timer = null;
    this.controller = null;
    this.failed = false;
    this.retryAfter = 0;
    this.input.addEventListener('input', () => this.load(0, 180));
    this.previous.addEventListener('click', () => this.goToOffset(Math.max(0, this.offset - this.pageSize)));
    this.next.addEventListener('click', () => this.goToOffset(this.offset + this.pageSize));
  }

  initialPageSize() {
    if (!this.pageSizeSelect) return DEFAULT_PAGE_SIZE;
    try {
      const saved = sessionStorage.getItem(PAGE_SIZE_KEY);
      if (saved && [...this.pageSizeSelect.options].some(option => option.value === saved)) {
        this.pageSizeSelect.value = saved;
      }
    } catch {}
    const selected = Number(this.pageSizeSelect.value);
    return Number.isInteger(selected) && selected >= 1 ? selected : DEFAULT_PAGE_SIZE;
  }

  goToOffset(offset) {
    this.load(offset);
    if (this.panel && this.panel.getBoundingClientRect().top < 0) {
      this.panel.scrollIntoView({block: 'start'});
    }
  }

  update(state) {
    const key = state?.catalogRevision ? state.instance + ':' + state.catalogRevision : '';
    if (key === this.key) {
      if (key && this.failed && !this.controller && !this.timer && Date.now() >= this.retryAfter) {
        this.load(this.offset);
      }
      return;
    }
    this.key = key;
    this.facetsKey = '';
    this.failed = false;
    this.retryAfter = 0;
    this.panel.hidden = !key;
    if (key) this.load(0);
    else {
      this.serial += 1;
      clearTimeout(this.timer);
      this.timer = null;
      this.controller?.abort();
      this.controller = null;
      this.results = [];
      this.summary.textContent = '';
      if (this.pageIndicator) this.pageIndicator.textContent = '';
      if (this.pages) this.pages.hidden = true;
    }
  }

  setFacets(facets) {
    const key = JSON.stringify(facets);
    if (key === this.facetsKey) return false;
    this.facetsKey = key;
    let reset = false;
    for (const [select, choices, placeholder] of [
      [this.language, facets.language ?? [], 'Todos los idiomas'],
      [this.genre, facets.genre ?? [], 'Todos los géneros'],
      [this.decade, facets.decade ?? [], 'Todas las décadas'],
      [this.format, facets.format ?? [], 'Todos los formatos'],
    ]) {
      if (!select) continue;
      const current = select.value;
      select.replaceChildren(new Option(placeholder, ''));
      for (const choice of choices) {
        select.add(new Option(`${choice.label} (${choice.count})`, choice.value));
      }
      select.value = choices.some(choice => choice.value === current) ? current : '';
      reset ||= select.value !== current;
    }
    return reset;
  }

  load(offset, delay = 0) {
    if (!this.key) return;
    clearTimeout(this.timer);
    this.timer = null;
    this.controller?.abort();
    this.controller = null;
    const serial = ++this.serial;
    this.offset = offset;
    this.failed = false;
    this.results = [];
    this.previous.disabled = this.next.disabled = true;
    this.summary.textContent = 'Buscando canciones…';
    if (this.pageIndicator) this.pageIndicator.textContent = '';
    this.onChange();
    this.timer = setTimeout(async () => {
      this.timer = null;
      const controller = new AbortController();
      this.controller = controller;
      const timeout = setTimeout(() => controller.abort(), 6000);
      try {
        const query = new URLSearchParams({
          q: this.input.value.trim(),
          offset: String(offset),
          pageSize: String(this.pageSize),
        });
        if (this.language?.value) query.set('language', this.language.value);
        if (this.genre?.value) query.set('genre', this.genre.value);
        if (this.decade?.value) query.set('decade', this.decade.value);
        if (this.format?.value) query.set('format', this.format.value);
        const response = await this.request('/api/catalog?' + query, controller.signal);
        if (!response.ok) throw new Error('Búsqueda no disponible');
        const page = await response.json();
        if (serial !== this.serial) return;
        if (page.instance + ':' + page.catalogRevision !== this.key) {
          this.summary.textContent = 'El catálogo cambió. Actualizando…';
          return;
        }
        if (this.setFacets(page.facets ?? {language: [], genre: [], decade: [], format: []})) {
          this.load(0);
          return;
        }
        if (page.total > 0 && page.songs.length === 0 && offset > 0) {
          this.load(0);
          return;
        }
        this.results = page.songs;
        this.pageSize = page.pageSize;
        if (this.pageSizeSelect
            && [...this.pageSizeSelect.options].some(option => option.value === String(this.pageSize))) {
          this.pageSizeSelect.value = String(this.pageSize);
        }
        const totalPages = page.total ? Math.ceil(page.total / this.pageSize) : 0;
        const currentPage = totalPages ? Math.floor(offset / this.pageSize) + 1 : 0;
        if (this.pages) this.pages.hidden = page.total <= this.pageSize;
        if (this.pageIndicator) {
          this.pageIndicator.textContent = totalPages > 1 ? `Página ${currentPage} de ${totalPages}` : '';
        }
        this.previous.disabled = offset === 0;
        this.next.disabled = offset + page.songs.length >= page.total;
        this.summary.textContent = page.total
          ? `${offset + 1}–${offset + page.songs.length} de ${page.total} canciones`
          : 'No hay canciones que coincidan.';
      } catch {
        if (serial !== this.serial) return;
        this.failed = true;
        this.retryAfter = Date.now() + 2000;
        this.summary.textContent = 'No se pudo consultar el catálogo. Vuelve a buscar.';
      } finally {
        clearTimeout(timeout);
        if (this.controller === controller) this.controller = null;
      }
      this.onChange();
    }, delay);
  }
}

function renderCountdown(element, autoplay) {
  const seconds = autoplay?.seconds;
  const title = autoplay?.next?.title;
  element.hidden = !title || seconds == null;
  element.textContent = element.hidden ? '' : seconds > 0
    ? `A continuación · ${title} en ${seconds} s`
    : `Preparando ${title}…`;
}
