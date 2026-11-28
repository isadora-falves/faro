namespace :nvd do
  desc "Vuelve a consultar la API pública del NVD y actualiza db/seed_data/vulnerabilities_nvd.json"
  task refresh: :environment do
    results = NvdImporter.refresh!
    puts "NVD: #{results.size} vulnerabilidades guardadas en db/seed_data/vulnerabilities_nvd.json"
  end
end
