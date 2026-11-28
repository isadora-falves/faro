# Datos de demostración para Faro — GRC Challenge.
# Todos los datos son ficticios. Reconstruye el estado completo del catálogo
# normativo, el crosswalk, el catálogo unificado de controles y un escenario
# de riesgos. Ejecutar con: rails db:seed (puede correrse varias veces).
#
# El seed resetea las tablas de demo antes de recrearlas: un upsert por
# título/código nunca borra lo que ya no aparece en el script, así que un
# riesgo renombrado o un campo eliminado deja basura (fue la causa del
# fallo de NOT NULL en vulnerability_id). Reiniciar garantiza que el
# estado de la base siempre sea exactamente lo que este script describe.
require "csv"

puts "== Reiniciando datos de demostración =="
ActiveRecord::Base.transaction do
  PaperTrail::Version.delete_all if defined?(PaperTrail::Version)
  RiskControl.delete_all
  ControlRequirementLink.delete_all
  RequirementCrosswalk.delete_all
  Risk.delete_all
  Vulnerability.delete_all
  Asset.delete_all
  AssetType.delete_all
  UnifiedControl.delete_all
  FrameworkRequirement.delete_all
  Framework.delete_all
  RiskMethodologyParam.delete_all
  User.delete_all
  Organization.delete_all
end

puts "== Organización =="
organization = Organization.find_or_create_by!(name: "ArcaNube — fintech de pagos") do |o|
  o.sector = "Fintech / Medios de pago"
end

RiskMethodologyParam.find_or_create_by!(organization: organization, name: "default") do |p|
  p.likelihood_scale = { "1" => "Rara", "2" => "Improbable", "3" => "Posible", "4" => "Probable", "5" => "Casi segura" }
  p.impact_scale = { "1" => "Insignificante", "2" => "Menor", "3" => "Moderado", "4" => "Mayor", "5" => "Catastrófico" }
  p.risk_level_thresholds = RiskMethodologyParam::DEFAULT_THRESHOLDS
  p.acceptance_criteria = "Bajo: aceptable sin acción adicional. Medio: aceptable con justificación documentada del " \
                          "risk_owner. Alto: exige plan de tratamiento obligatorio con plazo. Crítico: exige plan " \
                          "y validación formal del rol validator antes de poder cerrarse o aceptarse."
end

puts "== Usuarios de demostración =="
def seed_user(email:, name:, role:, team:, organization:, active: true)
  user = User.find_or_initialize_by(email: email)
  user.assign_attributes(name: name, role: role, team: team, organization: organization, active: active)
  user.password = "faro1234" if user.new_record?
  user.password_confirmation = "faro1234" if user.new_record?
  user.save!
  user
end

admin = seed_user(email: "admin@arcanube-demo.test", name: "Admin Faro", role: :admin,
                   team: "Ciberseguridad", organization: organization)
risk_manager = seed_user(email: "marta.soler@arcanube-demo.test", name: "Marta Soler", role: :risk_manager,
                          team: "Ciberseguridad", organization: organization)
treatment_owner = seed_user(email: "diego.ruiz@arcanube-demo.test", name: "Diego Ruiz", role: :treatment_owner,
                             team: "Ciberseguridad", organization: organization)
validator = seed_user(email: "ana.torres@arcanube-demo.test", name: "Ana Torres", role: :validator,
                       team: "Ciberseguridad", organization: organization)
viewer = seed_user(email: "direccion@arcanube-demo.test", name: "Equipo Dirección", role: :viewer,
                    team: "Dirección", organization: organization, active: false)

puts "== Catálogo normativo (frameworks, requisitos, crosswalk, controles) =="
CSV.foreach(Rails.root.join("db/seed_data/frameworks.csv"), headers: true) do |row|
  Framework.find_or_create_by!(code: row["code"]) do |f|
    f.name = row["name"]
    f.version = row["version"]
    f.official_source_url = row["official_source_url"]
  end
end

CSV.foreach(Rails.root.join("db/seed_data/framework_requirements.csv"), headers: true) do |row|
  framework = Framework.find_by!(code: row["framework_code"])
  FrameworkRequirement.find_or_create_by!(framework: framework, code: row["code"]) do |r|
    r.title = row["title"]
    r.summary = row["summary"]
    r.domain = row["domain"]
  end
end

CSV.foreach(Rails.root.join("db/seed_data/crosswalk.csv"), headers: true) do |row|
  req_a = FrameworkRequirement.joins(:framework)
                              .find_by!(frameworks: { code: row["requirement_a_framework"] }, code: row["requirement_a_code"])
  req_b = FrameworkRequirement.joins(:framework)
                              .find_by!(frameworks: { code: row["requirement_b_framework"] }, code: row["requirement_b_code"])
  RequirementCrosswalk.find_or_create_by!(requirement_a: req_a, requirement_b: req_b) do |c|
    c.equivalence_degree = row["equivalence_degree"]
    c.justification = row["justification"]
    c.gap_notes = row["gap_notes"]
  end
end

CSV.foreach(Rails.root.join("db/seed_data/unified_controls.csv"), headers: true) do |row|
  UnifiedControl.find_or_create_by!(code: row["code"]) do |c|
    c.title = row["title"]
    c.description = row["description"]
    c.domain = row["domain"]
    c.control_type = row["control_type"]
  end
end

CSV.foreach(Rails.root.join("db/seed_data/control_requirement_links.csv"), headers: true) do |row|
  control = UnifiedControl.find_by!(code: row["control_code"])
  requirement = FrameworkRequirement.joins(:framework)
                                     .find_by!(frameworks: { code: row["framework_code"] }, code: row["requirement_code"])
  ControlRequirementLink.find_or_create_by!(unified_control: control, framework_requirement: requirement)
end

puts "== Activos =="
asset_types = %w[Servicio\ cloud Base\ de\ datos Infraestructura\ de\ pagos Aplicación\ web Proveedor\ externo]
              .index_with { |name| AssetType.find_or_create_by!(name: name) }

arca_pedidos = Asset.find_or_create_by!(name: "ArcaPedidos (servicio cloud)") do |a|
  a.organization = organization
  a.asset_type = asset_types["Servicio cloud"]
  a.owner = treatment_owner
  a.criticality = :high
  a.description = "Servicio cloud que procesa pedidos y confirmaciones de pago para 4.000 comercios."
end

clientes_db = Asset.find_or_create_by!(name: "Base de datos de clientes") do |a|
  a.organization = organization
  a.asset_type = asset_types["Base de datos"]
  a.owner = treatment_owner
  a.criticality = :high
  a.description = "Contactos, direcciones y historial de pedidos de los 4.000 comercios."
end

proveedor_pagos = Asset.find_or_create_by!(name: "Proveedor de pagos (tokenización)") do |a|
  a.organization = organization
  a.asset_type = asset_types["Proveedor externo"]
  a.owner = risk_manager
  a.criticality = :high
  a.description = "Servicio externo de tokenización de tarjetas para los pagos de ArcaPedidos."
end

soporte_app = Asset.find_or_create_by!(name: "Panel de soporte interno") do |a|
  a.organization = organization
  a.asset_type = asset_types["Aplicación web"]
  a.owner = risk_manager
  a.criticality = :medium
  a.description = "Aplicación web usada por el equipo de soporte para gestionar incidencias de comercios."
end

puts "== Catálogo de vulnerabilidades (NVD + interno) =="
NvdImporter.cached.each do |row|
  v = Vulnerability.find_or_initialize_by(cve_id: row["cve_id"])
  v.assign_attributes(
    title: row["title"], description: row["description"], source: "NVD",
    cvss_score: row["cvss_score"], severity: row["severity"],
    published_on: row["published_on"], reference_url: row["reference_url"]
  )
  v.save!
end

def seed_internal_vuln(title, description, severity)
  Vulnerability.find_or_create_by!(title: title) do |v|
    v.description = description
    v.source = "Interno"
    v.severity = severity
  end
end

vuln_sin_redundancia = seed_internal_vuln(
  "Ausencia de proveedor alternativo (single point of failure)",
  "No existe un segundo proveedor cloud ni failover automático: una caída del proveedor principal detiene " \
  "por completo el procesamiento de pedidos y pagos.", :high
)
vuln_baja_sin_revision = seed_internal_vuln(
  "Proceso de baja de personal sin revisión automática de accesos",
  "Al darse de baja una persona, sus accesos a sistemas internos no se revocan automáticamente, dejando " \
  "una ventana de acceso residual no autorizado.", :medium
)
vuln_sin_mfa = seed_internal_vuln(
  "Falta de autenticación multifactor en el panel de soporte",
  "El panel de soporte interno solo exige usuario y contraseña, sin un segundo factor, facilitando el uso " \
  "de credenciales obtenidas por phishing.", :medium
)
vuln_logs_sin_revision = seed_internal_vuln(
  "Logs de acceso sin revisión periódica",
  "Los logs de acceso a la base de datos de clientes se generan pero no se revisan de forma periódica ni " \
  "automatizada, retrasando la detección de accesos indebidos.", :low
)
vuln_sin_pruebas_restauracion = seed_internal_vuln(
  "Ausencia de pruebas de restauración periódicas",
  "No se ejecutan pruebas periódicas de restauración de las copias de seguridad, por lo que una corrupción " \
  "silenciosa solo se detectaría al intentar recuperar datos tras un incidente real.", :medium
)

puts "== Riesgos de demostración =="

def upsert_risk(title:, **attrs)
  risk = Risk.find_or_initialize_by(title: title)
  risk.assign_attributes(attrs)
  risk.save!
  risk
end

r1 = upsert_risk(
  title: "Caída del proveedor cloud de pagos",
  organization: organization, asset: arca_pedidos, risk_category: :proveedores,
  threat: "Interrupción prolongada del proveedor de infraestructura cloud",
  vulnerability: vuln_sin_redundancia,
  description: "Una caída prolongada del proveedor cloud impide procesar pagos de los 4.000 comercios, con " \
               "impacto directo en ingresos y en las obligaciones de continuidad operativa exigidas por DORA.",
  risk_owner: validator,
  inherent_likelihood: 4, inherent_impact: 5,
  inherent_rationale: "Basado en el historial de incidentes del proveedor (2 caídas de más de 4 horas en los " \
                      "últimos 12 meses) y en la dependencia total de ArcaPedidos para procesar pagos.",
  status: :pending_validation,
  risk_treatment_strategy: :mitigate,
  treatment_actions: "Contratar un segundo proveedor cloud (arquitectura multi-región) y automatizar el failover.",
  treatment_owner: treatment_owner,
  treatment_deadline: 12.days.from_now.to_date,
  target_residual_likelihood: 2, target_residual_impact: 3,
  validation_status: :pending,
  created_by: validator, updated_by: treatment_owner
)
RiskControl.find_or_create_by!(risk: r1, unified_control: UnifiedControl.find_by!(code: "C-07")) do |rc|
  rc.status = :planned
  rc.effectiveness = :medium
end
RiskControl.find_or_create_by!(risk: r1, unified_control: UnifiedControl.find_by!(code: "C-12")) do |rc|
  rc.status = :implemented
  rc.effectiveness = :high
end
r1.update!(residual_likelihood: 2, residual_impact: 4,
           residual_rationale: "La reducción se basa en el control C-12 (plan de continuidad, efectividad alta) " \
                                "ya implementado — el control C-07 (proveedor alternativo) todavía está " \
                                "planificado, no implementado, por eso el impacto apenas se reduce.")

r2 = upsert_risk(
  title: "Acceso residual de ex-empleado",
  organization: organization, asset: clientes_db, risk_category: :acceso,
  threat: "Cuenta de ex-empleado con acceso no revocado",
  vulnerability: vuln_baja_sin_revision,
  description: "Un ex-empleado del equipo de soporte mantiene acceso a la base de datos de clientes semanas " \
               "después de su salida, permitiendo una fuga o manipulación de datos personales.",
  risk_owner: treatment_owner,
  inherent_likelihood: 4, inherent_impact: 4,
  inherent_rationale: "Detectado en auditoría interna: 3 cuentas de ex-empleados seguían activas más de 30 días.",
  status: :in_treatment,
  risk_treatment_strategy: :mitigate,
  treatment_actions: "Bloquear las cuentas afectadas y automatizar la revocación de accesos al dar de baja a un empleado.",
  treatment_owner: treatment_owner,
  treatment_deadline: 3.days.ago.to_date,
  validation_status: :not_submitted,
  created_by: treatment_owner, updated_by: treatment_owner
)
RiskControl.find_or_create_by!(risk: r2, unified_control: UnifiedControl.find_by!(code: "C-01")) do |rc|
  rc.status = :implemented
  rc.effectiveness = :high
end

r3 = upsert_risk(
  title: "Phishing dirigido a soporte",
  organization: organization, asset: soporte_app, risk_category: :acceso,
  threat: "Campaña de phishing dirigida a agentes de soporte",
  vulnerability: vuln_sin_mfa,
  description: "Un correo de phishing dirigido al equipo de soporte podría comprometer credenciales y dar acceso " \
               "no autorizado al panel de gestión de incidencias de comercios.",
  risk_owner: validator,
  inherent_likelihood: 3, inherent_impact: 3,
  inherent_rationale: "Dos intentos de phishing detectados por el proveedor de correo en el último trimestre.",
  status: :identified,
  last_review_date: Date.current, next_review_date: 2.days.from_now.to_date,
  created_by: validator, updated_by: validator
)

r4 = upsert_risk(
  title: "Fuga de datos de clientes",
  organization: organization, asset: clientes_db, risk_category: :datos,
  threat: "Acceso no autorizado a datos de pedidos",
  vulnerability: vuln_logs_sin_revision,
  description: "Acceso no autorizado detectado en los logs de la base de datos de clientes; riesgo de exposición " \
               "de contactos, direcciones e historial de pedidos.",
  risk_owner: treatment_owner,
  inherent_likelihood: 2, inherent_impact: 3,
  inherent_rationale: "Hallazgo de auditoría: acceso puntual fuera de horario laboral sin justificación registrada.",
  status: :validated,
  risk_treatment_strategy: :mitigate,
  treatment_actions: "Revisión periódica automatizada de logs de acceso a la base de datos.",
  treatment_owner: treatment_owner,
  treatment_deadline: 15.days.ago.to_date,
  residual_likelihood: 1, residual_impact: 2,
  residual_rationale: "Con la revisión automatizada de logs implementada, la probabilidad de que pase " \
                      "desapercibido baja significativamente.",
  validation_status: :approved,
  validated_by: validator, validated_at: 2.days.ago,
  last_review_date: 2.days.ago.to_date, next_review_date: 4.months.from_now.to_date,
  created_by: treatment_owner, updated_by: validator
)
RiskControl.find_or_create_by!(risk: r4, unified_control: UnifiedControl.find_by!(code: "C-01")) do |rc|
  rc.status = :implemented
  rc.effectiveness = :medium
end

r5 = upsert_risk(
  title: "Fallo no detectado en copia de seguridad",
  organization: organization, asset: proveedor_pagos, risk_category: :continuidad,
  threat: "Corrupción silenciosa de copias de seguridad",
  vulnerability: vuln_sin_pruebas_restauracion,
  description: "Las copias de seguridad del proveedor de pagos podrían estar corruptas sin que nadie lo detecte " \
               "hasta el momento de una restauración real, comprometiendo la recuperación ante un incidente.",
  risk_owner: risk_manager,
  inherent_likelihood: 3, inherent_impact: 4,
  inherent_rationale: "No existen pruebas de restauración documentadas en los últimos 6 meses.",
  status: :treatment_planned,
  risk_treatment_strategy: :mitigate,
  treatment_actions: "Programar pruebas trimestrales de restauración de copias de seguridad con evidencia documentada.",
  treatment_owner: treatment_owner,
  treatment_deadline: 20.days.from_now.to_date,
  target_residual_likelihood: 1, target_residual_impact: 3,
  created_by: risk_manager, updated_by: risk_manager
)
RiskControl.find_or_create_by!(risk: r5, unified_control: UnifiedControl.find_by!(code: "C-12")) do |rc|
  rc.status = :planned
  rc.effectiveness = :none
end

r6 = upsert_risk(
  title: "Inyección SQL en el módulo de autenticación de la base de datos",
  organization: organization, asset: clientes_db, risk_category: :datos,
  threat: "Explotación de una vulnerabilidad conocida de inyección SQL para eludir la autenticación",
  vulnerability: Vulnerability.find_by!(cve_id: "CVE-2001-1379"),
  description: "El motor PostgreSQL que da soporte a la base de datos de clientes podría verse afectado por " \
               "vulnerabilidades de inyección SQL conocidas en módulos de autenticación si no se mantiene " \
               "actualizado y con los parches de seguridad al día (ver catálogo NVD).",
  risk_owner: treatment_owner,
  inherent_likelihood: 2, inherent_impact: 4,
  inherent_rationale: "CVSS 7.5 (alto) según el NVD; probabilidad baja porque el acceso a la base de datos " \
                      "está restringido a la red interna y no expuesto directamente a internet.",
  status: :under_assessment,
  created_by: risk_manager, updated_by: risk_manager
)

puts "== Listo =="
puts "Usuarios de demo (contraseña para todos: faro1234):"
puts "  admin@arcanube-demo.test        (admin)"
puts "  marta.soler@arcanube-demo.test  (risk_manager)"
puts "  diego.ruiz@arcanube-demo.test   (treatment_owner)"
puts "  ana.torres@arcanube-demo.test   (validator)"
puts "  direccion@arcanube-demo.test    (viewer, inactivo)"
puts "Riesgos creados: #{Risk.count} · Controles: #{UnifiedControl.count} · Requisitos: #{FrameworkRequirement.count}"
