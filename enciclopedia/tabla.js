// Orden por columna y buscador para cada tabla de la Enciclopedia de Datos.
(function () {
    function sinAcentos(t) {
        return t.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
    }

    function preparar(bloque) {
        var tabla = bloque.querySelector('table.tabla-datos');
        if (!tabla) return;
        var cuerpo = tabla.tBodies[0];
        var filas = Array.prototype.slice.call(cuerpo.rows);
        var cabeceras = tabla.tHead.rows[0].cells;
        var buscar = bloque.querySelector('.buscar');
        var contador = bloque.querySelector('.contador');

        function valor(fila, i, tipo) {
            var celda = fila.cells[i];
            var v = celda.getAttribute('data-v');
            if (v === null) v = celda.textContent;
            if (tipo === 'num') {
                var n = parseFloat(v);
                return isNaN(n) ? -Infinity : n;
            }
            return sinAcentos(v.trim());
        }

        function numerar() {
            var n = 0;
            filas.forEach(function (f) {
                if (f.style.display !== 'none') f.cells[0].textContent = ++n;
            });
            contador.textContent = n + ' registros';
        }

        function ordenar(i, th) {
            var tipo = th.getAttribute('data-tipo');
            var asc = th.getAttribute('data-orden') !== 'asc';
            Array.prototype.forEach.call(cabeceras, function (c) { c.removeAttribute('data-orden'); });
            th.setAttribute('data-orden', asc ? 'asc' : 'desc');
            filas.sort(function (a, b) {
                var x = valor(a, i, tipo), y = valor(b, i, tipo);
                var r = tipo === 'num' ? x - y : x.localeCompare(y, 'es');
                return asc ? r : -r;
            });
            filas.forEach(function (f) { cuerpo.appendChild(f); });
            numerar();
        }

        Array.prototype.forEach.call(cabeceras, function (th, i) {
            if (!th.hasAttribute('data-tipo')) return;
            th.addEventListener('click', function () { ordenar(i, th); });
            th.addEventListener('keydown', function (e) {
                if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); ordenar(i, th); }
            });
        });

        buscar.addEventListener('input', function () {
            var q = sinAcentos(buscar.value.trim());
            filas.forEach(function (f) {
                f.style.display = !q || sinAcentos(f.textContent).indexOf(q) !== -1 ? '' : 'none';
            });
            numerar();
        });
    }

    Array.prototype.forEach.call(document.querySelectorAll('.bloque'), preparar);
})();
