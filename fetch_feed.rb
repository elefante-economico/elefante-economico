#!/usr/bin/env ruby
# Descarga TODAS las entradas del feed de Blogger y las guarda en feed.json.
# Blogger devuelve como máximo 150 por página, y a veces menos aunque queden
# más: por eso se avanza según lo recibido y se sigue hasta una página vacía
# o hasta alcanzar el total que informa Blogger.
require 'json'
require 'open-uri'

BASE = 'https://elelefanteeconomico.blogspot.com/feeds/posts/default?alt=json'
PAGE = 150
INTENTOS = 4
ESPERA = (ENV['FEED_ESPERA'] || 15).to_i # segundos; crece en cada intento

def descargar_todo
  por_id = {}
  base_feed = nil
  total = 0
  start = 1

  loop do
    data = JSON.parse(URI.open("#{BASE}&max-results=#{PAGE}&start-index=#{start}").read)
    base_feed ||= data
    total = [total, data.dig('feed', 'openSearch$totalResults', '$t').to_i].max
    entries = data.dig('feed', 'entry') || []
    entries.each { |e| por_id[e.dig('id', '$t')] ||= e }
    puts "Página desde #{start}: #{entries.size} entradas"
    break if entries.empty?
    start += entries.size
    break if total > 0 && por_id.size >= total
  end

  puts "Total descargado: #{por_id.size} (Blogger informa #{total})"
  raise 'Faltan entradas' if por_id.empty? || por_id.size < total

  base_feed['feed']['entry'] = por_id.values
  base_feed
end

$stdout.sync = true
intento = 1
begin
  feed = descargar_todo
rescue StandardError => e
  abort("✖ #{e.message} (tras #{INTENTOS} intentos)") if intento >= INTENTOS
  puts "⚠ Intento #{intento} fallido: #{e.message}. Reintentando..."
  sleep ESPERA * intento
  intento += 1
  retry
end

File.write('feed.json', JSON.generate(feed))
