# The RBS collection already types these ActiveStorage models; generating them too
# declares `record` and `attachments` twice, which Steep 2.2 refuses.
RbsRails.configure do |config|
  config.ignore_model_if { |klass| %w[ActiveStorage::Attachment ActiveStorage::Blob].include?(klass.name) }
end
