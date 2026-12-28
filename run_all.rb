#!/usr/bin/env ruby

def run(name, cmd)
  puts "\n=== #{name} ==="
  system(cmd)
end

run("Generar posts, índice y sitemap", "ruby generate_posts.rb")
run("Actualizar el índice de la app", "ruby app/build.rb")

puts "\nPipeline completado."
