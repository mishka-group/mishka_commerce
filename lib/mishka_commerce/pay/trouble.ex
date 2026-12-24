# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Trouble do
  @moduledoc """
  Why a provider did not do what it was asked, by a name a row can keep (`of/1`) and as the sentence a person reads
  (`sentence/1`). What the provider wrote can name an account or a key, so it is in neither.

      with {:error, error} <- MishkaPay.refund(attrs) do
        Trouble.certain?(error)  #=> true when nothing moved for certain
        Trouble.of(error)        #=> :declined
      end

  Three questions are not the same. `certain?/1` asks whether nothing moved: only then a thing that was asked for is
  forgotten. `passes?/1` asks whether asking again later may help by itself, so a job comes back. `of/1` only names it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaPay.Errors.{Declined, Invalid, MissingCredentials, Rejected, Unsupported}

  @passing [:busy, :no_answer, :not_in_sum]
  @names @passing ++ [:keys, :keys_refused, :declined, :cannot, :no_tax_service, :refused, :wrong]

  @type name ::
          :busy
          | :no_answer
          | :not_in_sum
          | :keys
          | :keys_refused
          | :declined
          | :cannot
          | :no_tax_service
          | :refused
          | :wrong

  @doc "Every name a row may keep."
  @spec names() :: [name()]
  def names, do: @names

  @doc """
  The name of an error of mishka_pay, as it is or inside the error of an Ash action that asked. Such an action keeps only
  the words of what was refused before the provider was asked, and for the read of a payment that is its keys.
  """
  @spec of(term()) :: name()
  def of(name) when name in @names, do: name
  def of(%Invalid{}), do: :wrong
  def of(%{errors: [error | _more]}), do: of(error)
  def of(%Ash.Error.Unknown.UnknownError{value: %_error{} = error}), do: of(error)
  def of(%Ash.Error.Changes.InvalidArgument{}), do: :wrong
  def of(%Ash.Error.Changes.InvalidChanges{}), do: :keys
  def of(%MissingCredentials{}), do: :keys
  def of(%Declined{}), do: :declined
  def of(%Unsupported{}), do: :cannot
  def of(%Rejected{code: "tax_not_set_up"}), do: :no_tax_service
  def of(%Rejected{code: "idempotency_error"}), do: :busy
  def of(%Rejected{status: 401}), do: :keys_refused
  def of(%Rejected{status: status}) when status in [409, 429] or status >= 500, do: :busy
  def of(%Rejected{}), do: :refused
  def of(_no_answer), do: :no_answer

  @doc "Whether the error says for certain that nothing moved at the provider."
  @spec certain?(term()) :: boolean()
  def certain?(%Rejected{code: "idempotency_error"}), do: false
  def certain?(%Rejected{status: status}), do: status in 400..499 and status != 409

  def certain?(%module{}),
    do: module in [Declined, Invalid, MissingCredentials, Unsupported]

  def certain?(_nobody_knows), do: false

  @doc "Whether it may be over by itself, so that it is asked again without a person."
  @spec passes?(name()) :: boolean()
  def passes?(name), do: name in @passing

  @doc "The sentence a person reads."
  @spec sentence(name()) :: String.t()
  def sentence(:keys),
    do:
      gettext(
        "The keys of this provider are missing or cannot be read. Save them again under Payments."
      )

  def sentence(:keys_refused),
    do:
      gettext(
        "The provider does not accept the keys of the store. Open Payments, choose the provider, and paste its keys again."
      )

  def sentence(:declined), do: gettext("The bank declined the payment.")
  def sentence(:cannot), do: gettext("This provider cannot do that.")

  def sentence(:no_tax_service),
    do: gettext("The tax service of your provider is not turned on yet.")

  def sentence(:busy),
    do: gettext("The provider has trouble right now. Try again in a minute.")

  def sentence(:refused),
    do: gettext("The provider refused it. Look at its own page for the reason.")

  def sentence(:wrong),
    do: gettext("The provider was asked for something it does not take. Tell the store about it.")

  def sentence(:not_in_sum),
    do: gettext("The provider said yes, and its own sum does not have it yet.")

  def sentence(:no_answer),
    do: gettext("The provider could not be reached. Try again in a minute.")
end
