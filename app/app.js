'use strict';
(() => {
  // Direcciones relativas: la app funciona igual en GitHub Pages o en una copia local.
  const INDICE = new URL('../posts/indice.json', location.href);
  const DATOS = new URL('../enciclopedia/', location.href);
  const JUEGOS = new URL('../../juegos/', location.href);
  const BLOG = 'https://elelefanteeconomico.blogspot.com/';
  const TANDA = 30;

  const vista = document.getElementById('vista');
  const q = document.getElementById('q');
  const est = { tema: '', anio: '', guardados: false, ver: TANDA };
  let art = [], orden = [], error = false, instalador = null;
  const tarjetas = {};

  const esc = s => String(s).replace(/[&<>"']/g, c => '&#' + c.charCodeAt(0) + ';');
  const plano = s => s.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();
  const fecha = d => new Date(d + 'T12:00:00').toLocaleDateString('es', { day: 'numeric', month: 'short', year: 'numeric' });

  // Los guardados quedan solo en este dispositivo.
  let guardados = new Set();
  try { guardados = new Set(JSON.parse(localStorage.getItem('eee-guardados') || '[]')); } catch (e) {}
  const persistir = () => { try { localStorage.setItem('eee-guardados', JSON.stringify([...guardados])); } catch (e) {} };

  const item = a => `<li><a href="${esc(a.u)}" target="_blank" rel="noopener"><b>${esc(a.t)}</b>
    <span class="meta">${fecha(a.d)} · ${esc(a.g[0])}${a.h ? ` · <span class="sello">${[a.i && 'Interactivo', a.x && 'Excel'].filter(Boolean).join(' y ') || 'Simulador'}</span>` : ''}</span>
    <span class="r">${esc(a.r)}</span></a>
    <button class="guardar" type="button" data-u="${esc(a.u)}" aria-pressed="${guardados.has(a.u)}" aria-label="Guardar: ${esc(a.t)}"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 4h12v16l-6-4.500L6 20z"/></svg></button></li>`;
  const lista = (as, dos) => `<ul class="lista${dos ? ' dos' : ''}">${as.map(item).join('')}</ul>`;

  function buscar() {
    const ps = plano(q.value).split(/\s+/).filter(Boolean);
    const r = art.filter(a => (!est.tema || a.g.includes(est.tema)) && (!est.anio || a.d.startsWith(est.anio)) &&
      (!est.guardados || guardados.has(a.u)) && ps.every(p => a.b.includes(p)));
    // Primero los que tienen todas las palabras en el título.
    if (!ps.length) return r;
    const enTitulo = a => ps.every(p => a.bt.includes(p));
    return [...r.filter(enTitulo), ...r.filter(a => !enTitulo(a))];
  }

  const sinDatos = () => `<p class="aviso">${error
    ? `No se pudieron cargar los artículos. Revisá la conexión y <a href="">volvé a intentar</a>, o entrá al <a href="${BLOG}" target="_blank" rel="noopener">blog</a>.`
    : 'Cargando los artículos…'}</p>`;

  let sorteo = null;
  function destacado() {
    const hoy = new Date(), dia = Math.floor(Date.UTC(hoy.getFullYear(), hoy.getMonth(), hoy.getDate()) / 864e5);
    const pool = art.filter(a => a.r.length > 90 && !/visitas|vistas/i.test(a.t));
    // 7919 es primo: recorre el archivo salteado y sin repetir hasta agotarlo.
    const a = sorteo || pool[(dia * 7919) % pool.length];
    return `<section class="hoy"><p class="meta">${sorteo ? 'Al azar, del archivo' : 'El artículo de hoy'} · ${fecha(a.d)}</p>
      <h2><a href="${esc(a.u)}" target="_blank" rel="noopener">${esc(a.t)}</a></h2><p>${esc(a.r)}</p>
      <div class="acciones"><a class="boton p" href="${esc(a.u)}" target="_blank" rel="noopener">Leer en el blog</a>
      <button class="boton" type="button" data-azar>Otro al azar</button></div></section>`;
  }

  const instalada = () => matchMedia('(display-mode: standalone)').matches || navigator.standalone;
  function instalar() {
    if (instalada()) return '';
    const ios = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    const pasos = ios
      ? '<p>Abrila en Safari, tocá <b>Compartir</b> y elegí <b>Agregar a inicio</b>.</p>'
      : '<p>Abrí el menú del navegador y elegí <b>Instalar app</b> o <b>Agregar a pantalla de inicio</b>.</p>';
    return `<section class="instalar"><h2>Llevate el Elefante en el teléfono</h2>${instalador
      ? '<p>Se instala en un toque, es gratis y no pide registro.</p><button class="boton p" type="button" data-instalar>Instalar la app</button>' : pasos}</section>`;
  }

  const vistas = {
    inicio() {
      if (!art.length) return sinDatos() + instalar();
      return `<h1 class="sr">Inicio</h1><div id="destacado">${destacado()}</div>
        <div class="fila"><h2>Lo último</h2><a href="#articulos">Ver los ${art.length} artículos</a></div>
        ${lista(art.slice(0, 6), true)}${instalar()}
        <p class="pie">Los artículos se abren en el <a href="${BLOG}" target="_blank" rel="noopener">blog de El Elefante Económico</a>, de Maxi Mozetic.</p>`;
    },
    articulos() {
      if (!art.length) return sinDatos();
      const anios = [...new Set(art.map(a => a.d.slice(0, 4)))];
      const chip = (t, txt, on) => `<button type="button" data-tema="${esc(t)}" aria-pressed="${on}">${esc(txt)}</button>`;
      return `<h1>Artículos</h1><div class="chips" role="group" aria-label="Temas">
        <button type="button" data-guardados aria-pressed="${est.guardados}">Guardados</button>
        ${chip('', 'Todos los temas', !est.tema)}${orden.map(t => chip(t, t, est.tema === t)).join('')}</div>
        <div class="filtros"><span id="cuenta" role="status"></span><label><span class="sr">Año</span><select id="anio"><option value="">Todos los años</option>
        ${anios.map(y => `<option${y === est.anio ? ' selected' : ''}>${y}</option>`).join('')}</select></label></div><div id="res"></div>`;
    },
    simuladores() {
      if (!art.length) return sinDatos();
      const s = art.filter(a => a.h);
      return `<h1>Simuladores y Excels</h1><p class="bajada">${s.length} artículos para mover los números vos mismo: finanzas, economía, estadística y teoría de juegos.</p>${lista(s, true)}`;
    },
    juegos: () => seccion('juegos', 'Juegos', 'Para jugar con números, lógica y cultura general. Gratis y sin registro.', JUEGOS),
    datos: () => seccion('datos', 'Enciclopedia de Datos', 'Cifras del mundo ordenadas por tema, con la fuente y el año de cada dato.', DATOS),
  };

  // Juegos y Datos se leen de las portadas que ya existen: lo que se agregue
  // allá como tarjeta aparece acá sin tocar la app.
  function seccion(k, titulo, bajada, url) {
    const ts = tarjetas[k];
    if (!ts) leerTarjetas(k, url);
    const cuerpo = !ts ? '<p class="aviso">Cargando…</p>' : !ts.length
      ? `<p class="aviso">No se pudo cargar esta sección. <a href="${url}" target="_blank" rel="noopener">Abrila en la web</a>.</p>`
      : `<div class="rejilla">${ts.map(t => `<a class="tarjeta" href="${esc(t.u)}" target="_blank" rel="noopener"><i aria-hidden="true">${esc(t.i)}</i><b>${esc(t.t)}</b><span>${esc(t.d)}</span></a>`).join('')}</div>`;
    return `<h1>${titulo}</h1><p class="bajada">${bajada}</p>${cuerpo}`;
  }
  async function leerTarjetas(k, url) {
    let ts = [];
    try {
      const r = await fetch(url);
      if (!r.ok) throw new Error(r.status);
      const doc = new DOMParser().parseFromString(await r.text(), 'text/html');
      const tx = (n, s) => (n.querySelector(s)?.textContent || '').replace(/\s+/g, ' ').trim();
      ts = [...doc.querySelectorAll('a.tarjeta[href]')].map(n => ({ u: new URL(n.getAttribute('href'), url).href, i: tx(n, '.icono'), t: tx(n, '.titulo'), d: tx(n, '.descripcion') }));
    } catch (e) {}
    tarjetas[k] = ts;
    if (actual() === k) pintar();
    if (!ts.length) delete tarjetas[k];
  }

  function resultados() {
    const r = buscar(), caja = document.getElementById('res');
    if (!caja) return;
    document.getElementById('cuenta').textContent = r.length === 1 ? '1 artículo' : `${r.length} artículos`;
    caja.innerHTML = r.length ? lista(r.slice(0, est.ver), true) + (r.length > est.ver ? '<button class="boton mas" type="button" data-mas>Ver más</button>' : '')
      : est.guardados && !guardados.size ? '<p class="aviso">Todavía no guardaste artículos. Tocá el señalador al lado de un título y lo vas a encontrar acá.</p>'
      : '<p class="aviso">No hay artículos con esa búsqueda. Probá con otra palabra o sacá los filtros. <button class="boton" type="button" data-limpiar>Sacar filtros</button></p>';
  }

  const actual = () => { const h = location.hash.slice(1); return Object.hasOwn(vistas, h) ? h : 'inicio'; };
  function pintar() {
    const v = actual();
    vista.innerHTML = vistas[v]();
    if (v === 'articulos') resultados();
    document.querySelectorAll('.tabs a').forEach(a => a.hash === '#' + v ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'));
  }

  addEventListener('hashchange', () => {
    if (actual() !== 'articulos' && q.value) q.value = '';
    est.ver = TANDA; pintar(); vista.scrollTop = 0; scrollTo(0, 0);
    if (document.activeElement !== q) vista.focus({ preventScroll: true });
  });
  q.addEventListener('input', () => {
    est.ver = TANDA;
    if (actual() !== 'articulos') { if (q.value.trim()) { est.tema = est.anio = ''; est.guardados = false; location.hash = 'articulos'; } }
    else resultados();
  });
  document.querySelector('.buscar').addEventListener('submit', e => { e.preventDefault(); if (actual() !== 'articulos') location.hash = 'articulos'; q.blur(); });
  vista.addEventListener('change', e => { if (e.target.id === 'anio') { est.anio = e.target.value; est.ver = TANDA; resultados(); } });
  vista.addEventListener('click', async e => {
    const b = e.target.closest('button');
    if (!b) return;
    const d = b.dataset;
    if (d.u) {
      guardados.has(d.u) ? guardados.delete(d.u) : guardados.add(d.u);
      persistir(); b.setAttribute('aria-pressed', guardados.has(d.u));
    } else if ('tema' in d || 'guardados' in d) {
      if ('tema' in d) est.tema = d.tema; else est.guardados = !est.guardados;
      est.ver = TANDA;
      vista.querySelectorAll('[data-tema]').forEach(x => x.setAttribute('aria-pressed', x.dataset.tema === est.tema));
      vista.querySelector('[data-guardados]').setAttribute('aria-pressed', est.guardados);
      resultados();
    } else if ('mas' in d) { est.ver += TANDA; resultados(); }
    else if ('limpiar' in d) { q.value = est.tema = est.anio = ''; est.guardados = false; pintar(); }
    else if ('azar' in d) {
      const pool = art.filter(a => a.r.length > 90 && a !== sorteo);
      sorteo = pool[Math.floor(Math.random() * pool.length)];
      document.getElementById('destacado').innerHTML = destacado();
      document.querySelector('[data-azar]').focus();
    } else if ('instalar' in d && instalador) { instalador.prompt(); await instalador.userChoice; instalador = null; pintar(); }
  });
  addEventListener('beforeinstallprompt', e => { e.preventDefault(); instalador = e; if (actual() === 'inicio') pintar(); });
  addEventListener('appinstalled', () => { instalador = null; if (actual() === 'inicio') pintar(); });

  pintar();
  fetch(INDICE).then(r => { if (!r.ok) throw new Error(r.status); return r.json(); }).then(j => {
    art = j.articulos;
    art.forEach(a => { a.bt = plano(a.t); a.b = plano([a.t, a.r, ...a.g, ...a.k].join(' ')); });
    orden = j.orden.filter(t => art.some(a => a.g.includes(t)));
  }).catch(() => { error = true; }).finally(pintar);

  if ('serviceWorker' in navigator) navigator.serviceWorker.register('sw.js').catch(() => {});
})();
