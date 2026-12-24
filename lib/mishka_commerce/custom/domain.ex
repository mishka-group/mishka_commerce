# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Domain do
  @moduledoc """
  The custom area's part of the domain (`MishkaCommerce`): the custom fields of a store, its record types and their records, and
  its rules.

  Fields need `admin:dashboard:commerce:extend`, rules `admin:dashboard:commerce:settings`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Custom.Field do
      define :list_fields, action: :read
      define :get_field, action: :read, get_by: [:id]
      define :add_field, action: :add
      define :update_field, action: :update
      define :move_field, action: :move_to, args: [:to]
      define :archive_field, action: :archive
      define :restore_field, action: :restore
      define :erase_field, action: :erase
    end

    resource MishkaCommerce.Custom.FieldValue

    resource MishkaCommerce.Custom.RecordType do
      define :list_record_types, action: :read
      define :get_record_type, action: :read, get_by: [:id]
      define :add_record_type, action: :add
      define :update_record_type, action: :update
      define :archive_record_type, action: :archive
      define :restore_record_type, action: :restore
    end

    resource MishkaCommerce.Custom.TypeRecord do
      define :list_type_records, action: :read
      define :get_type_record, action: :read, get_by: [:id]
      define :add_type_record, action: :add
      define :update_type_record, action: :update
      define :archive_type_record, action: :archive
      define :restore_type_record, action: :restore
    end

    resource MishkaCommerce.Custom.FieldsForm
    resource MishkaCommerce.Custom.LookAt

    resource MishkaCommerce.Custom.Rule do
      define :list_rules, action: :read
      define :get_rule, action: :every, get_by: [:id]
      define :add_rule, action: :add
      define :update_rule, action: :update
      define :turn_rule, action: :turn, args: [:on]
      define :archive_rule, action: :archive
      define :restore_rule, action: :restore
      define :rules_listening, action: :system_listening, args: [:event]
    end

    resource MishkaCommerce.Custom.RuleRun do
      define :rule_runs, action: :read
      define :get_rule_run, action: :read, get_by: [:id]
      define :try_rule_again, action: :again
    end
  end
end
