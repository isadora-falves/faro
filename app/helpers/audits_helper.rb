module AuditsHelper
  # Frase de AuditDescription como HTML seguro: todo el texto se escapa
  def audit_sentence(description)
    safe_join(description.pieces.map { |piece| piece.is_a?(AuditDescription::LongText) ? audit_long_text(piece) : piece })
  end

  # Texto largo: el inicio y un «ver más» que despliega el texto completo
  def audit_long_text(long_text)
    return "«#{long_text.text}»" unless long_text.long?

    full = tag.span("«#{long_text.text}»", class: "block mt-1 text-ink")
    safe_join(["«#{long_text.short}» ",
               tag.details(safe_join([tag.summary("ver más", class: "inline cursor-pointer text-accent text-xs"), full]),
                           class: "inline")])
  end

  # Datos tal como los guarda PaperTrail, para quien necesite auditar el detalle
  def audit_technical_changes(version)
    changes = version.changeset.presence ||
              (version.object.present? ? PaperTrail.serializer.load(version.object).transform_values { |v| [v, nil] } : {})
    changes.map { |field, (from, to)| "#{field}: #{from.inspect} → #{to.inspect}" }
  end
end
