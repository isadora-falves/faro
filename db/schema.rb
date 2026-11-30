# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.1].define(version: 2026_11_30_104412) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "asset_types", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_asset_types_on_name", unique: true
  end

  create_table "assets", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "asset_type_id", null: false
    t.bigint "owner_id"
    t.string "name", null: false
    t.text "description"
    t.integer "criticality", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["asset_type_id"], name: "index_assets_on_asset_type_id"
    t.index ["organization_id"], name: "index_assets_on_organization_id"
    t.index ["owner_id"], name: "index_assets_on_owner_id"
  end

  create_table "control_requirement_links", force: :cascade do |t|
    t.bigint "unified_control_id", null: false
    t.bigint "framework_requirement_id", null: false
    t.text "coverage_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "coverage", default: 0, null: false
    t.index ["framework_requirement_id"], name: "index_control_requirement_links_on_framework_requirement_id"
    t.index ["unified_control_id", "framework_requirement_id"], name: "index_control_requirement_links_unique", unique: true
    t.index ["unified_control_id"], name: "index_control_requirement_links_on_unified_control_id"
  end

  create_table "framework_requirements", force: :cascade do |t|
    t.bigint "framework_id", null: false
    t.string "code", null: false
    t.string "title", null: false
    t.text "summary", null: false
    t.string "domain"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["framework_id", "code"], name: "index_framework_requirements_on_framework_id_and_code", unique: true
    t.index ["framework_id"], name: "index_framework_requirements_on_framework_id"
  end

  create_table "frameworks", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.string "version"
    t.text "description"
    t.string "official_source_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_frameworks_on_code", unique: true
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "risk_id", null: false
    t.integer "kind", null: false
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["risk_id"], name: "index_notifications_on_risk_id"
    t.index ["user_id", "read_at"], name: "index_notifications_on_user_id_and_read_at"
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "organizations", force: :cascade do |t|
    t.string "name", null: false
    t.string "sector"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "requirement_crosswalks", force: :cascade do |t|
    t.bigint "requirement_a_id", null: false
    t.bigint "requirement_b_id", null: false
    t.integer "equivalence_degree", null: false
    t.text "justification", null: false
    t.text "gap_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "direction", default: 0, null: false
    t.index ["requirement_a_id"], name: "index_requirement_crosswalks_on_requirement_a_id"
    t.index ["requirement_b_id"], name: "index_requirement_crosswalks_on_requirement_b_id"
  end

  create_table "risk_controls", force: :cascade do |t|
    t.bigint "risk_id", null: false
    t.bigint "unified_control_id", null: false
    t.integer "effectiveness", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["risk_id", "unified_control_id"], name: "index_risk_controls_unique", unique: true
    t.index ["risk_id"], name: "index_risk_controls_on_risk_id"
    t.index ["unified_control_id"], name: "index_risk_controls_on_unified_control_id"
  end

  create_table "risk_methodology_params", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "name", default: "default", null: false
    t.jsonb "likelihood_scale", default: {}, null: false
    t.jsonb "impact_scale", default: {}, null: false
    t.jsonb "risk_level_thresholds", default: {}, null: false
    t.text "acceptance_criteria"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id"], name: "index_risk_methodology_params_on_organization_id"
  end

  create_table "risks", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "asset_id", null: false
    t.string "risk_code", null: false
    t.integer "risk_category", null: false
    t.text "threat_scenario"
    t.string "title", null: false
    t.text "description", null: false
    t.bigint "risk_owner_id", null: false
    t.integer "inherent_likelihood", null: false
    t.integer "inherent_impact", null: false
    t.virtual "inherent_risk_score", type: :integer, as: "(inherent_likelihood * inherent_impact)", stored: true
    t.integer "inherent_risk_level"
    t.text "inherent_rationale"
    t.integer "residual_likelihood"
    t.integer "residual_impact"
    t.virtual "residual_risk_score", type: :integer, as: "(residual_likelihood * residual_impact)", stored: true
    t.integer "residual_risk_level"
    t.text "residual_rationale"
    t.integer "risk_treatment_strategy"
    t.text "treatment_actions"
    t.bigint "treatment_owner_id"
    t.date "treatment_deadline"
    t.bigint "acceptance_owner_id"
    t.integer "target_residual_likelihood"
    t.integer "target_residual_impact"
    t.virtual "target_residual_score", type: :integer, as: "(target_residual_likelihood * target_residual_impact)", stored: true
    t.integer "status", default: 0, null: false
    t.integer "validation_status", default: 0, null: false
    t.text "validation_evidence"
    t.bigint "validated_by_id"
    t.datetime "validated_at"
    t.date "last_review_date"
    t.date "next_review_date"
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "vulnerability_id", null: false
    t.bigint "threat_id", null: false
    t.datetime "archived_at"
    t.bigint "archived_by_id"
    t.text "archive_reason"
    t.index ["acceptance_owner_id"], name: "index_risks_on_acceptance_owner_id"
    t.index ["archived_at"], name: "index_risks_on_archived_at"
    t.index ["archived_by_id"], name: "index_risks_on_archived_by_id"
    t.index ["asset_id"], name: "index_risks_on_asset_id"
    t.index ["created_by_id"], name: "index_risks_on_created_by_id"
    t.index ["organization_id"], name: "index_risks_on_organization_id"
    t.index ["risk_category"], name: "index_risks_on_risk_category"
    t.index ["risk_code"], name: "index_risks_on_risk_code", unique: true
    t.index ["risk_owner_id"], name: "index_risks_on_risk_owner_id"
    t.index ["status"], name: "index_risks_on_status"
    t.index ["threat_id"], name: "index_risks_on_threat_id"
    t.index ["treatment_owner_id"], name: "index_risks_on_treatment_owner_id"
    t.index ["updated_by_id"], name: "index_risks_on_updated_by_id"
    t.index ["validated_by_id"], name: "index_risks_on_validated_by_id"
    t.index ["vulnerability_id"], name: "index_risks_on_vulnerability_id"
  end

  create_table "threats", force: :cascade do |t|
    t.string "name", null: false
    t.integer "origin", null: false
    t.string "reference"
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_threats_on_name", unique: true
  end

  create_table "unified_controls", force: :cascade do |t|
    t.string "code", null: false
    t.string "title", null: false
    t.text "description", null: false
    t.string "domain"
    t.integer "control_type", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_unified_controls_on_code", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.string "name", null: false
    t.integer "role", default: 4, null: false
    t.string "team"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "organization_id"
    t.integer "failed_attempts", default: 0, null: false
    t.string "unlock_token"
    t.datetime "locked_at"
    t.datetime "password_changed_at"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["organization_id"], name: "index_users_on_organization_id"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["unlock_token"], name: "index_users_on_unlock_token", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.string "whodunnit"
    t.datetime "created_at"
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.string "event", null: false
    t.text "object"
    t.text "object_changes"
    t.bigint "risk_id"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
    t.index ["risk_id"], name: "index_versions_on_risk_id"
  end

  create_table "vulnerabilities", force: :cascade do |t|
    t.string "cve_id"
    t.string "title", null: false
    t.text "description", null: false
    t.string "source", default: "NVD", null: false
    t.decimal "cvss_score", precision: 3, scale: 1
    t.integer "severity", default: 0, null: false
    t.date "published_on"
    t.string "reference_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cve_id"], name: "index_vulnerabilities_on_cve_id", unique: true
  end

  add_foreign_key "assets", "asset_types"
  add_foreign_key "assets", "organizations"
  add_foreign_key "assets", "users", column: "owner_id"
  add_foreign_key "control_requirement_links", "framework_requirements"
  add_foreign_key "control_requirement_links", "unified_controls"
  add_foreign_key "framework_requirements", "frameworks"
  add_foreign_key "notifications", "risks", on_delete: :cascade
  add_foreign_key "notifications", "users"
  add_foreign_key "requirement_crosswalks", "framework_requirements", column: "requirement_a_id"
  add_foreign_key "requirement_crosswalks", "framework_requirements", column: "requirement_b_id"
  add_foreign_key "risk_controls", "risks"
  add_foreign_key "risk_controls", "unified_controls"
  add_foreign_key "risk_methodology_params", "organizations"
  add_foreign_key "risks", "assets"
  add_foreign_key "risks", "organizations"
  add_foreign_key "risks", "threats"
  add_foreign_key "risks", "users", column: "acceptance_owner_id"
  add_foreign_key "risks", "users", column: "archived_by_id"
  add_foreign_key "risks", "users", column: "created_by_id"
  add_foreign_key "risks", "users", column: "risk_owner_id"
  add_foreign_key "risks", "users", column: "treatment_owner_id"
  add_foreign_key "risks", "users", column: "updated_by_id"
  add_foreign_key "risks", "users", column: "validated_by_id"
  add_foreign_key "risks", "vulnerabilities"
  add_foreign_key "users", "organizations"
end
