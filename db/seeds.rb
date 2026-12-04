# Datos de demostración para Faro — GRC Challenge.
# Todos los datos son ficticios. Reconstruye el estado completo del catálogo
# normativo, el crosswalk, el catálogo unificado de controles y un escenario
# de riesgos. Ejecutar con: rails db:seed (puede correrse varias veces).
require "csv"

# En Auditoría e Historial estas acciones aparecen como «Carga inicial de datos»
PaperTrail.request.whodunnit = AuditDescription::SEED_WHODUNNIT

puts "== Organización =="
organization = Organization.find_or_create_by!(name: "ArcaNube — fintech de pagos") do |o|
  o.sector = "Fintech / Medios de pago"
end

methodology_param = RiskMethodologyParam.find_or_initialize_by(organization: organization, name: "default")
methodology_param.assign_attributes(
  likelihood_scale: { "1" => "Rara", "2" => "Improbable", "3" => "Posible", "4" => "Probable", "5" => "Casi segura" },
  impact_scale: { "1" => "Insignificante", "2" => "Menor", "3" => "Moderado", "4" => "Mayor", "5" => "Catastrófico" },
  risk_level_thresholds: RiskMethodologyParam::DEFAULT_THRESHOLDS,
  # Apetito de riesgo de ArcaNube: solo el nivel Crítico exige tratamiento obligatorio.
  acceptance_criteria: "Bajo, Medio y Alto: dentro del apetito de riesgo de la organización, aceptables " \
                       "sin tratamiento obligatorio (el Medio y el Alto piden justificación documentada " \
                       "del risk_owner). Crítico: único nivel que exige tratamiento obligatorio, con plazo " \
                       "y validación formal del rol validator antes de poder cerrarse o aceptarse."
)
methodology_param.save!

puts "== Usuarios de demostración =="
DEMO_PASSWORD = "Faro#2026".freeze unless defined?(DEMO_PASSWORD)

def seed_user(email:, name:, role:, team:, organization:, active: true)
  user = User.find_or_initialize_by(email: email)
  # Contraseña recién cambiada: no caduca durante la presentación
  user.assign_attributes(name: name, role: role, team: team, organization: organization, active: active,
                         password_changed_at: Time.current)
  # Solo se reasigna si hace falta: si ya es la contraseña de demo, reasignarla
  # dispararía la validación «distinta de la actual» y rompería el seed.
  unless user.persisted? && user.valid_password?(DEMO_PASSWORD)
    user.password = DEMO_PASSWORD
    user.password_confirmation = DEMO_PASSWORD
  end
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
seed_user(email: "comite@arcanube-demo.test", name: "Comité de Riesgos", role: :viewer,
          team: "Dirección", organization: organization)
# Usuario inactivo de ejemplo: no puede iniciar sesión
seed_user(email: "direccion@arcanube-demo.test", name: "Equipo Dirección", role: :viewer,
          team: "Dirección", organization: organization, active: false)

puts "== Catálogo normativo: ISO/IEC 27001:2022 y DORA (referencias por verificar) =="
# Sincroniza con db/seed_data: actualiza lo existente y retira lo que ya no está
def normative_csv(name) = CSV.read(Rails.root.join("db/seed_data/#{name}.csv"), headers: true)

def find_requirement(framework_code, code)
  FrameworkRequirement.joins(:framework).find_by!(frameworks: { code: framework_code }, code: code)
end

normative_csv("frameworks").each do |row|
  Framework.find_or_initialize_by(code: row["code"])
           .update!(name: row["name"], version: row["version"], official_source_url: row["official_source_url"])
end

requirement_ids = normative_csv("framework_requirements").map do |row|
  requirement = FrameworkRequirement.find_or_initialize_by(framework: Framework.find_by!(code: row["framework_code"]),
                                                           code: row["code"])
  requirement.update!(title: row["title"], summary: row["summary"], domain: row["domain"])
  requirement.id
end
# Requisitos retirados (p. ej. «DORA Art.9», sustituido por sus apartados), con sus enlaces
FrameworkRequirement.where.not(id: requirement_ids).destroy_all

RequirementCrosswalk.delete_all
normative_csv("crosswalk").each do |row|
  RequirementCrosswalk.create!(
    requirement_a: find_requirement(row["requirement_a_framework"], row["requirement_a_code"]),
    requirement_b: find_requirement(row["requirement_b_framework"], row["requirement_b_code"]),
    equivalence_degree: row["equivalence_degree"], direction: row["direction"],
    justification: row["justification"], gap_notes: row["gap_notes"]
  )
end

control_codes = normative_csv("unified_controls").map do |row|
  UnifiedControl.find_or_initialize_by(code: row["code"])
                .update!(title: row["title"], description: row["description"], domain: row["domain"],
                         control_type: row["control_type"])
  row["code"]
end
UnifiedControl.where.not(code: control_codes).find_each do |control|
  next if control.destroy

  puts "  Aviso: el control #{control.code} ya no está en el catálogo pero lo usan riesgos; se conserva."
end

links = normative_csv("control_requirement_links").group_by { |row| row["control_code"] }
UnifiedControl.where(code: control_codes).find_each do |control|
  rows = links.fetch(control.code, [])
  requirement_ids = rows.map do |row|
    requirement = find_requirement(row["framework_code"], row["requirement_code"])
    ControlRequirementLink.find_or_initialize_by(unified_control: control, framework_requirement: requirement)
                          .update!(coverage: row["coverage"], coverage_note: row["coverage_note"])
    requirement.id
  end
  control.control_requirement_links.where.not(framework_requirement_id: requirement_ids).delete_all
end

puts "== Activos =="
asset_types = ["Servicio cloud", "Base de datos", "Infraestructura de pagos", "Aplicación web", "Proveedor externo",
               "Equipamiento físico", "Dominio/DNS", "Identidades y cuentas"]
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

autenticacion = Asset.find_or_create_by!(name: "Sistema de autenticación y gestión de identidades") do |a|
  a.organization = organization
  a.asset_type = asset_types["Identidades y cuentas"]
  a.owner = treatment_owner
  a.criticality = :high
  a.description = "Controla acceso a todos los sistemas."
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

puts "== Catálogo de amenazas (MAGERIT v3 / ISO 27005, por verificar) =="
Threat.load_catalog!

puts "== Riesgos de demostración =="

# Crea o actualiza: volver a ejecutar db:seed deja los controles como están aquí
def seed_control(risk, code, status:, effectiveness:)
  rc = RiskControl.find_or_initialize_by(risk: risk, unified_control: UnifiedControl.find_by!(code: code))
  rc.update!(status: status, effectiveness: effectiveness)
end

def upsert_risk(title:, **attrs)
  risk = Risk.find_or_initialize_by(title: title)
  risk.assign_attributes(attrs)
  # Sin fechas propias, la revisión sale de la evaluación (también al volver a sembrar)
  risk.reschedule_review unless attrs.key?(:next_review_date)
  risk.save!
  risk
end

r1 = upsert_risk(
  title: "Caída del proveedor cloud de pagos",
  organization: organization, asset: arca_pedidos, risk_category: :proveedores,
  threat: Threat.find_by!(name: "Caída de proveedor TIC"),
  threat_scenario: "Interrupción prolongada del proveedor de infraestructura cloud",
  vulnerability: vuln_sin_redundancia,
  description: "Una caída prolongada del proveedor cloud impide procesar pagos de los 4.000 comercios, con " \
               "impacto directo en ingresos y en las obligaciones de continuidad operativa exigidas por DORA.",
  risk_owner: risk_manager, # no la validadora: segregación de funciones
  inherent_likelihood: 4, inherent_impact: 5,
  inherent_rationale: "Basado en el historial de incidentes del proveedor (2 caídas de más de 4 horas en los " \
                      "últimos 12 meses) y en la dependencia total de ArcaPedidos para procesar pagos.",
  status: :pending_validation,
  risk_treatment_strategy: :mitigate,
  treatment_actions: "Contratar un segundo proveedor cloud (arquitectura multi-región) y automatizar el failover. " \
                     "Objetivo 3×3: con C-07 (riesgo de terceros TIC: segundo proveedor y estrategia de salida; directivo, " \
                     "efectividad media esperada) " \
                     "implementado, la probabilidad baja 1 nivel (4 → 3); C-12 ya reduce el impacto a 3.",
  treatment_owner: treatment_owner,
  treatment_deadline: 12.days.from_now.to_date,
  target_residual_likelihood: 3, target_residual_impact: 3,
  validation_status: :pending,
  created_by: risk_manager, updated_by: treatment_owner
)
seed_control(r1, "C-07", status: :planned, effectiveness: :medium)
seed_control(r1, "C-12", status: :implemented, effectiveness: :high)
r1.update!(residual_likelihood: 4, residual_impact: 3,
           residual_rationale: "El control C-12 (continuidad TIC, copias de seguridad y recuperación, de recuperación, efectividad " \
                                "alta) ya está implementado y reduce el impacto en 2 niveles (5 → 3): permite " \
                                "restablecer el procesamiento de pagos y acotar la interrupción. La probabilidad " \
                                "se mantiene en 4: la caída depende del proveedor y C-07 (segundo proveedor y estrategia de salida) " \
                                "sigue planificado.")

r2 = upsert_risk(
  title: "Acceso residual de ex-empleado",
  organization: organization, asset: autenticacion, risk_category: :acceso,
  threat: Threat.find_by!(name: "Acceso no autorizado"),
  threat_scenario: "Cuenta de ex-empleado con acceso no revocado",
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
  residual_likelihood: 2, residual_impact: 4,
  residual_rationale: "El control C-01 (identidades y derechos de acceso, preventivo, efectividad alta) ya está implementado: " \
                      "las cuentas afectadas están bloqueadas y la revisión de altas y bajas reduce la probabilidad " \
                      "en 2 niveles (4 → 2). El impacto se mantiene en 4: un acceso indebido seguiría exponiendo " \
                      "datos personales de clientes.",
  validation_status: :not_submitted,
  created_by: treatment_owner, updated_by: treatment_owner
)
seed_control(r2, "C-01", status: :implemented, effectiveness: :high)

r3 = upsert_risk(
  title: "Phishing dirigido a soporte",
  organization: organization, asset: soporte_app, risk_category: :acceso,
  threat: Threat.find_by!(name: "Phishing e ingeniería social"),
  threat_scenario: "Campaña de phishing dirigida a agentes de soporte",
  vulnerability: vuln_sin_mfa,
  description: "Un correo de phishing dirigido al equipo de soporte podría comprometer credenciales y dar acceso " \
               "no autorizado al panel de gestión de incidencias de comercios.",
  risk_owner: validator,
  inherent_likelihood: 3, inherent_impact: 3,
  inherent_rationale: "Dos intentos de phishing detectados por el proveedor de correo en el último trimestre.",
  status: :identified,
  created_by: validator, updated_by: validator
)

r4 = upsert_risk(
  title: "Fuga de datos de clientes",
  organization: organization, asset: clientes_db, risk_category: :datos,
  threat: Threat.find_by!(name: "Acceso no autorizado"),
  threat_scenario: "Acceso no autorizado a datos de pedidos",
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
  residual_likelihood: 1, residual_impact: 3,
  residual_rationale: "El control C-01 (identidades y derechos de acceso, preventivo, efectividad media) ya está implementado, " \
                      "con revisión automatizada de los accesos a la base de datos, y reduce la probabilidad en " \
                      "1 nivel (2 → 1). El impacto se mantiene en 3: si el acceso indebido llega a producirse, " \
                      "los datos expuestos son los mismos y ningún control correctivo lo limita.",
  validation_status: :approved,
  validation_evidence: "Informe de la revisión automatizada de logs de las últimas 4 semanas, sin accesos " \
                       "fuera de horario sin justificar.",
  validated_by: validator, validated_at: 2.days.ago,
  # Residual Bajo (1x3): próxima revisión a los 12 meses (docs/metodologia-riesgo.md, §7)
  last_review_date: 2.days.ago.to_date, next_review_date: 2.days.ago.to_date + 12.months,
  created_by: treatment_owner, updated_by: validator
)
seed_control(r4, "C-01", status: :implemented, effectiveness: :medium)

r5 = upsert_risk(
  title: "Fallo no detectado en copia de seguridad",
  organization: organization, asset: proveedor_pagos, risk_category: :continuidad,
  threat: Threat.find_by!(name: "Pérdida o corrupción de información"),
  threat_scenario: "Corrupción silenciosa de copias de seguridad",
  vulnerability: vuln_sin_pruebas_restauracion,
  description: "Las copias de seguridad del proveedor de pagos podrían estar corruptas sin que nadie lo detecte " \
               "hasta el momento de una restauración real, comprometiendo la recuperación ante un incidente.",
  risk_owner: risk_manager,
  inherent_likelihood: 3, inherent_impact: 4,
  inherent_rationale: "No existen pruebas de restauración documentadas en los últimos 6 meses.",
  status: :treatment_planned,
  risk_treatment_strategy: :mitigate,
  treatment_actions: "Programar pruebas trimestrales de restauración de copias de seguridad con evidencia documentada. " \
                     "Objetivo 3×2: con C-12 (continuidad TIC, copias de seguridad y recuperación, de recuperación, efectividad alta " \
                     "esperada) implementado, el impacto baja 2 niveles (4 → 2). La probabilidad de corrupción " \
                     "se mantiene en 3, porque ningún control preventivo, detectivo o directivo la reduce.",
  treatment_owner: treatment_owner,
  treatment_deadline: 20.days.from_now.to_date,
  target_residual_likelihood: 3, target_residual_impact: 2,
  residual_likelihood: 3, residual_impact: 4,
  residual_rationale: "Igual al inherente: el único control asociado, C-12 (continuidad TIC, copias de seguridad y recuperación), " \
                      "sigue planificado y todavía no reduce el riesgo. Se reevaluará tras la primera prueba de " \
                      "restauración.",
  created_by: risk_manager, updated_by: risk_manager
)
seed_control(r5, "C-12", status: :planned, effectiveness: :high) # efectividad esperada

r6 = upsert_risk(
  title: "Inyección SQL en el módulo de autenticación de la base de datos",
  organization: organization, asset: clientes_db, risk_category: :datos,
  threat: Threat.find_by!(name: "Explotación de vulnerabilidades de software"),
  threat_scenario: "Explotación de una vulnerabilidad conocida de inyección SQL para eludir la autenticación",
  vulnerability: Vulnerability.find_by!(cve_id: "CVE-2001-1379"),
  description: "El motor PostgreSQL que da soporte a la base de datos de clientes podría verse afectado por " \
               "vulnerabilidades de inyección SQL conocidas en módulos de autenticación si no se mantiene " \
               "actualizado y con los parches de seguridad al día (ver catálogo NVD).",
  risk_owner: treatment_owner,
  inherent_likelihood: 3, inherent_impact: 4,
  inherent_rationale: "CVSS 7.5 (alto) según el NVD, con técnica de explotación pública: sin considerar ningún " \
                      "control, la explotación es posible (3). La restricción del acceso a la red interna no se " \
                      "cuenta aquí: figura como control existente C-01 y se refleja en el residual.",
  status: :under_assessment,
  residual_likelihood: 2, residual_impact: 4,
  residual_rationale: "El acceso a la base de datos ya está restringido a la red interna (control existente C-01, " \
                      "preventivo, efectividad media), lo que reduce la probabilidad en 1 nivel (3 → 2). El impacto " \
                      "se mantiene en 4: si la inyección prospera, expone toda la base de datos de clientes.",
  created_by: risk_manager, updated_by: risk_manager
)
# Acceso a la base de datos restringido a la red interna, ya vigente antes del análisis
seed_control(r6, "C-01", status: :existing, effectiveness: :medium)

puts "== Listo =="
puts "Usuarios de demo (contraseña para todos: Faro#2026):"
puts "  admin@arcanube-demo.test        (admin)"
puts "  marta.soler@arcanube-demo.test  (risk_manager)"
puts "  diego.ruiz@arcanube-demo.test   (treatment_owner)"
puts "  ana.torres@arcanube-demo.test   (validator)"
puts "  comite@arcanube-demo.test       (viewer)"
puts "  direccion@arcanube-demo.test    (viewer, inactivo: no puede iniciar sesión)"
puts "Riesgos creados: #{Risk.count} · Controles: #{UnifiedControl.count} · Requisitos: #{FrameworkRequirement.count}"
