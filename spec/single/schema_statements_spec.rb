# frozen_string_literal: true

RSpec.describe 'ActiveRecord::ConnectionAdapters::Clickhouse::SchemaStatements' do
  let(:connection) { ActiveRecord::Base.connection }

  describe '#execute' do
    it 'returns the parsed default format' do
      expect(connection.execute('SELECT 1 AS x')['data']).to eq([[1]])
    end

    it 'sends the statement without a FORMAT clause when format is nil' do
      expect(connection.execute('SELECT 1 AS x', nil, format: nil)).to eq("1\n")
    end

    it 'applies the requested format' do
      expect(connection.execute('SELECT 1 AS x', nil, format: 'CSV')).to eq("1\n")
    end

    it 'applies the settings to the request' do
      result = connection.execute("SELECT getSetting('max_threads') AS x", nil, settings: { max_threads: 3 })

      expect(result['data']).to eq([[3]])
    end

    it 'restores the default format after the call' do
      connection.execute('SELECT 1 AS x', nil, format: nil)

      expect(connection.execute('SELECT 1 AS x')).to be_a(Hash)
    end
  end

  describe '#truncate_tables' do
    before do
      connection.execute('CREATE TABLE truncate_test (id UInt64, name String) ENGINE = MergeTree ORDER BY id')
    end

    after do
      connection.execute('DROP DICTIONARY IF EXISTS truncate_test_dict')
      connection.execute('DROP TABLE IF EXISTS truncate_test')
      connection.execute('DROP TABLE IF EXISTS truncate_test2')
      connection.execute('DROP VIEW IF EXISTS truncate_test_view')
    end

    it 'truncates multiple tables' do
      connection.execute('CREATE TABLE truncate_test2 (id UInt64, value Int32) ENGINE = MergeTree ORDER BY id')
      connection.insert("INSERT INTO truncate_test (id, name) VALUES (1, 'Alice'), (2, 'Bob')")
      connection.insert("INSERT INTO truncate_test2 (id, value) VALUES (1, 100), (2, 200)")

      expect(connection.select_value('SELECT count() FROM truncate_test').to_i).to eq(2)
      expect(connection.select_value('SELECT count() FROM truncate_test2').to_i).to eq(2)

      connection.truncate_tables('truncate_test', 'truncate_test2')

      expect(connection.select_value('SELECT count() FROM truncate_test').to_i).to eq(0)
      expect(connection.select_value('SELECT count() FROM truncate_test2').to_i).to eq(0)
    end

    it 'skips tables with unsupported engines' do
      connection.execute('CREATE VIEW truncate_test_view AS SELECT * FROM truncate_test')
      connection.execute(<<~SQL)
        CREATE DICTIONARY truncate_test_dict (
          id UInt64,
          name String
        )
        PRIMARY KEY id
        SOURCE(CLICKHOUSE(TABLE 'truncate_test'))
        LIFETIME(MIN 0 MAX 0)
        LAYOUT(FLAT())
      SQL
      connection.insert("INSERT INTO truncate_test (id, name) VALUES (1, 'Alice')")

      expect { connection.truncate_tables(*connection.tables) }.not_to raise_error

      expect(connection.select_value('SELECT count() FROM truncate_test').to_i).to eq(0)
    end
  end
end
