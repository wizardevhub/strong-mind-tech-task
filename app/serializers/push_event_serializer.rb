class PushEventSerializer
  def self.render(event)
    {
      id: event.id,
      github_event_id: event.github_event_id,
      repository_id: event.repository_id,
      push_id: event.push_id,
      ref: event.ref,
      head: event.head,
      before: event.before,
      actor: event.github_user&.login,
      repository: event.github_repository&.full_name,
      event_created_at: event.event_created_at,
      ingested_at: event.ingested_at
    }
  end
end
