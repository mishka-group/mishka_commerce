# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Helpers.Follow do
  @moduledoc """
  The trigger that has `MishkaCommerce.Custom.FieldValue` follow the `custom` of a table, as the statement its resource gives the
  migrations:

      custom_statements do
        statement :custom_fields do
          up Follow.up("mishka_commerce_products", :product)
          down Follow.down("mishka_commerce_products")
        end
      end

  Each table has a function of its own, so no table waits for another in a migration. A text in several languages is one line
  for each.
  """

  @moments [
    {"insert", "INSERT", "NEW.custom <> '{}'::jsonb"},
    {"update", "UPDATE OF custom", "NEW.custom IS DISTINCT FROM OLD.custom"},
    {"delete", "DELETE", "OLD.custom <> '{}'::jsonb"}
  ]

  @doc "The function and its triggers on `table`, whose rows are a `record` of `MishkaCommerce.Custom.Field.records/0`."
  @spec up(String.t(), atom()) :: String.t()
  def up(table, record) do
    """
    DO $all$
    BEGIN

    CREATE FUNCTION #{table}_keep_fields() RETURNS trigger LANGUAGE plpgsql AS $keep$
    BEGIN
      IF TG_OP <> 'INSERT' THEN
        DELETE FROM mishka_commerce_field_values WHERE record_id = OLD.id;
      END IF;

      IF TG_OP <> 'DELETE' THEN
        INSERT INTO mishka_commerce_field_values (site_id, field_id, record_id, words, number)
        SELECT NEW.site_id, f.id, NEW.id,
          left(lower(CASE
            WHEN f.sorts_as = 'number' THEN NULL
            WHEN jsonb_typeof(v.value) = 'object' THEN
              (SELECT string_agg(said.value, chr(10) ORDER BY said.key) FROM jsonb_each_text(v.value) said)
            ELSE v.value #>> '{}'
          END), 300),
          CASE WHEN f.sorts_as = 'number' AND coalesce(v.value ->> 'amount', v.value #>> '{}') ~ '^-?[0-9]+([.][0-9]+)?$'
            THEN coalesce(v.value ->> 'amount', v.value #>> '{}')::numeric END
        FROM jsonb_each(NEW.custom) v
        JOIN mishka_commerce_fields f
          ON f.site_id = NEW.site_id AND f.record = '#{record}' AND f.key = v.key
        WHERE jsonb_typeof(v.value) <> 'null';
      END IF;

      RETURN NULL;
    END
    $keep$;

    #{Enum.map_join(@moments, "\n", &trigger(&1, table))}
    END
    $all$
    """
  end

  defp trigger({name, moment, matters}, table) do
    """
    CREATE TRIGGER #{table}_fields_#{name} AFTER #{moment} ON #{table}
    FOR EACH ROW WHEN (#{matters})
    EXECUTE FUNCTION #{table}_keep_fields();
    """
  end

  @doc "Takes both away."
  @spec down(String.t()) :: String.t()
  def down(table), do: "DROP FUNCTION IF EXISTS #{table}_keep_fields() CASCADE"
end
