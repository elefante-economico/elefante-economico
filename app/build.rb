#!/usr/bin/env ruby
# Genera posts/indice.json: el índice liviano que usa la app (título, fecha,
# enlace al blog original, resumen, temas). Lo ejecuta run_all.rb después de
# generate_posts.rb, así que la app se actualiza sola con cada artículo nuevo.
require 'json'
require 'cgi'
require 'time'
require 'fileutils'

# Cada artículo entra en los temas cuyas palabras aparecen en sus etiquetas o
# en su título. Para sumar un tema, agregá una línea.
TEMAS = [
  ['Juegos',                    /(\A|\| )juegos( \||\z)|trivias|nuevo juego|\bgame|juego de rol/i],
  ['Goldbach y números primos', /goldbach|primos|riemann|collatz/i],
  ['Matemática y estadística',  /matem|math|infinito|umbral hacia|\bcero\b|unidad|boole|turing|l[óo]gica|dirac|laplace|teorema|estad[íi]stica(?!s blog)|regresi|muestreo|bayes|confianza|series de tiempo|econometr|granger|azar|ra[íi]z cuadrada|operaciones|loter|caos/i],
  ['Teoría de juegos',          /teor[íi]a de juegos|nash|shapley|cournot|bertrand/i],
  ['Sistemas complejos',        /sistemas complejos|umbral|fluidos|emergente/i],
  ['Estado y política',         /finanzas p[úu]blicas|pol[íi]tica(?! monetaria)|gobierno|democracia|estado\b|impuesto|pensiones|presupuesto|congreso|d[ée]ficit|\bley\b|reg[íi]menes/i],
  ['Finanzas y empresas',       /finan(?!zas p[úu]blicas)|capm|wacc|ebitda|kpi|\bvan\b|\btir\b|contab|balance|libro mayor|punto de equilibrio|coste|inventario|punto de pedido|budget|forecast|presupuesto financiero|flujo de caja|cashflow|pyme|burs[áa]til|bolsa|burbuja|cripto|bitcoin|merval|acciones(?! humanas)|stocks|hedge|precios de transferencia|transfer pricing|bancari|bancos|bbva|cr[ée]dito|pr[ée]stamo|bonos|oro\b|actuarial|consultor|nerdminer|tasas de inter/i],
  ['Macroeconomía y países',    /macro|inflaci|tipo de cambio|exchange|monedas|pol[íi]tica monetaria|econom[íi]a (china|ee|espa|ue|mundial|abierta|informal)|\bUE\b|uni[óo]n europea|brexit|argentina|keynes|austeridad|ciclos|recesi|comercio internacional|aranceles|expectativas|estructura econ/i],
  ['Desarrollo y desigualdad',  /desigual|desarrollo|pobre|kuznets|solow|crecimiento econ|inclusi|microcr|futuro del trabajo|empleo|migraci|demograf/i],
  ['Filosofía y ensayo',        /filosof|absoluto|ensayo|\bessay|plat[óo]n|verdad|mentira|[ée]tica|\bser\b|mente|reflexi|lengua|ling[üu][íi]st|comunicaci|h[ée]roes|amor|justicia|arkhe|identidad|intuici/i],
  ['Libros, cuentos y videos',  /libro(?! mayor| diario)|e?book|cuento|video|podcast|corto\b|ficci|revista|cr[óo]nica/i],
].freeze
OTRO = 'Economía y actualidad'

INTERACTIVO = /<(input|select|canvas)\b/i
EXCEL       = /\bexcels?\b/i
HERRAMIENTA = /simulador|calculadora/i

def texto(html)
  t = html.gsub(/<!--.*?-->/m, ' ')
          .gsub(%r{<(style|script|svg|table|button|select|h[1-6])\b.*?</\1>}mi, ' ')
          .gsub(/<[^>]*>/, ' ')
  t = CGI.unescapeHTML(t.gsub('&nbsp;', ' ')).tr("\u00A0", ' ')
  t.gsub(/\s+/, ' ').gsub(/ ([.,;:!?)])/, '\1').strip
end

def recortar(t, largo)
  return t if t.size <= largo
  t[0...largo].rpartition(' ').first.sub(/[\s.,;:]+\z/, '') + '…'
end

# Saca el saludo inicial ("Estimados lectores:", "Estimados/as, ¿Qué tal?,...").
def resumen(plano)
  t = plano.sub(/\A(estimad\S*|querid\S*|dear)( (lectores|lectoras|amigos|fellows|todos))?\s*[:,.]\s*/i, '')
           .sub(/\A(¿?qu[ée] tal\??\s*[,.]?\s*)/i, '')
           .sub(/\A[\s,.;:]+/, '').sub(%r{\Ahttps?://\S+\s*}i, '')
  recortar(t.sub(/\A[[:lower:]]/) { |c| c.upcase }, 170)
end

entries = JSON.parse(File.read('feed.json')).dig('feed', 'entry') || []
abort('feed.json no tiene entradas') if entries.empty?

articulos = entries.map do |e|
  html = e.dig('content', '$t') || ''
  url  = (e['link'] || []).find { |l| l['rel'] == 'alternate' }&.dig('href')
  next unless url

  plano     = texto(html)
  titulo    = e.dig('title', '$t').to_s.gsub(/\s+/, ' ').strip
  titulo    = recortar(plano, 55) if titulo.empty?
  titulo    = 'Artículo sin título' if titulo.empty?
  etiquetas = (e['category'] || []).map { |c| c['term'] }

  base  = (etiquetas + [titulo]).join(' | ')
  temas = TEMAS.select { |_, re| base.match?(re) }.map(&:first)
  temas = [OTRO] if temas.empty?

  interactivo = html.match?(INTERACTIVO) && html.include?('<script')
  rotulo      = etiquetas.grep(/\A(excel|simulador(es)?)\z/i).join(' ') + ' ' + titulo

  a = { t: titulo, u: url.sub('http://', 'https://'), d: e.dig('published', '$t').to_s[0, 10],
        r: resumen(plano), g: temas, k: etiquetas }
  a[:i] = 1 if interactivo
  a[:x] = 1 if rotulo.match?(EXCEL)
  a[:h] = 1 if titulo !~ /nueva secci[óo]n/i && (interactivo || rotulo.match?(EXCEL) || rotulo.match?(HERRAMIENTA))
  a
end.compact

FileUtils.mkdir_p('posts')
File.write('posts/indice.json', JSON.generate(
  { orden: TEMAS.map(&:first).rotate(1).insert(-2, OTRO), articulos: articulos }))
puts "App: #{articulos.size} artículos en posts/indice.json"
