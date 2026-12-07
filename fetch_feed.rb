#!/usr/bin/env ruby
# Descarga TODAS las entradas del feed de Blogger paginando de a 150
# (Blogger ignora max-results mayores a 150) y las guarda en feed.json.
require 'json'
require 'open-uri'

BASE = 'https://elelefanteeconomico.blogspot.com/feeds/posts/default?alt=json'
PAGE = 150

all_entries = []
base_feed = nil
start = 1

loop do
  url = "#{BASE}&max-results=#{PAGE}&start-index=#{start}"
  data = JSON.parse(URI.open(url).read)
  base_feed ||= data
  entries = data.dig('feed', 'entry') || []
  all_entries.concat(entries)
  puts "Página desde #{start}: #{entries.size} entradas"
  break if entries.size < PAGE
  start += PAGE
end

total = base_feed.dig('feed', 'openSearch$totalResults', '$t').to_i
base_feed['feed']['entry'] = all_entries
File.write('feed.json', JSON.generate(base_feed))
puts "Total descargado: #{all_entries.size} (Blogger informa #{total})"
abort('✖ Faltan entradas') if total > 0 && all_entries.size < total
