# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.SearchFunctions do
  @moduledoc """
  The functions a search of the shop is made with, in the database: `mishka_commerce_words` writes the words a product is
  found by, `mishka_commerce_query` what a visitor asks of them (ADR 0048).

  `mix ash.codegen` writes them into a migration of the host, as it does an extension of Postgres: Commerce declares this
  module in its application env (`postgres_extensions`), and a host's repo takes every declared one
  (`MishkaCmsCore.Runtime.Handlers.BootHandler.postgres_extensions/2`). A server needs nothing more than PostgreSQL 17.

  | Function | What it does |
  |---|---|
  | `mishka_commerce_fold` | one spelling for what people write in several: accents, capitals, vowel marks, alef, ye, kaf, tatweel, digits |
  | `mishka_commerce_stems` | the stems of the words, in a language Postgres knows |
  | `mishka_commerce_runs` | the words, and the stretches of a script that puts no space between them |
  | `mishka_commerce_lexemes` | what is kept of a text: words, their endings from the third last letter on, stems, and three letters from each place on of a script without spaces |
  | `mishka_commerce_words` | the same for a name and a text, a word of the name marked `^` |
  | `mishka_commerce_word` | one typed word, as a question to those |
  | `mishka_commerce_query` | a whole search, as `MishkaCommerce.Storefront.Terms.query/2` tells it |

  An ending is kept with a `~`, so the start of an ending is any part of a word, and one index and one operator answer all.
  A place is `all`, `name`, `text`, or `called`: a name that has the word itself and not only as a part.

  A change here is a new version: raise `latest_version`, let `install/1` write what changed for the version before, and write
  the index of `MishkaCommerce.Catalogue.ProductText` again.
  """

  use AshPostgres.CustomExtension, name: "mishka_commerce_search", latest_version: 1

  # Thai and Lao, Myanmar, Khmer, kana, Han, Hangul.
  @unspaced "\\u0E00-\\u0EFF\\u1000-\\u109F\\u1780-\\u17FF\\u3040-\\u30FF\\u31F0-\\u31FF\\u3400-\\u4DBF\\u4E00-\\u9FFF\\uAC00-\\uD7AF\\uF900-\\uFAFF\\U00020000-\\U0003FFFF"

  # What stands on a letter: accents, Hebrew points, Arabic vowels, tatweel, and signs that only turn or join a line.
  @marks "\\u0300-\\u036F\\u0591-\\u05BD\\u05BF\\u05C1-\\u05C2\\u05C4-\\u05C5\\u05C7\\u0610-\\u061A\\u0640" <>
           "\\u064B-\\u065F\\u0670\\u06D6-\\u06DC\\u06DF-\\u06E4\\u06E7-\\u06E8\\u06EA-\\u06ED\\u00AD\\u200B\\u200D-\\u200F\\u202A-\\u202E\\u2060-\\u2069\\uFEFF"

  @letters "ىیےکةہھەٱıøłđς٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹"
  @as "يييكههههاioldσ01234567890123456789"

  @stems [
    {"ar", "arabic"},
    {"hy", "armenian"},
    {"eu", "basque"},
    {"ca", "catalan"},
    {"da", "danish"},
    {"nl", "dutch"},
    {"en", "english"},
    {"fi", "finnish"},
    {"fr", "french"},
    {"de", "german"},
    {"el", "greek"},
    {"hi", "hindi"},
    {"hu", "hungarian"},
    {"id", "indonesian"},
    {"ga", "irish"},
    {"it", "italian"},
    {"lt", "lithuanian"},
    {"ne", "nepali"},
    {"no", "norwegian"},
    {"nb", "norwegian"},
    {"nn", "norwegian"},
    {"pt", "portuguese"},
    {"ro", "romanian"},
    {"ru", "russian"},
    {"sr", "serbian"},
    {"es", "spanish"},
    {"sv", "swedish"},
    {"ta", "tamil"},
    {"tr", "turkish"},
    {"yi", "yiddish"}
  ]

  @functions [
    "mishka_commerce_query(jsonb, text[], text)",
    "mishka_commerce_word(text, text[], text)",
    "mishka_commerce_words(text, text, text, text)",
    "mishka_commerce_lexemes(text, text, text)",
    "mishka_commerce_runs(text)",
    "mishka_commerce_stems(text, text)",
    "mishka_commerce_fold(text)"
  ]

  @doc "The migration lines that write the functions."
  @impl true
  @spec install(non_neg_integer()) :: String.t()
  def install(0) do
    Enum.map_join(
      [fold(), stems_of(), runs(), lexemes(), words(), word(), query()],
      "\n",
      &"execute(#{inspect(&1, printable_limit: :infinity)})"
    )
  end

  @doc "The migration lines that take them away. The index that uses them is gone by then."
  @impl true
  @spec uninstall(non_neg_integer()) :: String.t()
  def uninstall(_version),
    do: Enum.map_join(@functions, "\n", &"execute(\"DROP FUNCTION IF EXISTS #{&1}\")")

  defp stems do
    Enum.map_join(@stems, "\n    ", fn {language, dictionary} ->
      "WHEN '#{language}' THEN to_tsvector('pg_catalog.#{dictionary}', folded)"
    end)
  end

  defp fold do
    """
    CREATE OR REPLACE FUNCTION mishka_commerce_fold(said text) RETURNS text
    LANGUAGE sql IMMUTABLE PARALLEL SAFE BEGIN ATOMIC
      SELECT translate(
        replace(replace(replace(replace(
          lower(normalize(regexp_replace(normalize(said, NFKD), '[#{@marks}]', '', 'g'), NFKC) COLLATE pg_c_utf8),
          'ß', 'ss'), 'æ', 'ae'), 'œ', 'oe'), U&'\\200C', ' '),
        '#{@letters}', '#{@as}');
    END
    """
  end

  defp stems_of do
    """
    CREATE OR REPLACE FUNCTION mishka_commerce_stems(language text, folded text) RETURNS tsvector
    LANGUAGE sql IMMUTABLE PARALLEL SAFE BEGIN ATOMIC
      SELECT CASE split_part(lower(language), '-', 1)
        #{stems()}
        ELSE ''::tsvector END;
    END
    """
  end

  defp runs do
    """
    CREATE OR REPLACE FUNCTION mishka_commerce_runs(folded text) RETURNS SETOF text
    LANGUAGE sql IMMUTABLE PARALLEL SAFE BEGIN ATOMIC
      SELECT m[1] FROM regexp_matches(folded COLLATE pg_c_utf8, '([#{@unspaced}]+|[^#{@unspaced}[:space:][:punct:]]+)', 'g') AS m;
    END
    """
  end

  defp lexemes do
    """
    CREATE OR REPLACE FUNCTION mishka_commerce_lexemes(language text, said text, mark text) RETURNS text[]
    LANGUAGE plpgsql IMMUTABLE PARALLEL SAFE SET search_path FROM CURRENT AS $$
    DECLARE folded text := mishka_commerce_fold(coalesce(said, ''));
    BEGIN
      RETURN array(
        SELECT mark || CASE WHEN grams THEN substr(run, start, 3) WHEN start = 1 THEN run ELSE '~' || substr(run, start) END
        FROM (
          SELECT left(run, CASE WHEN grams THEN length(run) ELSE 60 END) AS run, grams
          FROM (SELECT run, run ~ '^[#{@unspaced}]' AS grams FROM (SELECT DISTINCT run FROM mishka_commerce_runs(folded) run OFFSET 0) a OFFSET 0) b
        ) runs, generate_series(1, CASE WHEN grams THEN length(run) ELSE greatest(length(run) - 2, 1) END) AS start
        UNION ALL SELECT mark || unnest(tsvector_to_array(mishka_commerce_stems(language, folded)))
      );
    END $$
    """
  end

  defp words do
    """
    CREATE OR REPLACE FUNCTION mishka_commerce_words(language text, name text, tagline text, description text) RETURNS tsvector
    LANGUAGE sql IMMUTABLE PARALLEL SAFE COST 10000 BEGIN ATOMIC
      SELECT array_to_tsvector(mishka_commerce_lexemes(language, name, '^') || mishka_commerce_lexemes(language, coalesce(tagline, '') || ' ' || coalesce(description, ''), ''));
    END
    """
  end

  defp word do
    """
    CREATE OR REPLACE FUNCTION mishka_commerce_word(typed text, languages text[], place text) RETURNS tsquery
    LANGUAGE plpgsql IMMUTABLE PARALLEL SAFE SET search_path FROM CURRENT AS $$
    DECLARE
      marks text[] := CASE place WHEN 'all' THEN ARRAY['', '^'] WHEN 'text' THEN ARRAY[''] ELSE ARRAY['^'] END;
      runs text[] := array(SELECT mishka_commerce_runs(mishka_commerce_fold(typed)));
      run text; bare text; part tsquery; found tsquery;
    BEGIN
      FOREACH run IN ARRAY runs LOOP
        IF run ~ '^[#{@unspaced}]' THEN
          SELECT string_agg(one, ' | ')::tsquery INTO part FROM (
            SELECT '(' || string_agg(format('%L:*', mark || substr(run, i, 3)), ' & ') || ')' AS one
            FROM unnest(marks) mark, generate_series(1, greatest(length(run) - 2, 1)) i GROUP BY mark
          ) ways;
        ELSIF cardinality(runs) > 1 AND run IN ('ها', 'هاي', 'هايي') THEN CONTINUE;
        ELSE
          run := left(run, 60);
          bare := regexp_replace(regexp_replace(run, '^[وبكف]?ال(?=..)|^لل(?=..)', ''), '(?<=...)(ها|هاي)$', '');
          SELECT string_agg(DISTINCT format('%L%s', mark || one, stars), ' | ')::tsquery INTO part FROM (
            SELECT run AS one, ':*' AS stars
            UNION ALL SELECT bare, ':*'
            UNION ALL SELECT '~' || run, ':*' WHERE length(run) > 2 AND place <> 'called'
            UNION ALL SELECT s, '' FROM unnest(languages) l, unnest(tsvector_to_array(mishka_commerce_stems(l, run))) s
          ) ways, unnest(marks) mark;
        END IF;
        found := coalesce(found && part, found, part);
      END LOOP;
      RETURN found;
    END $$
    """
  end

  defp query do
    """
    CREATE OR REPLACE FUNCTION mishka_commerce_query(asked jsonb, languages text[], place text) RETURNS tsquery
    LANGUAGE plpgsql IMMUTABLE PARALLEL SAFE SET search_path FROM CURRENT AS $$
    DECLARE
      same jsonb; phrase jsonb; typed text; word tsquery; whole tsquery; either tsquery; found tsquery;
    BEGIN
      FOR same IN SELECT jsonb_array_elements(asked) LOOP
        either := NULL;
        FOR phrase IN SELECT jsonb_array_elements(same) LOOP
          whole := NULL;
          FOR typed IN SELECT jsonb_array_elements_text(phrase) LOOP
            word := mishka_commerce_word(typed, languages, place);
            whole := coalesce(whole && word, whole, word);
          END LOOP;
          either := coalesce(either || whole, either, whole);
        END LOOP;
        found := coalesce(found && either, found, either);
      END LOOP;
      RETURN found;
    END $$
    """
  end
end
