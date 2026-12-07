# frozen_string_literal: true

RSpec.describe ActiveRecord::ConnectionAdapters::Clickhouse::Statement::FormatManager do
  subject(:formatted_sql) { described_class.new(sql, format: 'JSONCompactEachRowWithNamesAndTypes').apply }

  context 'with a SELECT' do
    let(:sql) { '/*application:Test*/ SELECT 1' }

    it 'appends the format' do
      expect(formatted_sql).to eq('/*application:Test*/ SELECT 1 FORMAT JSONCompactEachRowWithNamesAndTypes')
    end
  end

  [
    'INSERT INTO t (a) VALUES (1)',
    'CREATE TABLE t (a Int8) ENGINE = Memory',
    'ALTER TABLE t DELETE WHERE a = 1',
    'DROP TABLE t',
    'RENAME TABLE t TO u',
    'DELETE FROM t WHERE a = 1',
    'SYSTEM FLUSH LOGS',
    'OPTIMIZE TABLE t FINAL',
  ].each do |statement|
    [
      statement,
      "/*application:Test*/ #{statement}",
      "/* first */ /* second */\n#{statement}",
      "-- a comment\n#{statement}",
    ].each do |sql_with_comments|
      context "with #{sql_with_comments.inspect}" do
        let(:sql) { sql_with_comments }

        it 'does not append a format' do
          expect(formatted_sql).to eq(sql_with_comments)
        end
      end
    end
  end

  context 'when the query log comment is prepended to a schema migration insert', :migrations do
    around do |example|
      transformers = ActiveRecord.query_transformers.dup
      prepend_comment = ActiveRecord::QueryLogs.prepend_comment
      taggings = ActiveRecord::QueryLogs.taggings
      tags = ActiveRecord::QueryLogs.tags

      ActiveRecord.query_transformers << ActiveRecord::QueryLogs
      ActiveRecord::QueryLogs.prepend_comment = true
      ActiveRecord::QueryLogs.taggings = taggings.merge(application: 'Test')
      ActiveRecord::QueryLogs.tags = [:application]

      example.run
    ensure
      ActiveRecord.query_transformers.replace(transformers)
      ActiveRecord::QueryLogs.prepend_comment = prepend_comment
      ActiveRecord::QueryLogs.taggings = taggings
      ActiveRecord::QueryLogs.tags = tags
    end

    let(:schema_migration) { ActiveRecord::Base.connection.schema_migration }

    it 'records the version' do
      schema_migration.create_table
      schema_migration.create_version('20240101000000')

      expect(schema_migration.versions).to include('20240101000000')
    end
  end
end
