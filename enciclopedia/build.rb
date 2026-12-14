# Genera las páginas estáticas de la Enciclopedia de Datos a partir de los CSV de data/.
# Uso: ruby enciclopedia/build.rb   (desde la raíz del repo o desde enciclopedia/)
#
# Para sumar una sección nueva:
#   1. Crear data/<seccion>.csv con, como mínimo, las columnas anio, fuente y url.
#   2. Agregar la sección en SECCIONES (más abajo) con sus columnas.
#   3. Hacer push: el workflow "Enciclopedia" regenera las páginas solo.

require 'csv'
require 'erb'
require 'json'
require 'date'

DIR  = __dir__
BASE = 'https://elefante-economico.github.io/elefante-economico/enciclopedia/'
BLOG = 'https://elelefanteeconomico.blogspot.com'

def h(s) = ERB::Util.html_escape(s.to_s)

def miles(n)
  entero, dec = n.to_s.split('.')
  entero = entero.reverse.scan(/\d{1,3}/).join('.').reverse
  dec ? "#{entero},#{dec}" : entero
end

def leer(nombre)
  CSV.read(File.join(DIR, 'data', "#{nombre}.csv"), headers: true, encoding: 'UTF-8').map(&:to_h)
end

PAISES = leer('paises')
POB    = PAISES.to_h { |p| [p['iso3'], p['poblacion'].to_i] }
POB_MUNDO = 8_215_424_893 # Banco Mundial, WDI, 2025 (código WLD)

# Cada columna: clave del CSV (o :calculada), etiqueta, tipo (:texto, :numero, :fuente, :nota)
SECCIONES = [
  {
    slug: 'estadios', icono: '🏟️', titulo: 'Estadios',
    descripcion: 'Los estadios más grandes y conocidos del mundo, con su capacidad de espectadores.',
    intro: 'Capacidad actual de los estadios más grandes o emblemáticos del mundo. La capacidad es la ' \
           'cifra oficial o la más reciente publicada; no es el récord de asistencia, que figura en las notas ' \
           'cuando se conoce. La columna de equivalencia compara cada estadio con la población de su país.',
    orden: ['capacidad', :desc],
    filas: -> {
      leer('estadios').map do |r|
        pob = POB[r['iso3']]
        r.merge('hab_por_lugar' => pob ? (pob.to_f / r['capacidad'].to_i).round : nil)
      end
    },
    columnas: [
      ['estadio', 'Estadio', :texto],
      ['ciudad', 'Ciudad', :texto],
      ['pais', 'País', :texto],
      ['deporte', 'Deporte principal', :texto],
      ['capacidad', 'Capacidad (espectadores)', :numero],
      ['hab_por_lugar', 'Habitantes del país por lugar', :numero],
      ['fuente', 'Fuente', :fuente],
      ['anio', 'Año', :texto],
      ['nota', 'Notas', :nota]
    ],
    pie: '“Habitantes del país por lugar” = población del país (Banco Mundial, 2025) ÷ capacidad del estadio. ' \
         'Ejemplo: si da 100, hace falta 1 de cada 100 habitantes del país para llenarlo.'
  },
  {
    slug: 'paises', icono: '🌍', titulo: 'Países',
    descripcion: 'Habitantes por país y territorio, con su peso en la población mundial.',
    intro: 'Población total de cada país o territorio según el Banco Mundial (indicador SP.POP.TOTL, ' \
           'World Development Indicators). Incluye territorios que el Banco Mundial publica por separado, ' \
           'como Puerto Rico o Hong Kong.',
    orden: ['poblacion', :desc],
    filas: -> {
      PAISES.map { |r| r.merge('pct_mundo' => (r['poblacion'].to_f * 100 / POB_MUNDO).round(4)) }
    },
    columnas: [
      ['pais', 'País o territorio', :texto],
      ['continente', 'Continente', :texto],
      ['poblacion', 'Habitantes', :numero],
      ['pct_mundo', '% de la población mundial', :numero],
      ['fuente', 'Fuente', :fuente],
      ['anio', 'Año', :texto]
    ],
    pie: "Población mundial de referencia: #{miles(POB_MUNDO)} habitantes (Banco Mundial, 2025)."
  }
].freeze

PROXIMAMENTE = [
  ['⛪', 'Iglesias', 'Las iglesias y catedrales más grandes del mundo, y cuántas hay en cada ciudad.'],
  ['🤝', 'Clubes y socios', 'Cantidad de socios de los principales clubes deportivos.'],
  ['⚽', 'Estadísticas deportivas', 'Goleadores, récords y resultados históricos, comparados entre épocas.']
].freeze

HOY = Date.today.strftime('%d/%m/%Y')

def cabecera(titulo, descripcion, canonical, extra = '')
  <<~HTML
    <!DOCTYPE html>
    <html lang="es">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>#{h titulo}</title>
      <meta name="description" content="#{h descripcion}">
      <meta name="author" content="Maxi Mozetic">
      <link rel="canonical" href="#{canonical}">
      <link rel="stylesheet" href="estilo.css">
    #{extra}</head>
    <body>
  HTML
end

def pie_pagina
  <<~HTML
    <footer>
      <p>🐘 <a href="#{BLOG}">El Elefante Económico</a> · <a href="./">Enciclopedia de Datos</a> ·
      Actualizado el #{HOY}</p>
    </footer>
    </body>
    </html>
  HTML
end

def celda(fila, clave, tipo)
  v = fila[clave]
  case tipo
  when :numero
    return '<td class="num" data-v="">–</td>' if v.nil? || v.to_s.empty?
    %(<td class="num" data-v="#{h v}">#{h miles(v)}</td>)
  when :fuente
    %(<td data-v="#{h v}"><a href="#{h fila['url']}" rel="noopener" target="_blank">#{h v}</a></td>)
  when :nota
    %(<td class="nota">#{h v}</td>)
  else
    %(<td>#{h v}</td>)
  end
end

def pagina_seccion(s)
  filas = s[:filas].call
  clave, sentido = s[:orden]
  filas = filas.sort_by { |f| f[clave].to_f }
  filas.reverse! if sentido == :desc

  url = "#{BASE}#{s[:slug]}.html"
  jsonld = {
    '@context' => 'https://schema.org', '@type' => 'Dataset',
    'name' => "#{s[:titulo]} · Enciclopedia de Datos de El Elefante Económico",
    'description' => s[:descripcion], 'url' => url, 'inLanguage' => 'es',
    'creator' => { '@type' => 'Person', 'name' => 'Maxi Mozetic' },
    'dateModified' => Date.today.iso8601,
    'isBasedOn' => filas.map { |f| f['url'] }.uniq,
    'distribution' => [{ '@type' => 'DataDownload', 'encodingFormat' => 'text/csv',
                         'contentUrl' => "#{BASE}data/#{s[:slug]}.csv" }]
  }
  extra = %(  <script type="application/ld+json">#{JSON.generate(jsonld)}</script>\n)

  out = cabecera("#{s[:titulo]} · Enciclopedia de Datos · El Elefante Económico", s[:descripcion], url, extra)
  out << <<~HTML
    <main class="ancho">
      <p class="migas"><a href="./">← Enciclopedia de Datos</a></p>
      <h1>#{s[:icono]} #{h s[:titulo]}</h1>
      <p class="intro">#{h s[:intro]}</p>
      <div class="herramientas">
        <input type="search" id="buscar" placeholder="Buscar en la tabla…" aria-label="Buscar en la tabla">
        <span id="contador">#{filas.size} registros</span>
        <a class="descarga" href="data/#{s[:slug]}.csv" download>Descargar CSV</a>
      </div>
      <div class="tabla-scroll">
      <table id="tabla">
        <thead><tr><th class="num">#</th>
  HTML
  s[:columnas].each do |c, etiqueta, tipo|
    ordenable = tipo == :nota ? '' : %( data-tipo="#{tipo == :numero ? 'num' : 'txt'}" tabindex="0")
    clase = tipo == :numero ? ' class="num"' : ''
    out << %(      <th#{clase}#{ordenable}>#{h etiqueta}</th>\n)
  end
  out << "    </tr></thead>\n    <tbody>\n"
  filas.each_with_index do |f, i|
    out << %(      <tr><td class="num pos">#{i + 1}</td>)
    s[:columnas].each { |c, _, tipo| out << celda(f, c, tipo) }
    out << "</tr>\n"
  end
  out << <<~HTML
        </tbody>
      </table>
      </div>
      <p class="pie">#{h s[:pie]}</p>
      <p class="pie">Cada fila cita su fuente y el año del dato. ¿Encontraste un dato desactualizado?
      Avisanos desde el <a href="#{BLOG}">blog</a>.</p>
    </main>
    <script src="tabla.js"></script>
  HTML
  out << pie_pagina
  File.write(File.join(DIR, "#{s[:slug]}.html"), out)
end

def portada
  desc = 'Enciclopedia de Datos de El Elefante Económico: estadios, países y más cifras del mundo, ' \
         'con la fuente y el año de cada dato.'
  out = cabecera('Enciclopedia de Datos · El Elefante Económico', desc, BASE)
  out << <<~HTML
    <main class="contenedor">
      <h1>📚 Enciclopedia de Datos</h1>
      <p class="subtitulo">El Elefante Económico</p>
      <p class="intro">Cifras del mundo ordenadas por temas, con la fuente y el año de cada dato,
      y equivalencias para ponerlas en perspectiva.</p>
      <div class="secciones">
  HTML
  SECCIONES.each do |s|
    n = s[:filas].call.size
    out << <<~HTML
        <a class="tarjeta" href="#{s[:slug]}.html">
          <span class="icono">#{s[:icono]}</span>
          <span class="titulo">#{h s[:titulo]}</span>
          <span class="descripcion">#{h s[:descripcion]}</span>
          <span class="entrar">Ver #{n} registros →</span>
        </a>
    HTML
  end
  PROXIMAMENTE.each do |icono, titulo, d|
    out << <<~HTML
        <div class="tarjeta pronto">
          <span class="icono">#{icono}</span>
          <span class="titulo">#{h titulo}</span>
          <span class="descripcion">#{h d}</span>
          <span class="entrar">Próximamente</span>
        </div>
    HTML
  end
  out << "    </div>\n  </main>\n"
  out << pie_pagina
  File.write(File.join(DIR, 'index.html'), out)
end

SECCIONES.each { |s| pagina_seccion(s) }
portada
puts "Enciclopedia generada: #{SECCIONES.map { |s| s[:slug] }.join(', ')} + index"
