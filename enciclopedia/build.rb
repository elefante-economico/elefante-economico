# Genera las páginas estáticas de la Enciclopedia de Datos a partir de los CSV de data/.
# Uso: ruby enciclopedia/build.rb   (desde la raíz del repo o desde enciclopedia/)
#
# Para sumar datos: editar el CSV correspondiente en data/ y hacer push
# (el workflow "Enciclopedia de Datos" regenera las páginas solo).
# Para sumar una sección o una tabla: crear data/<nombre>.csv (con, como mínimo, las
# columnas anio, fuente y url) y agregarla en SECCIONES, más abajo.
# Una sección con `separar: true` muestra una página intermedia para elegir la tabla, y cada
# tabla va en su propia página (necesita slug, icono, titulo y descripcion).

require 'csv'
require 'erb'
require 'json'
require 'date'

DIR  = __dir__
BASE = 'https://elefante-economico.github.io/elefante-economico/enciclopedia/'
BLOG = 'https://elelefanteeconomico.blogspot.com'

def h(s) = ERB::Util.html_escape(s.to_s)

def miles(n)
  return "−#{miles(n.to_s[1..])}" if n.to_s.start_with?('-')
  entero, dec = n.to_s.split('.')
  entero = entero.reverse.scan(/\d{1,3}/).join('.').reverse
  dec ? "#{entero},#{dec}" : entero
end

def leer(nombre)
  CSV.read(File.join(DIR, 'data', "#{nombre}.csv"), headers: true, encoding: 'UTF-8').map(&:to_h)
end

PAISES    = leer('paises')
POB       = PAISES.to_h { |p| [p['iso3'], p['poblacion'].to_i] }
POB_MUNDO = 8_215_424_893 # Banco Mundial, WDI, 2025 (código WLD)
CANCHA_M2 = 105 * 68      # cancha de fútbol reglamentaria FIFA: 7.140 m²

MUNDIALES = leer('mundiales')
PROMEDIO_MUNDIALES = MUNDIALES.sum { |m| m['goles'].to_f } / MUNDIALES.sum { |m| m['partidos'].to_f }

# Mínimos y máximos bursátiles: agrega la distancia entre el mínimo y el máximo de cada año.
def bolsa(nombre)
  leer(nombre).map do |r|
    r.merge('amplitud' => format('%.1f', (r['maximo'].to_f / r['minimo'].to_f - 1) * 100))
  end
end

COLUMNAS_BOLSA = [
  ['anio', 'Año', :numero], ['minimo', 'Mínimo', :numero], ['fecha_minimo', 'Fecha del mínimo', :fecha],
  ['maximo', 'Máximo', :numero], ['fecha_maximo', 'Fecha del máximo', :fecha],
  ['cierre', 'Cierre del año', :numero], ['variacion_pct', 'Variación anual (%)', :numero],
  ['amplitud', 'Amplitud (%)', :numero], ['fuente', 'Fuente', :fuente], ['nota', 'Notas', :nota]
].freeze

# Columnas: [clave, etiqueta, tipo]; tipo = :texto, :numero, :fecha (AAAA-MM-DD), :fuente o :nota.
SECCIONES = [
  {
    slug: 'estadios', icono: '🏟️', titulo: 'Estadios',
    descripcion: 'Los 50 estadios más grandes o emblemáticos del mundo, con su capacidad de espectadores.',
    tablas: [{
      csv: 'estadios',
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
        ['estadio', 'Estadio', :texto], ['ciudad', 'Ciudad', :texto], ['pais', 'País', :texto],
        ['deporte', 'Deporte principal', :texto], ['capacidad', 'Capacidad (espectadores)', :numero],
        ['hab_por_lugar', 'Habitantes del país por lugar', :numero],
        ['fuente', 'Fuente', :fuente], ['anio', 'Año', :texto], ['nota', 'Notas', :nota]
      ],
      pie: '“Habitantes del país por lugar” = población del país (Banco Mundial, 2025) ÷ capacidad del estadio. ' \
           'Ejemplo: si da 100, hace falta 1 de cada 100 habitantes del país para llenarlo.'
    }]
  },
  {
    slug: 'paises', icono: '🌍', titulo: 'Países',
    descripcion: 'Habitantes por país y territorio, con su peso en la población mundial.',
    tablas: [{
      csv: 'paises',
      intro: 'Población total de cada país o territorio según el Banco Mundial (indicador SP.POP.TOTL, ' \
             'World Development Indicators). Incluye territorios que el Banco Mundial publica por separado, ' \
             'como Puerto Rico o Hong Kong.',
      orden: ['poblacion', :desc],
      filas: -> { PAISES.map { |r| r.merge('pct_mundo' => (r['poblacion'].to_f * 100 / POB_MUNDO).round(4)) } },
      columnas: [
        ['pais', 'País o territorio', :texto], ['continente', 'Continente', :texto],
        ['poblacion', 'Habitantes', :numero], ['pct_mundo', '% de la población mundial', :numero],
        ['fuente', 'Fuente', :fuente], ['anio', 'Año', :texto]
      ],
      pie: "Población mundial de referencia: #{miles(POB_MUNDO)} habitantes (Banco Mundial, 2025)."
    }]
  },
  {
    slug: 'iglesias', icono: '⛪', titulo: 'Iglesias',
    descripcion: 'Las 30 iglesias más grandes del mundo y cuántas parroquias tienen las grandes ciudades.',
    tablas: [
      {
        csv: 'iglesias', titulo: 'Las iglesias más grandes del mundo',
        intro: 'Templos cristianos ordenados por superficie interior. La capacidad no se mide igual en todos ' \
               '(a veces de pie, a veces sentados), por eso figura como texto y el orden se hace por superficie.',
        orden: ['superficie_m2', :desc],
        filas: -> { leer('iglesias').map { |r| r.merge('canchas' => (r['superficie_m2'].to_f / CANCHA_M2).round(1)) } },
        columnas: [
          ['iglesia', 'Iglesia', :texto], ['ciudad', 'Ciudad', :texto], ['pais', 'País', :texto],
          ['confesion', 'Confesión', :texto], ['superficie_m2', 'Superficie (m²)', :numero],
          ['canchas', 'Equivale a canchas de fútbol', :numero], ['capacidad', 'Capacidad (personas)', :texto],
          ['terminada', 'Terminada', :texto], ['fuente', 'Fuente', :fuente], ['anio', 'Año', :texto],
          ['nota', 'Notas', :nota]
        ],
        pie: '“Equivale a canchas de fútbol” = superficie ÷ 7.140 m² (cancha reglamentaria de 105 × 68 m).'
      },
      {
        csv: 'parroquias', titulo: 'Parroquias católicas en grandes ciudades',
        intro: 'No existe un censo homogéneo de “todas las iglesias” de cada ciudad (Roma, por ejemplo, suele ' \
               'citarse con más de 900 templos, pero muchos ya no tienen culto). Para comparar con un mismo ' \
               'criterio usamos las parroquias católicas de cada (arqui)diócesis, según el Anuario Pontificio. ' \
               'Ojo: el territorio de la diócesis no siempre coincide con el de la ciudad (Milán abarca buena ' \
               'parte de Lombardía).',
        orden: ['parroquias', :desc],
        filas: -> {
          leer('parroquias').map do |r|
            r.merge('hab_por_parroquia' => (r['poblacion'].to_f / r['parroquias'].to_i).round,
                    'pct_catolicos' => (r['catolicos'].to_f * 100 / r['poblacion'].to_f).round(1))
          end
        },
        columnas: [
          ['diocesis', '(Arqui)diócesis', :texto], ['ciudad', 'Ciudad', :texto], ['pais', 'País', :texto],
          ['parroquias', 'Parroquias', :numero], ['poblacion', 'Habitantes del territorio', :numero],
          ['hab_por_parroquia', 'Habitantes por parroquia', :numero], ['pct_catolicos', '% de católicos', :numero],
          ['sacerdotes', 'Sacerdotes', :numero], ['fuente', 'Fuente', :fuente], ['anio', 'Año', :texto]
        ],
        pie: 'Datos de 2023 publicados en el Annuario Pontificio 2024. “Habitantes por parroquia” = habitantes ' \
             'del territorio ÷ parroquias.'
      }
    ]
  },
  {
    slug: 'clubes', icono: '🤝', titulo: 'Clubes y socios',
    descripcion: 'Los 30 clubes deportivos con más socios del mundo.',
    tablas: [{
      csv: 'clubes',
      intro: 'Clubes con más socios registrados. Cada club cuenta a su manera (socios activos, adherentes, ' \
             'socios de pago…) y publica la cifra en fechas distintas, así que conviene mirar siempre el año.',
      orden: ['socios', :desc],
      filas: -> {
        leer('clubes').map do |r|
          pob = POB[r['iso3']]
          r.merge('por_mil' => pob ? (r['socios'].to_f * 1000 / pob).round(1) : nil)
        end
      },
      columnas: [
        ['club', 'Club', :texto], ['ciudad', 'Ciudad', :texto], ['pais', 'País', :texto],
        ['deporte', 'Deporte', :texto], ['socios', 'Socios', :numero],
        ['por_mil', 'Socios por cada 1.000 habitantes del país', :numero],
        ['fuente', 'Fuente', :fuente], ['anio', 'Año', :texto], ['nota', 'Notas', :nota]
      ],
      pie: '“Socios por cada 1.000 habitantes del país” = socios ÷ población del país (Banco Mundial, 2025) × 1.000.'
    }]
  },
  {
    slug: 'deportes', icono: '⚽', titulo: 'Estadísticas deportivas',
    descripcion: 'Todos los Mundiales de fútbol: campeón, final, goles por partido y goleador, comparados entre épocas.',
    tablas: [{
      csv: 'mundiales', titulo: 'Copas del Mundo de la FIFA (1930–2026)',
      intro: 'Cada edición del Mundial con su campeón, el resultado de la final, la cantidad de goles y el ' \
             'goleador del torneo. El índice compara el promedio de goles por partido de cada edición con el ' \
             'promedio histórico de todos los Mundiales.',
      orden: ['anio', :asc],
      filas: -> {
        MUNDIALES.map do |r|
          gpp = r['goles'].to_f / r['partidos'].to_f
          r.merge('gpp' => format('%.2f', gpp), 'indice' => (gpp * 100 / PROMEDIO_MUNDIALES).round)
        end
      },
      columnas: [
        ['anio', 'Edición', :numero], ['sede', 'Sede', :texto], ['campeon', 'Campeón', :texto],
        ['final', 'Final', :texto], ['partidos', 'Partidos', :numero], ['goles', 'Goles', :numero],
        ['gpp', 'Goles por partido', :numero], ['indice', 'Índice (promedio histórico = 100)', :numero],
        ['goleador', 'Goleador del torneo', :texto], ['goles_goleador', 'Goles del goleador', :numero],
        ['fuente', 'Fuente', :fuente]
      ],
      pie: "Promedio histórico de todos los Mundiales: #{miles(PROMEDIO_MUNDIALES.round(2))} goles por partido. " \
           'Un índice de 150 significa un 50 % más de goles por partido que ese promedio; uno de 80, un 20 % menos. ' \
           'Hasta 1950 no siempre hubo una final: en 1950 se jugó una ronda final y figura su partido decisivo.'
    }]
  },
  {
    slug: 'bolsa', separar: true, icono: '📈', titulo: 'Mínimos y máximos bursátiles',
    descripcion: 'El mínimo y el máximo de cada año del Dow Jones (desde 1896) y del Nasdaq (desde 1971).',
    tablas: [
      {
        csv: 'dowjones', slug: 'dowjones', icono: '🏭',
        descripcion: 'Mínimo, máximo y cierre de cada año, desde su creación en 1896.',
        titulo: 'Dow Jones Industrial Average (1896–2026)',
        intro: 'Mínimo, máximo y cierre de cada año del Dow Jones de Industriales, desde su creación el 26 de ' \
               'mayo de 1896. Son valores de cierre diario, en puntos y sin ajustar por inflación ni sumar ' \
               'dividendos: durante una rueda el índice pudo tocar valores más extremos.',
        orden: ['anio', :asc],
        filas: -> { bolsa('dowjones') },
        columnas: COLUMNAS_BOLSA,
        pie: '“Amplitud” = máximo ÷ mínimo − 1: mide cuán movido fue el año, sin importar cuál ' \
             'de los dos llegó primero. Entre 1897 y 1914 MeasuringWorth publica la serie reescalada al índice ' \
             'de 20 acciones; acá se la devuelve a los valores originales de la época (÷ 0,7326). Por ese cambio ' \
             'de escala, los puntos de 1914 y de 1915 no se comparan directamente; las variaciones anuales sí.'
      },
      {
        csv: 'nasdaq', slug: 'nasdaq', icono: '💻',
        descripcion: 'Mínimo, máximo y cierre de cada año, desde su creación en 1971.',
        titulo: 'Nasdaq Composite (1971–2026)',
        intro: 'Mínimo, máximo y cierre de cada año del Nasdaq Composite, que nació con base 100 el 5 de febrero ' \
               'de 1971. Son valores de cierre diario, en puntos y sin ajustar por inflación ni sumar dividendos.',
        orden: ['anio', :asc],
        filas: -> { bolsa('nasdaq') },
        columnas: COLUMNAS_BOLSA,
        pie: '“Amplitud” = máximo ÷ mínimo − 1. Es el Nasdaq Composite, que reúne casi todas las acciones del mercado Nasdaq, y no el Nasdaq-100. ' \
             'Datos informativos: no constituyen una recomendación de inversión.'
      }
    ]
  }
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
    %(<td class="num" data-v="#{h v}">#{h(clave == 'anio' ? v : miles(v))}</td>)
  when :fecha
    %(<td class="fecha" data-v="#{h v}">#{v.to_s.empty? ? '–' : Date.parse(v).strftime('%d/%m/%Y')}</td>)
  when :fuente
    %(<td class="fuente" data-v="#{h v}"><a href="#{h fila['url']}" rel="noopener" target="_blank">#{h v}</a></td>)
  when :nota
    %(<td class="nota">#{h v}</td>)
  else
    %(<td>#{v.to_s.empty? ? '–' : h(v)}</td>)
  end
end

def filas_ordenadas(t)
  filas = t[:filas].call
  clave, sentido = t[:orden]
  filas = filas.sort_by { |f| f[clave].to_f }
  sentido == :desc ? filas.reverse : filas
end

def bloque_tabla(t, filas)
  out = +"  <section class=\"bloque\">\n"
  out << "    <h2>#{h t[:titulo]}</h2>\n" if t[:titulo]
  out << <<~HTML
        <p class="intro">#{h t[:intro]}</p>
        <div class="herramientas">
          <input type="search" class="buscar" placeholder="Buscar en la tabla…" aria-label="Buscar en la tabla">
          <span class="contador">#{filas.size} registros</span>
          <a class="descarga" href="data/#{t[:csv]}.csv" download>Descargar CSV</a>
        </div>
        <div class="tabla-scroll">
        <table class="tabla-datos">
          <thead><tr><th class="num">#</th>
  HTML
  t[:columnas].each do |_, etiqueta, tipo|
    ordenable = tipo == :nota ? '' : %( data-tipo="#{tipo == :numero ? 'num' : 'txt'}" tabindex="0")
    clase = tipo == :numero ? ' class="num"' : ''
    out << %(        <th#{clase}#{ordenable}>#{h etiqueta}</th>\n)
  end
  out << "      </tr></thead>\n      <tbody>\n"
  filas.each_with_index do |f, i|
    out << %(        <tr><td class="num pos">#{i + 1}</td>)
    t[:columnas].each { |c, _, tipo| out << celda(f, c, tipo) }
    out << "</tr>\n"
  end
  out << <<~HTML
          </tbody>
        </table>
        </div>
        <p class="pie">#{h t[:pie]}</p>
      </section>
  HTML
  out
end

def pagina_seccion(s, volver: ['./', 'Enciclopedia de Datos'])
  url = "#{BASE}#{s[:slug]}.html"
  tablas = s[:tablas].map { |t| [t, filas_ordenadas(t)] }
  datasets = tablas.map do |t, filas|
    {
      '@context' => 'https://schema.org', '@type' => 'Dataset',
      'name' => "#{t[:titulo] || s[:titulo]} · Enciclopedia de Datos de El Elefante Económico",
      'description' => t[:intro], 'url' => url, 'inLanguage' => 'es',
      'creator' => { '@type' => 'Person', 'name' => 'Maxi Mozetic' },
      'dateModified' => Date.today.iso8601,
      'isBasedOn' => filas.map { |f| f['url'] }.uniq,
      'distribution' => [{ '@type' => 'DataDownload', 'encodingFormat' => 'text/csv',
                           'contentUrl' => "#{BASE}data/#{t[:csv]}.csv" }]
    }
  end
  extra = %(  <script type="application/ld+json">#{JSON.generate(datasets.size == 1 ? datasets[0] : datasets)}</script>\n)

  out = cabecera("#{s[:titulo]} · Enciclopedia de Datos · El Elefante Económico", s[:descripcion], url, extra)
  out << <<~HTML
    <main class="ancho">
      <p class="migas"><a href="#{volver[0]}">← Volver a #{h volver[1]}</a></p>
      <h1>#{s[:icono]} #{h s[:titulo]}</h1>
  HTML
  tablas.each { |t, filas| out << bloque_tabla(t, filas) }
  out << <<~HTML
      <p class="pie">Cada fila cita su fuente y el año del dato. ¿Encontraste un dato desactualizado?
      Avisanos desde el <a href="#{BLOG}">blog</a>.</p>
    </main>
    <script src="tabla.js"></script>
  HTML
  out << pie_pagina
  File.write(File.join(DIR, "#{s[:slug]}.html"), out)
end

def tarjeta(href, icono, titulo, descripcion, registros)
  <<~HTML
      <a class="tarjeta" href="#{href}">
        <span class="icono">#{icono}</span>
        <span class="titulo">#{h titulo}</span>
        <span class="descripcion">#{h descripcion}</span>
        <span class="entrar">Ver #{registros} registros →</span>
      </a>
  HTML
end

# Página intermedia: una tarjeta por tabla, y cada tabla en su propia página.
def pagina_intermedia(s)
  out = cabecera("#{s[:titulo]} · Enciclopedia de Datos · El Elefante Económico", s[:descripcion], "#{BASE}#{s[:slug]}.html")
  out << <<~HTML
    <main class="contenedor">
      <p class="migas"><a href="./">← Volver a Enciclopedia de Datos</a></p>
      <h1>#{s[:icono]} #{h s[:titulo]}</h1>
      <p class="intro">#{h s[:descripcion]} Elegí un índice:</p>
      <div class="secciones">
  HTML
  s[:tablas].each { |t| out << tarjeta("#{t[:slug]}.html", t[:icono], t[:titulo], t[:descripcion], t[:filas].call.size) }
  out << "    </div>\n  </main>\n"
  out << pie_pagina
  File.write(File.join(DIR, "#{s[:slug]}.html"), out)

  s[:tablas].each do |t|
    pagina_seccion({ slug: t[:slug], icono: t[:icono], titulo: t[:titulo], descripcion: t[:descripcion],
                     tablas: [t.merge(titulo: nil)] }, volver: ["#{s[:slug]}.html", s[:titulo]])
  end
end

def portada
  desc = 'Enciclopedia de Datos de El Elefante Económico: estadios, países, iglesias, clubes, Mundiales y bolsa, ' \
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
    n = s[:tablas].sum { |t| t[:filas].call.size }
    out << tarjeta("#{s[:slug]}.html", s[:icono], s[:titulo], s[:descripcion], n)
  end
  out << "    </div>\n  </main>\n"
  out << pie_pagina
  File.write(File.join(DIR, 'index.html'), out)
end

SECCIONES.each { |s| s[:separar] ? pagina_intermedia(s) : pagina_seccion(s) }
portada
puts "Enciclopedia generada: #{SECCIONES.map { |s| s[:slug] }.join(', ')} + index"
