# Importa vulnerabilidades reales desde la API pública del NVD (National
# Vulnerability Database, https://nvd.nist.gov) y las guarda en un archivo
# JSON local (db/seed_data/vulnerabilities_nvd.json).
#
# `rails db:seed` SOLO lee ese archivo cacheado — nunca llama a la API en
# tiempo de ejecución, para que la aplicación siga funcionando 100% local
# (sin depender de que el NVD esté disponible el día de la demo). Para volver
# a consultar el NVD y actualizar el caché: `rails nvd:refresh`.
class NvdImporter
  API_URL = "https://services.nvd.nist.gov/rest/json/cves/2.0"
  CACHE_PATH = Rails.root.join("db/seed_data/vulnerabilities_nvd.json")

  # Palabras clave elegidas para mapear a los tipos de activo del catálogo de
  # ArcaNube (servicio cloud, base de datos, proveedor externo, aplicación web).
  KEYWORDS = [
    "api gateway authentication bypass",
    "kubernetes rbac",
    "oauth token",
    "postgresql"
  ].freeze

  def self.refresh!
    new.refresh!
  end

  def refresh!
    results = KEYWORDS.flat_map { |kw| fetch(kw) }
    File.write(CACHE_PATH, JSON.pretty_generate(results))
    results
  end

  def self.cached
    return [] unless File.exist?(CACHE_PATH)

    JSON.parse(File.read(CACHE_PATH))
  end

  private

  def fetch(keyword)
    uri = URI(API_URL)
    uri.query = URI.encode_www_form(keywordSearch: keyword, resultsPerPage: 3)
    response = Net::HTTP.get_response(uri)
    return [] unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)["vulnerabilities"].to_a.map { |item| normalize(item["cve"]) }
  rescue StandardError => e
    Rails.logger.warn("NvdImporter: fallo al consultar '#{keyword}' — #{e.message}")
    []
  end

  def normalize(cve)
    description = cve["descriptions"]&.find { |d| d["lang"] == "en" }&.fetch("value", "")
    metrics = cve["metrics"] || {}
    metric = %w[cvssMetricV31 cvssMetricV30 cvssMetricV2].filter_map { |k| metrics[k]&.first }.first
    cvss_data = metric&.fetch("cvssData", {}) || {}

    {
      "cve_id" => cve["id"],
      "title" => cve["id"],
      "description" => description,
      "cvss_score" => cvss_data["baseScore"],
      "severity" => severity_for(cvss_data["baseScore"]),
      "published_on" => cve["published"]&.slice(0, 10),
      "reference_url" => "https://nvd.nist.gov/vuln/detail/#{cve['id']}"
    }
  end

  def severity_for(score)
    return "indeterminada" if score.blank?

    case score
    when 0...4 then "low"
    when 4...7 then "medium"
    when 7...9 then "high"
    else "critical"
    end
  end
end
