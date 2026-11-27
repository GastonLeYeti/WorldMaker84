# The only way to show an account to another user (table members, invitations,
# consolidated sheets, planning). Explicit allow-list: pseudo and readable
# identifier. The e-mail address and every authentication attribute are never
# part of it.
class PublicAccountProjection
  # Entries of the projected Hash, in order. Adding one is a deliberate,
  # reviewed decision (it becomes visible to every other member).
  PUBLIC_ATTRIBUTES = %i[pseudo readable_id].freeze

  # Projects one account (Hash) or a collection of accounts (Array, in order).
  def self.call(subject)
    return subject.map { |account| project(account) } if collection?(subject)

    project(subject)
  end

  def self.collection?(subject)
    subject.respond_to?(:to_ary) || subject.is_a?(ActiveRecord::Relation)
  end
  private_class_method :collection?

  def self.project(account)
    PUBLIC_ATTRIBUTES.index_with { |attribute| account.public_send(attribute) }
  end
  private_class_method :project
end
