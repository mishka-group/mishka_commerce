# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Components do
  @moduledoc """
  The shared pieces of every Commerce admin page, drawn as the design draws them
  (`develop/mishka_commerce_design`, the shared macros in `kit2/macros.json`). A page builds from
  these and never restyles one in place: how a card or a pill looks is changed here once.

  What is neither a table nor a form is here: heads, cards, facts, numbers, charts, pills, banners
  and steps. A list of rows is a mishka_gervaz table on one of `MishkaCommerceWeb.Templates`, and
  what a person types into is a gervaz form (`docs/plan/architecture.md`, section 11).

  Names avoid the ones `MishkaCmsCore.CoreComponents` imports into every admin LiveView (`header`,
  `table`, `input`, `list`, `modal`, `flash`), so a page can import both. Colours and the words of a
  state are `MishkaCommerceWeb.Design`'s.

  The motion needs keyframes the admin's style sheet does not carry, so every page renders
  `design_styles/1` once, with its CSP nonce; it draws the phone's bar for the thumb too.

  Every control and block a test or a person reaches for takes a `testid`, of the form
  `commerce-<page>-<control>`.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Authoring.Icons, as: Library
  alias MishkaCmsCore.Runtime.Media.Derivatives
  alias MishkaCmsCoreWeb.Live.Admin.LivePage
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.Look
  alias MishkaCommerceWeb.{Design, ThumbBar}
  alias MishkaCommerceWeb.UIAdapter.Icons
  alias Phoenix.LiveView.JS

  @space "font-['Space_Grotesk',sans-serif]"
  @serif "font-['Newsreader',serif]"
  @mono "font-['JetBrains_Mono',ui-monospace,monospace]"

  @tones [:ok, :warn, :bad, :info, :mute, :blue]

  @doc "The font of headings and numbers."
  @spec space_font() :: String.t()
  def space_font, do: @space

  @doc "The font of a page's title."
  @spec serif_font() :: String.t()
  def serif_font, do: @serif

  @doc "The font of numbers of orders, SKUs, codes and times."
  @spec mono_font() :: String.t()
  def mono_font, do: @mono

  @doc """
  The classes of a dark block, for the few the design has (the selection bar, a parcel's way). The
  CMS draws its dark theme by turning the whole admin over, so a dark block would turn light: the
  filter turns it back, its children with it.
  """
  @spec dark_block() :: String.t()
  def dark_block,
    do: "bg-[#17161a] [[data-theme=dark]_&]:[filter:invert(1)_contrast(1.19)_hue-rotate(180deg)]"

  ## Motion

  @doc """
  The keyframes and hover rules of the design, as one `<style>` with the page's CSP nonce. A page
  renders it once, at the top. Reduced motion is respected: every loop stops, and meaning stays in
  colour, words and icons.

  Given the page (`page={__MODULE__}`) and the reader (`user`), it draws the bar for the thumb too
  (`MishkaCommerceWeb.ThumbBar`), with the page's `@sidebar_counts`.
  """
  attr(:nonce, :string, default: nil)
  attr(:page, :atom, default: nil)
  attr(:user, :any, default: nil)
  attr(:counts, :map, default: nil, doc: "the page's `@sidebar_counts`")

  @spec design_styles(map()) :: Phoenix.LiveView.Rendered.t()
  def design_styles(assigns) do
    ~H"""
    <ThumbBar.thumb_bar :if={@user} page={@page} user={@user} counts={@counts} />
    <style nonce={@nonce} data-testid="commerce-styles">
      @keyframes mk-shimmer{0%{background-position:-240px 0}100%{background-position:240px 0}}
      @keyframes mk-in{from{opacity:0;transform:translateY(7px)}to{opacity:1;transform:none}}
      @keyframes mk-tick{from{transform:translateY(-40%);opacity:0}to{transform:none;opacity:1}}
      @keyframes mk-new{0%{background:#f2f1fc}100%{background:transparent}}
      @keyframes mk-blink{0%,100%{opacity:1}50%{opacity:.4}}
      @keyframes mk-pulse{0%{box-shadow:0 0 0 0 rgba(31,157,107,.5)}70%{box-shadow:0 0 0 7px rgba(31,157,107,0)}100%{box-shadow:0 0 0 0 rgba(31,157,107,0)}}
      @keyframes mk-stale{to{height:0;overflow:hidden;visibility:hidden}}
      .mk-skel{background:linear-gradient(90deg,#f0efea 0,#f7f6f3 50%,#f0efea 100%);background-size:480px 100%;animation:mk-shimmer 1.2s linear infinite}
      .mk-in{animation:mk-in .22s}
      .mk-tick{display:inline-block;animation:mk-tick .32s}
      .mk-new{animation:mk-new 2.4s}
      .mk-blink{animation:mk-blink 1.6s infinite}
      .mk-pulse{animation:mk-pulse 2s infinite}
      .mk-late{opacity:0;animation:mk-in .2s .2s forwards}
      .mk-stale{animation:mk-stale 0s .2s forwards}
      .mk-row{transition:background .15s}.mk-row:hover{background-color:#faf9f6}
      .mk-card{transition:box-shadow .18s,transform .18s}.mk-card:hover{box-shadow:0 8px 22px rgba(30,28,24,.09);transform:translateY(-1px)}
      .mk-btn{transition:filter .15s,transform .1s}.mk-btn:hover{filter:brightness(1.05)}.mk-btn:active{transform:translateY(1px)}
      .mk-b2{transition:background .15s,border-color .15s}.mk-b2:hover{background-color:#f7f6f3;border-color:#dcdad3}
      .mk-check{appearance:none;width:18px;height:18px;margin:0;border-radius:5px;border:1.5px solid #cfcdc6;background:#fff;cursor:pointer;display:grid;place-content:center}
      .mk-check:checked{border-color:#5b57d6;background:#5b57d6}
      .mk-check:checked::after{content:"";width:5px;height:9px;margin-top:-2px;border:solid #fff;border-width:0 2px 2px 0;transform:rotate(45deg)}
      .mk-check:focus-visible{outline:2px solid #5b57d6;outline-offset:2px}
      .mk-filters:not(.mk-labelled) label[for],.mk-labelled div:has(input[type=text])>label[for]{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)}
      .mk-filters input[type=text],.mk-filters select{height:36px;font-size:12.5px;border-radius:10px;padding-top:0;padding-bottom:0}
      .mk-check+span{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)}
      @media (max-width: 640px){.mk-filters input[type=text],.mk-filters select{height:44px;font-size:16px}}
      @media (max-width: 640px){label:has(>.mk-check){padding:13px;margin:-13px}}
      @media (max-width: 640px){body:has([data-role=gervaz-question],[data-role=admin-question]) #gervaz-toasts{top:12px;bottom:auto}}
      @media (min-width: 641px){body[data-gervaz-panel=window] #gervaz-toasts{inset-inline:24px auto;align-items:flex-start}}
      @media (max-width: 640px){body:has([data-testid=commerce-thumb-bar]) main{padding-bottom:66px}}
      @media (prefers-reduced-motion: reduce){.mk-skel,.mk-in,.mk-tick,.mk-new,.mk-blink,.mk-pulse{animation:none}.mk-late{opacity:1;animation:none}.mk-card:hover{transform:none}}
    </style>
    """
  end

  ## Icons

  @doc "One design icon (`MishkaCommerceWeb.UIAdapter.Icons`), stroked in the current colour."
  attr(:name, :string, required: true)
  attr(:size, :integer, default: 16)
  attr(:stroke, :string, default: "1.7")
  attr(:class, :any, default: nil)

  @spec glyph(map()) :: Phoenix.LiveView.Rendered.t()
  def glyph(assigns) do
    assigns = assign(assigns, :d, Icons.path(assigns.name))

    ~H"""
    <svg
      :if={@d}
      width={@size}
      height={@size}
      viewBox="0 0 24 24"
      aria-hidden="true"
      fill="none"
      stroke="currentColor"
      stroke-width={@stroke}
      stroke-linecap="round"
      stroke-linejoin="round"
      class={["flex-none", @class]}
    >
      <path d={@d} />
    </svg>
    """
  end

  @doc "An icon on a tinted square tile, or a picture in its place: the mark of a card or a row."
  attr(:icon, :string, required: true)
  attr(:tone, :atom, default: :info, values: @tones)
  attr(:image, :string, default: nil, doc: "the address of a picture drawn instead of the icon")

  attr(:mark, :any,
    default: nil,
    doc:
      "what a plugin brought of its own (`MishkaCommerce.Plugin.Base`): its picture, else its icon and colours"
  )

  attr(:size, :integer, default: 34)
  attr(:class, :any, default: nil)

  @spec tile(map()) :: Phoenix.LiveView.Rendered.t()
  def tile(%{mark: %{} = mark} = assigns) do
    assigns
    |> assign(
      mark: nil,
      image: mark.image,
      icon: mark.icon || assigns.icon,
      colours: colours(mark)
    )
    |> tile()
  end

  def tile(assigns) do
    assigns = assign_new(assigns, :colours, fn -> nil end)

    ~H"""
    <span
      class={[
        "inline-flex flex-none items-center justify-center overflow-hidden rounded-[10px]",
        !@image && !@colours && Design.tone(@tone).bg,
        !@image && !@colours && Design.tone(@tone).fg,
        @class
      ]}
      style={"width: #{@size}px; height: #{@size}px#{!@image && @colours}"}
    >
      <img :if={@image} src={@image} alt="" class="size-full object-contain" />
      <.glyph :if={!@image} name={@icon} size={div(@size, 2)} />
    </span>
    """
  end

  defp colours(%{colour: "#" <> _ = colour, ink: "#" <> _ = ink}),
    do: "; background: #{colour}; color: #{ink}"

  defp colours(_none), do: nil

  @doc """
  What a product or a variant looks like (`MishkaCommerce.Catalogue.Look`): its photo, or its colour with its icon.

      <Components.swatch look={variant.look} size={34} />

  `look` is what a read loaded as `look`, or what an order kept of it, and with none the tile is a quiet one with `icon`.
  `photo` alone draws a picture that is of no product. Below 24 pixels it is a colour or a photo with no icon. It is decoration: the
  name always stands beside it, since a colour alone tells nothing to who does not see it. A photo of the library is loaded in a small
  square size, never the file that was uploaded.

  The CMS turns the whole admin over for the dark theme. A look is turned back, so Moss is the same green in both.
  """
  attr(:look, :any, default: nil)
  attr(:photo, :string, default: nil)
  attr(:icon, :string, default: "box")
  attr(:size, :any, default: 40, doc: "its side in pixels, or nil when `class` sizes it")
  attr(:icon_size, :integer, default: nil)
  attr(:class, :any, default: nil)

  @spec swatch(map()) :: Phoenix.LiveView.Rendered.t()
  def swatch(%{look: look, size: size} = assigns) do
    look = Look.kept(look)

    assigns =
      assign(assigns,
        photo: at((look && look.photo) || assigns.photo, size || 320),
        icon: (look && look.icon) || assigns.icon,
        own?: look != nil,
        style: styled(size, look),
        icon_size: assigns.icon_size || div((size || 40) * 45, 100)
      )

    ~H"""
    <span
      aria-hidden="true"
      class={[
        "relative inline-flex flex-none items-center justify-center overflow-hidden rounded-[11px] border",
        (@own? && ["border-[rgba(120,116,104,0.22)]", Design.upright()]) ||
          "border-[#ecebe6] bg-[#f2f1ec] text-[rgba(58,56,47,0.55)]",
        @class
      ]}
      style={@style}
    >
      <img
        :if={@photo}
        src={@photo}
        alt=""
        loading="lazy"
        class={[
          "absolute inset-0 size-full object-cover",
          !@own? && Design.upright()
        ]}
      />
      <.look_icon :if={!@photo and @icon_size > 10} name={@icon} size={@icon_size} />
    </span>
    """
  end

  defp styled(nil, nil), do: nil
  defp styled(size, nil), do: "width: #{size}px; height: #{size}px"
  defp styled(nil, %Look{color: color, ink: ink}), do: "background: #{color}; color: #{ink}"
  defp styled(size, look), do: styled(size, nil) <> "; " <> styled(nil, look)

  @doc "An icon a product may have: one of Commerce's, or of the core's icon library."
  attr(:name, :string, required: true)
  attr(:size, :integer, default: 18)

  @spec look_icon(map()) :: Phoenix.LiveView.Rendered.t()
  def look_icon(assigns) do
    assigns =
      assign(
        assigns,
        :library,
        if(!Icons.path(assigns.name), do: Library.svg(assigns.name, assigns.size))
      )

    ~H"""
    {@library}<.glyph :if={!@library} name={known(@name)} size={@size} stroke="1.6" />
    """
  end

  defp known(name), do: if(Icons.path(name), do: name, else: "box")

  @doc "The address of a file of the media library."
  @spec at(String.t()) :: String.t()
  def at("/" <> _rest = path), do: path
  def at("http" <> _rest = url), do: url
  def at(path), do: "/" <> path

  @doc """
  The address of the file of a photo that fits a place `size` pixels wide, never the one that was uploaded: for a picture with no
  row of the media library at hand. With one, `MishkaCmsCore.Runtime.Media.Picture` offers the browser several.
  """
  @spec at(String.t() | nil, pos_integer()) :: String.t() | nil
  def at(nil, _size), do: nil
  def at(photo, size) when size <= 48, do: photo |> at() |> Derivatives.url(:tiny)
  def at(photo, size) when size <= 320, do: photo |> at() |> Derivatives.url(:thumb)
  def at(photo, _size), do: photo |> at() |> Derivatives.url(:medium)

  @doc "A round avatar with the first letters of a name."
  attr(:name, :string, required: true)
  attr(:tone, :atom, default: :info, values: @tones)
  attr(:size, :integer, default: 28)

  @spec avatar(map()) :: Phoenix.LiveView.Rendered.t()
  def avatar(assigns) do
    assigns = assign(assigns, :initials, initials(assigns.name))

    ~H"""
    <span
      aria-hidden="true"
      class={[
        "inline-flex flex-none items-center justify-center rounded-full text-[10px] font-extrabold",
        Design.tone(@tone).bg,
        Design.tone(@tone).fg
      ]}
      style={"width: #{@size}px; height: #{@size}px"}
    >
      {@initials}
    </span>
    """
  end

  defp initials(name) do
    name
    |> String.split(~r/\s+/u, trim: true)
    |> Enum.take(2)
    |> Enum.map_join(&String.first/1)
    |> String.upcase()
  end

  ## The head of a page

  @doc """
  The head every page starts with: the way back (crumbs), the title in the serif, pills beside it,
  one short line under it, and the page's buttons on the right (`action_bar/1`).

  A crumb is `%{label: "Orders", navigate: "/admin/dashboard/commerce/orders"}`; the last one may
  have no `:navigate`. On a page that holds unsaved work a crumb has `:press` in its place, the
  `phx-click` that asks before the page is left. `live_held` is the page's `@live_held`
  (`MishkaCmsCoreWeb.Live.Admin.LivePage.follow/3`): the buttons then start with the Live button
  (`MishkaCommerceWeb.Shared.LiveSwitch`) and the "Live is paused" band shows under the head.
  """
  attr(:title, :string, required: true)
  attr(:crumbs, :list, default: [])
  attr(:testid, :string, default: "commerce-page-head")

  attr(:live_held, :any,
    default: :off,
    doc: "the page's `@live_held`; `:off` draws no Live button"
  )

  slot(:pill)
  slot(:sub)
  slot(:actions)

  @spec page_head(map()) :: Phoenix.LiveView.Rendered.t()
  def page_head(assigns) do
    ~H"""
    <div class="flex flex-wrap items-start justify-between gap-4" data-testid={@testid}>
      <div class="min-w-0 flex-[1_1_420px]">
        <nav
          :if={@crumbs != []}
          aria-label={gettext("Where you are")}
          class="text-[11px] font-bold uppercase tracking-[0.1em] text-[#4f4bcc]"
        >
          <span :for={{crumb, index} <- Enum.with_index(@crumbs)}>
            <span :if={index > 0} aria-hidden="true">{" · "}</span>
            <.link
              :if={crumb[:navigate]}
              navigate={crumb.navigate}
              class="text-inherit no-underline hover:text-[#3b37a8] max-[640px]:-my-[15px] max-[640px]:inline-block max-[640px]:py-[15px]"
            >
              {crumb.label}
            </.link>
            <button
              :if={crumb[:press]}
              type="button"
              phx-click={crumb.press}
              class="cursor-pointer border-0 bg-transparent p-0 uppercase tracking-[inherit] text-inherit hover:text-[#3b37a8] max-[640px]:-my-[15px] max-[640px]:inline-block max-[640px]:py-[15px]"
            >
              {crumb.label}
            </button>
            <span :if={!crumb[:navigate] && !crumb[:press]}>{crumb.label}</span>
          </span>
        </nav>
        <div class="mt-1.5 flex flex-wrap items-center gap-3">
          <h1 class={[
            "m-0 text-[32px] font-medium leading-[1.1] tracking-[-0.01em] text-[#17161a] max-[640px]:text-[26px]",
            serif_font()
          ]}>
            {@title}
          </h1>
          {render_slot(@pill)}
        </div>
        <p :if={@sub != []} class="mt-2 mb-0 max-w-[760px] text-[13.5px] font-medium text-[#6f6d68]">
          {render_slot(@sub)}
        </p>
      </div>
      <.action_bar :if={@actions != [] or @live_held != :off} live_held={@live_held}>
        {render_slot(@actions)}
      </.action_bar>
    </div>
    <LivePage.live_band
      :if={@live_held not in [:off, nil]}
      held={@live_held}
      testid={@testid <> "-live-band"}
    />
    """
  end

  @doc "The buttons of a page's head, wrapping under it on a phone."
  attr(:live_held, :any, default: :off)
  slot(:inner_block)

  @spec action_bar(map()) :: Phoenix.LiveView.Rendered.t()
  def action_bar(assigns) do
    ~H"""
    <div class="flex max-w-full flex-none flex-wrap items-center justify-end gap-2.5 max-[640px]:w-full max-[640px]:justify-start">
      <MishkaCommerceWeb.Shared.LiveSwitch.switch :if={@live_held != :off} held={@live_held} />
      {render_slot(@inner_block)}
    </div>
    """
  end

  ## Surfaces

  @surface "rounded-2xl border border-[#ecebe6] bg-white shadow-[0_1px_2px_rgba(30,28,24,0.04)]"

  @doc "The classes of a white card."
  @spec surface() :: String.t()
  def surface, do: @surface

  @doc """
  A white card, the main surface of a page. With a `title` it gets the design's head: an icon tile,
  the title, one muted line, and a link on the right (`more`, `more_navigate`) or controls (`tools`).
  """
  attr(:title, :string, default: nil)
  attr(:icon, :string, default: nil)
  attr(:tone, :atom, default: :info, values: @tones)
  attr(:sub, :string, default: nil)
  attr(:pill, :map, default: nil, doc: "a `pill/1` entry beside the title")
  attr(:more, :string, default: nil, doc: "the words of the link on the right")
  attr(:more_navigate, :string, default: nil)
  attr(:class, :any, default: nil)
  attr(:body_class, :any, default: "p-5")
  attr(:testid, :string, default: nil)
  slot(:inner_block)
  slot(:tools)

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <section class={[surface(), "min-w-0", @class]} data-testid={@testid}>
      <.card_head :if={@title} title={@title} icon={@icon} tone={@tone} sub={@sub} pill={@pill}>
        {render_slot(@tools)}
        <.link
          :if={@more && @more_navigate}
          navigate={@more_navigate}
          class="whitespace-nowrap text-xs font-extrabold text-[#4f4bcc] no-underline hover:underline"
          data-testid={@testid && @testid <> "-more"}
        >
          {@more}
        </.link>
      </.card_head>
      <div class={@body_class}>{render_slot(@inner_block)}</div>
    </section>
    """
  end

  @doc "The head row of a card: icon tile, title, one muted line, and what the slot puts at its end."
  attr(:title, :string, required: true)
  attr(:icon, :string, default: nil)
  attr(:tone, :atom, default: :info, values: @tones)
  attr(:sub, :any, default: nil)
  attr(:pill, :map, default: nil, doc: "a `pill/1` entry beside the title")
  attr(:class, :any, default: "px-5 pt-[18px]")
  slot(:inner_block)

  @spec card_head(map()) :: Phoenix.LiveView.Rendered.t()
  def card_head(assigns) do
    ~H"""
    <div class={["flex flex-wrap items-center gap-3", @class]}>
      <.tile :if={@icon} icon={@icon} tone={@tone} />
      <div class="min-w-0 flex-[1_1_220px]">
        <div class="flex flex-wrap items-center gap-2">
          <h2 class={["m-0 text-base font-semibold tracking-[-0.01em] text-[#17161a]", space_font()]}>
            {@title}
          </h2>
          <.pill :if={@pill} entry={@pill} />
        </div>
        <div :if={@sub} class="mt-0.5 text-xs font-medium text-[#6f6d68]">{@sub}</div>
      </div>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc "A softly tinted panel inside a card, with a small title of its own when it has one."
  attr(:title, :string, default: nil)
  attr(:class, :any, default: "p-4")
  attr(:testid, :string, default: nil)
  slot(:inner_block, required: true)

  @spec block(map()) :: Phoenix.LiveView.Rendered.t()
  def block(assigns) do
    ~H"""
    <div class={["rounded-xl border border-[#ecebe6] bg-[#faf9f6]", @class]} data-testid={@testid}>
      <div :if={@title} class="mb-2 text-[10.5px] font-bold text-[#6f6d68]">{@title}</div>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  What is known of a record, as pairs of a small label and its value, in `columns` columns and one
  on a phone.

      <.facts>
        <:fact label={gettext("Placed")}>{@when}</:fact>
      </.facts>
  """
  attr(:columns, :integer, default: 2, values: [1, 2, 3, 4])
  attr(:lines, :boolean, default: false, doc: "each on a line of its own, its value at the end")
  attr(:testid, :string, default: nil)

  slot :fact, required: true do
    attr(:label, :string, required: true)
    attr(:wide, :boolean)
    attr(:look, :any, doc: "of the product or variant a line is about (`swatch/1`)")
  end

  @spec facts(map()) :: Phoenix.LiveView.Rendered.t()
  def facts(%{lines: true} = assigns) do
    ~H"""
    <dl class="m-0" data-testid={@testid}>
      <div
        :for={fact <- @fact}
        class={[
          "flex justify-between gap-4 border-b border-[#f0efea] py-2.5 last:border-b-0",
          (fact[:look] && "items-center") || "items-baseline"
        ]}
      >
        <dt class={[
          "text-[12px] font-medium text-[#6f6d68]",
          (fact[:look] && "flex min-w-0 items-center gap-2") || "flex-none"
        ]}>
          <.swatch :if={fact[:look]} look={fact.look} size={24} class="rounded-[7px]!" />{fact.label}
        </dt>
        <dd class="m-0 min-w-0 text-end text-[12.5px] font-bold [overflow-wrap:anywhere] text-[#17161a]">
          {render_slot(fact)}
        </dd>
      </div>
    </dl>
    """
  end

  def facts(assigns) do
    ~H"""
    <dl
      class={["m-0 grid gap-x-5 gap-y-3.5 max-[640px]:grid-cols-1", facts_columns(@columns)]}
      data-testid={@testid}
    >
      <div :for={fact <- @fact} class={["min-w-0", fact[:wide] && "col-span-full"]}>
        <dt class="text-[10.5px] font-bold text-[#6f6d68]">{fact.label}</dt>
        <dd class="m-0 mt-0.5 text-[13px] font-semibold [overflow-wrap:anywhere] text-[#17161a]">
          {render_slot(fact)}
        </dd>
      </div>
    </dl>
    """
  end

  defp facts_columns(1), do: "grid-cols-1"
  defp facts_columns(2), do: "grid-cols-2"
  defp facts_columns(3), do: "grid-cols-3"
  defp facts_columns(4), do: "grid-cols-4"

  ## Numbers

  @doc """
  One number: a small label, the number and a note under it. With `navigate` the whole tile opens
  the list it counts, already filtered, which is the design's rule for a number.
  """
  attr(:label, :string, required: true)
  attr(:value, :any, required: true)
  attr(:note, :string, default: nil)
  attr(:icon, :string, default: nil)
  attr(:tone, :atom, default: :info, values: @tones)
  attr(:navigate, :string, default: nil)
  attr(:testid, :string, default: nil)

  @spec stat_tile(map()) :: Phoenix.LiveView.Rendered.t()
  def stat_tile(assigns) do
    ~H"""
    <div
      class={[surface(), "relative min-w-0 px-4 py-3.5", @navigate && "mk-card"]}
      data-testid={@testid}
    >
      <div class="flex items-center gap-3">
        <.tile :if={@icon} icon={@icon} tone={@tone} size={38} />
        <div class="min-w-0">
          <div class="text-[10.5px] font-bold text-[#6f6d68]">
            <.link
              :if={@navigate}
              navigate={@navigate}
              class="text-inherit no-underline after:absolute after:inset-0 after:content-['']"
            >
              {@label}
            </.link>
            <span :if={!@navigate}>{@label}</span>
          </div>
          <div class={[
            "text-xl font-semibold tracking-[-0.02em] text-[#17161a] [overflow-wrap:anywhere] max-[400px]:text-base",
            space_font()
          ]}>
            <span class="mk-tick" id={"tick-#{:erlang.phash2({@label, @value})}"}>{@value}</span>
          </div>
          <div :if={@note} class="mt-0.5 text-[11.5px] font-medium text-[#6f6d68]">{@note}</div>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  The row of numbers above a list. Each of `cards` is the attributes of a `stat_tile/1`
  (`%{label: _, value: _}`, with `:note`, `:icon`, `:tone`, `:navigate`, `:testid`). `nil` while they
  are read draws `waiting` empty tiles, so the list under them does not jump.
  """
  attr(:cards, :list, default: nil)
  attr(:waiting, :integer, default: 4)
  attr(:testid, :string, default: nil)

  @spec head_cards(map()) :: Phoenix.LiveView.Rendered.t()
  def head_cards(assigns) do
    ~H"""
    <div
      class="grid grid-cols-[repeat(auto-fit,minmax(190px,1fr))] gap-3.5 max-[640px]:grid-cols-2 max-[640px]:gap-2.5"
      aria-busy={is_nil(@cards) && "true"}
      data-testid={@testid}
    >
      <div :for={_place <- 1..@waiting//1} :if={is_nil(@cards)} class={[surface(), "h-[86px] p-4"]}>
        <div class="mk-skel h-3 w-1/2 rounded"></div>
        <div class="mk-skel mt-2.5 h-5 w-2/3 rounded"></div>
      </div>
      <.stat_tile
        :for={card <- @cards || []}
        label={card.label}
        value={card.value}
        note={card[:note]}
        icon={card[:icon]}
        tone={card[:tone] || :info}
        navigate={card[:navigate]}
        testid={card[:testid]}
      />
    </div>
    """
  end

  @doc """
  An amount of money in the reader's way of writing it, kept on one line and never mirrored in a
  right-to-left page. Nothing for `nil`.
  """
  attr(:money, :any, required: true, doc: "an amount (`MishkaCommerce.Amount`), or nil")
  attr(:strong, :boolean, default: true)
  attr(:class, :any, default: nil)

  @spec money(map()) :: Phoenix.LiveView.Rendered.t()
  def money(assigns) do
    ~H"""
    <bdi
      :if={@money}
      dir="ltr"
      class={[
        "whitespace-nowrap tabular-nums",
        @strong && [space_font(), "text-[13px] font-semibold tracking-[-0.02em] text-[#17161a]"],
        @class
      ]}
    >{Amount.words(@money)}</bdi>
    """
  end

  ## Pills and chips

  @doc "A pill of words of the page's own: `Design.pill(:warn, gettext(\"Needs a look\"))`."
  attr(:entry, :map, required: true)
  attr(:testid, :string, default: nil)
  attr(:class, :any, default: nil)

  @spec pill(map()) :: Phoenix.LiveView.Rendered.t()
  def pill(assigns) do
    ~H"""
    <span
      class={[
        "inline-flex w-fit items-center gap-1.5 whitespace-nowrap rounded-[20px] px-[11px] py-1 text-[10.5px] font-bold",
        @entry.bg,
        @entry.fg,
        @class
      ]}
      data-tone={@entry.tone}
      data-testid={@testid}
    >
      <span class={["size-1.5 flex-none rounded-full", @entry.dot]}></span>
      {@entry.label}
    </span>
    """
  end

  @doc "The pill of a record's state, its words and colour from `MishkaCommerceWeb.Design.entry/2`."
  attr(:kind, :atom, required: true)
  attr(:state, :atom, required: true)
  attr(:testid, :string, default: nil)
  attr(:class, :any, default: nil)

  @spec state_pill(map()) :: Phoenix.LiveView.Rendered.t()
  def state_pill(assigns) do
    ~H"""
    <.pill entry={Design.entry(@kind, @state)} testid={@testid} class={@class} />
    """
  end

  @doc "A small neutral chip: a fact, a tag, a name. `plugin` marks one a plugin added."
  attr(:icon, :string, default: nil)
  attr(:plugin, :boolean, default: false)
  attr(:class, :any, default: nil)
  attr(:testid, :string, default: nil)
  slot(:inner_block, required: true)

  @spec chip(map()) :: Phoenix.LiveView.Rendered.t()
  def chip(assigns) do
    ~H"""
    <span
      class={[
        "inline-flex w-fit items-center gap-1 whitespace-nowrap rounded-[7px] border px-2 py-[3px] text-[11px] font-semibold",
        (@plugin && "border-[#e4e2f7] bg-[#f8f7fe] text-[#4f4bcc]") ||
          "border-[#ecebe6] bg-[#faf9f6] text-[#3a382f]",
        @class
      ]}
      data-testid={@testid}
    >
      <.glyph :if={@plugin || @icon} name={(@plugin && "puzzle") || @icon} size={11} stroke="2" />
      {render_slot(@inner_block)}
    </span>
    """
  end

  @doc """
  The store a row belongs to, for a master reading every store: a small mark and the store's name in
  plain muted text, with no pill.
  """
  attr(:name, :string, required: true)
  attr(:testid, :string, default: nil)
  attr(:class, :any, default: nil)

  @spec store_label(map()) :: Phoenix.LiveView.Rendered.t()
  def store_label(assigns) do
    ~H"""
    <span
      class={[
        "inline-flex max-w-full items-center gap-1 align-middle text-[11px] font-medium text-[#6f6d68]",
        @class
      ]}
      data-testid={@testid}
      data-role="store-label"
    >
      <.glyph name="store" size={12} class="text-[#8a877f]" />
      <span class="truncate">{@name}</span>
    </span>
    """
  end

  ## Buttons

  @doc """
  A button, or a link that looks like one. `:primary` is the indigo one (one for each place),
  `:secondary` the white one, `:small` the white one of a card's foot, `:icon` the square with only
  an icon (its `label` is read out), `:danger` the rose one of an action that takes something away.

  With `navigate`, `patch` or `href` it is a link; otherwise a `<button>`, and `rest` carries its
  `phx-click`.
  """
  attr(:variant, :atom,
    default: :secondary,
    values: [:primary, :secondary, :small, :icon, :danger]
  )

  attr(:icon, :string, default: nil)
  attr(:label, :string, default: nil)
  attr(:navigate, :string, default: nil)
  attr(:patch, :string, default: nil)
  attr(:href, :string, default: nil)
  attr(:type, :string, default: "button")
  attr(:class, :any, default: nil)

  attr(:rest, :global,
    include: ~w(disabled form name value title target rel aria-pressed aria-expanded)
  )

  slot(:inner_block)

  @spec action_button(map()) :: Phoenix.LiveView.Rendered.t()
  def action_button(%{navigate: nil, patch: nil, href: nil} = assigns) do
    ~H"""
    <button
      type={@type}
      class={[
        button_class(@variant),
        "phx-click-loading:pointer-events-none phx-click-loading:opacity-60 disabled:cursor-not-allowed disabled:opacity-50",
        @class
      ]}
      aria-label={@variant == :icon && @label}
      {@rest}
    >
      <.glyph :if={@icon} name={@icon} size={14} />
      <span :if={@variant != :icon}>{render_slot(@inner_block) || @label}</span>
    </button>
    """
  end

  def action_button(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      patch={@patch}
      href={@href}
      class={[button_class(@variant), @class]}
      aria-label={@variant == :icon && @label}
      {@rest}
    >
      <.glyph :if={@icon} name={@icon} size={14} />
      <span :if={@variant != :icon}>{render_slot(@inner_block) || @label}</span>
    </.link>
    """
  end

  @doc "The classes of a button (`action_button/1`), for a control another piece draws."
  @spec button_class(atom()) :: String.t()
  def button_class(:primary),
    do:
      "mk-btn inline-flex h-10 cursor-pointer items-center justify-center gap-[7px] rounded-[11px] border-0 bg-[linear-gradient(140deg,#625ee0,#4f4bcc)] px-[17px] text-[13px] font-bold whitespace-nowrap text-white no-underline shadow-[0_5px_14px_rgba(79,75,204,0.28)] max-[640px]:h-11"

  def button_class(:secondary),
    do:
      "mk-b2 inline-flex h-10 cursor-pointer items-center justify-center gap-[7px] rounded-[10px] border border-[#ecebe6] bg-white px-[13px] text-xs font-bold whitespace-nowrap text-[#3a382f] no-underline max-[640px]:h-11"

  def button_class(:small),
    do:
      "mk-b2 inline-flex h-8 cursor-pointer items-center justify-center gap-1.5 rounded-[9px] border border-[#ecebe6] bg-white px-[11px] text-[12px] font-bold whitespace-nowrap text-[#3a382f] no-underline max-[640px]:h-11"

  def button_class(:icon),
    do:
      "mk-b2 inline-flex size-[30px] flex-none cursor-pointer items-center justify-center rounded-lg border border-[#ecebe6] bg-[#faf9f6] text-[#5c5a54] max-[640px]:size-11"

  def button_class(:danger),
    do:
      "mk-btn inline-flex h-10 cursor-pointer items-center justify-center gap-[7px] rounded-[11px] border-0 bg-[#c8546d] px-[17px] text-[13px] font-bold whitespace-nowrap text-white no-underline max-[640px]:h-11"

  @doc """
  A few views of the same thing, the chosen one white and raised, each with an optional count. Each
  of `options` is `%{value: "table", label: "Table"}` with `:count` or `:patch` (the address of that
  view). Without a `:patch` a press sends `event` with `phx-value-option`. On a narrow phone it
  scrolls sideways.
  """
  attr(:options, :list, required: true)
  attr(:value, :any, required: true)
  attr(:event, :string, default: nil)
  attr(:target, :any, default: nil)
  attr(:label, :string, required: true, doc: "what it chooses, for a screen reader")
  attr(:testid, :string, required: true)

  @spec segmented(map()) :: Phoenix.LiveView.Rendered.t()
  def segmented(assigns) do
    ~H"""
    <div
      role="group"
      aria-label={@label}
      class="flex w-fit max-w-full gap-[3px] overflow-x-auto max-[640px]:flex-wrap rounded-[10px] border border-[#ecebe6] bg-[#f6f5f2] p-[3px] [scrollbar-width:none] [&::-webkit-scrollbar]:hidden"
      data-testid={@testid}
    >
      <%= for option <- @options do %>
        <.link
          :if={option[:patch]}
          patch={option.patch}
          aria-current={on?(option, @value) && "true"}
          class={[segment_class(on?(option, @value)), "no-underline"]}
          data-testid={"#{@testid}-#{option.value}"}
        >
          {option.label}<.segment_count count={option[:count]} />
        </.link>
        <button
          :if={!option[:patch]}
          type="button"
          phx-click={@event}
          phx-target={@target}
          phx-value-option={option.value}
          aria-pressed={to_string(on?(option, @value))}
          class={segment_class(on?(option, @value))}
          data-testid={"#{@testid}-#{option.value}"}
        >
          {option.label}<.segment_count count={option[:count]} />
        </button>
      <% end %>
    </div>
    """
  end

  defp on?(%{value: option}, value), do: to_string(option) == to_string(value)

  attr(:count, :any, required: true)

  defp segment_count(assigns) do
    ~H"""
    <span :if={@count} class="text-[10.5px] font-extrabold text-[#6f6d68]">{@count}</span>
    """
  end

  @segment "flex h-7 flex-none cursor-pointer items-center gap-1.5 whitespace-nowrap rounded-[7px] border-0 px-3 text-[11.5px] font-bold transition-[background] duration-150 max-[640px]:h-10"

  defp segment_class(true),
    do: @segment <> " bg-white text-[#17161a] shadow-[0_1px_2px_rgba(30,28,24,0.08)]"

  defp segment_class(false), do: @segment <> " bg-transparent text-[#5c5a54]"

  ## Saying something

  @doc """
  A line across the page that says something matters: a tone, a title, a line of help and its one
  action. `:bad` is read out at once by a screen reader, the others when it is their turn.
  """
  attr(:tone, :atom, default: :info, values: @tones)
  attr(:icon, :string, default: nil)
  attr(:title, :string, required: true)
  attr(:testid, :string, default: nil)
  slot(:inner_block)
  slot(:action)

  @spec banner(map()) :: Phoenix.LiveView.Rendered.t()
  def banner(assigns) do
    assigns =
      assign(
        assigns,
        :shown_icon,
        assigns.icon || (assigns.tone in [:warn, :bad] && "warn") || "info"
      )

    ~H"""
    <div
      role={(@tone == :bad && "alert") || "status"}
      class={[
        "flex flex-wrap items-center gap-x-3.5 gap-y-2.5 rounded-[14px] border px-4 py-3",
        Design.tone(@tone).bg,
        Design.tone(@tone).border
      ]}
      data-testid={@testid}
    >
      <.glyph name={@shown_icon} size={17} class={Design.tone(@tone).fg} />
      <div class="min-w-0 flex-[1_1_260px]">
        <div class={["text-[13px] font-bold", Design.tone(@tone).fg]}>{@title}</div>
        <div :if={@inner_block != []} class="mt-0.5 text-xs font-medium text-[#3a382f]">
          {render_slot(@inner_block)}
        </div>
      </div>
      {render_slot(@action)}
    </div>
    """
  end

  @doc """
  The line over a list whose `:mark` filter is on. No control shows that filter, so the line says in its slot what the
  list is narrowed to, given the mark, and its button takes it off. `table` is what gervaz hands `:before_table`; `icon`
  is `{icon, tone}` by mark.
  """
  attr(:table, :map, required: true)
  attr(:icon, :map, required: true)
  attr(:clear, :string, required: true, doc: "the words of the button")
  attr(:testid, :string, required: true)
  slot(:inner_block, required: true)

  @spec mark_bar(map()) :: Phoenix.LiveView.Rendered.t()
  def mark_bar(assigns) do
    mark = assigns.table.state.filter_values[:mark]
    {icon, tone} = Map.get(assigns.icon, mark, {"info", :info})
    assigns = assign(assigns, mark: mark, glyph: icon, tone: tone)

    ~H"""
    <div
      :if={@mark not in [nil, ""]}
      class="mx-5 mt-3 flex flex-wrap items-center gap-x-2.5 gap-y-2 rounded-xl border border-dashed border-[#ecebe6] bg-[#faf9f6] py-2 ps-3 pe-2.5 max-[980px]:mx-0"
      data-testid={@testid}
    >
      <.tile icon={@glyph} tone={@tone} size={26} />
      <span class="min-w-0 flex-[1_1_320px] text-xs font-semibold text-[#3a382f]">
        {render_slot(@inner_block, @mark)}
      </span>
      <.action_button
        variant={:small}
        phx-click={JS.push("set_filter", value: %{name: "mark", value: ""}, target: @table.myself)}
        data-testid={@testid <> "-clear"}
      >
        {@clear}
      </.action_button>
    </div>
    """
  end

  @doc """
  What a list shows in place of its rows: `:loading` (grey rows), `:empty` (nothing yet, with the one
  thing to do in the slot), `:nothing_found` (the filters hide everything, with "Clear the filters")
  or `:error` (with "Try again"). `clear` and `retry` are the `phx-click` of those two buttons.
  """
  attr(:state, :atom, required: true, values: [:loading, :empty, :nothing_found, :error])
  attr(:title, :string, default: nil)
  attr(:text, :string, default: nil)
  attr(:icon, :string, default: nil)
  attr(:clear, :any, default: "clear_filters")
  attr(:clear_label, :string, default: nil)
  attr(:retry, :any, default: "reload")
  attr(:target, :any, default: nil)
  attr(:rows, :integer, default: 5)
  attr(:testid, :string, default: "commerce-list")
  slot(:inner_block)

  @spec list_state(map()) :: Phoenix.LiveView.Rendered.t()
  def list_state(%{state: :loading} = assigns) do
    ~H"""
    <div class="px-5 py-3" role="status" data-testid={@testid <> "-loading"}>
      <span class="sr-only">{gettext("Loading…")}</span>
      <div
        :for={place <- 1..@rows//1}
        aria-hidden="true"
        class="mk-skel my-2.5 h-[34px] rounded-[9px]"
        style={"width: #{skeleton_width(place)}%"}
      >
      </div>
    </div>
    """
  end

  def list_state(assigns) do
    assigns = assign(assigns, :words, state_words(assigns.state))

    ~H"""
    <div
      role={@state == :error && "alert"}
      class="flex flex-col items-center gap-1.5 px-5 py-10 text-center"
      data-testid={"#{@testid}-#{@words.testid}"}
    >
      <span class={[
        "flex size-11 items-center justify-center rounded-[13px]",
        Design.tone(@words.tone).bg,
        Design.tone(@words.tone).fg
      ]}>
        <.glyph name={@icon || @words.icon} size={20} />
      </span>
      <div class={["text-base font-semibold text-[#17161a]", space_font()]}>
        {@title || @words.title}
      </div>
      <div class="max-w-[440px] text-xs font-medium [overflow-wrap:anywhere] text-[#6f6d68]">
        {@text || @words.text}
      </div>
      <.action_button
        :if={@state == :nothing_found}
        class="mt-2"
        phx-click={@clear}
        phx-target={@target}
        data-testid={@testid <> "-clear"}
      >
        {@clear_label || gettext("Clear the filters")}
      </.action_button>
      <.action_button
        :if={@state == :error}
        class="mt-2"
        icon="refresh"
        phx-click={@retry}
        phx-target={@target}
        data-testid={@testid <> "-retry"}
      >
        {gettext("Try again")}
      </.action_button>
      <div :if={@inner_block != []} class="mt-2">{render_slot(@inner_block)}</div>
    </div>
    """
  end

  defp skeleton_width(place), do: Enum.at([100, 92, 96, 88, 94], rem(place - 1, 5))

  defp state_words(:empty),
    do: %{
      testid: "empty",
      tone: :mute,
      icon: "inbox",
      title: gettext("Nothing here yet"),
      text: nil
    }

  defp state_words(:nothing_found),
    do: %{
      testid: "nothing-found",
      tone: :mute,
      icon: "search",
      title: gettext("Nothing fits these filters"),
      text: gettext("Try other words, or clear the filters to see everything.")
    }

  defp state_words(:error),
    do: %{
      testid: "error",
      tone: :bad,
      icon: "warn",
      title: gettext("This list could not be read"),
      text: gettext("Nothing is lost. Try again in a moment.")
    }

  ## Where something stands

  @doc """
  The steps a record goes through, in one line: what is done, where it stands, what is left. Each of
  `steps` is `%{label: _, state: :done | :now | :next}` with an optional `:note`. On a phone all of
  them fit in the line, and only the one it stands at has its name.
  """
  attr(:steps, :list, required: true)
  attr(:label, :string, default: nil, doc: "what the steps are of, for a screen reader")
  attr(:testid, :string, default: nil)

  @spec steps_strip(map()) :: Phoenix.LiveView.Rendered.t()
  def steps_strip(assigns) do
    ~H"""
    <ol
      class="m-0 flex list-none gap-0 p-0 sm:overflow-x-auto sm:[scrollbar-width:none]"
      aria-label={@label || gettext("Steps")}
      data-testid={@testid}
    >
      <li
        :for={{step, index} <- Enum.with_index(@steps)}
        aria-current={step.state == :now && "step"}
        class={[
          "relative flex flex-1 flex-col items-center gap-1.5 text-center sm:min-w-[104px] sm:px-1",
          (step.state == :now && "min-w-[84px] px-1") || "min-w-0"
        ]}
      >
        <span
          :if={index > 0}
          aria-hidden="true"
          class={[
            "absolute end-1/2 top-[11px] h-0.5 w-full",
            (step.state == :next && "bg-[#ecebe6]") || "bg-[#6d69e6]"
          ]}
        ></span>
        <span class={[
          "relative z-[1] flex size-6 items-center justify-center rounded-full border-2 text-[10.5px] font-extrabold",
          step_class(step.state)
        ]}>
          <.glyph :if={step.state == :done} name="check" size={12} stroke="2.6" />
          <span :if={step.state != :done}>{index + 1}</span>
        </span>
        <span class={[
          "text-[11.5px] font-bold",
          step.state != :now && "max-sm:sr-only",
          (step.state == :next && "text-[#6f6d68]") || "text-[#17161a]"
        ]}>
          {step.label}
          <span :if={step.state == :done} class="sr-only">{gettext("done")}</span>
        </span>
        <span
          :if={step[:note]}
          class={[
            "text-[10.5px] font-medium text-[#6f6d68]",
            step.state != :now && "max-sm:sr-only"
          ]}
        >{step.note}</span>
      </li>
    </ol>
    """
  end

  defp step_class(:done), do: "border-[#6d69e6] bg-[#6d69e6] text-white"
  defp step_class(:now), do: "border-[#6d69e6] bg-white text-[#4f4bcc]"
  defp step_class(:next), do: "border-[#ecebe6] bg-white text-[#6f6d68]"

  @doc """
  What happened, newest first, as a line of dots: each of `entries` is
  `%{title: _, icon: _, tone: _, note: _, at: _}`, where `at` is text already written for the reader.
  For a list a page read already; rows of a resource are `MishkaCommerceWeb.Templates.Stream`.
  """
  attr(:entries, :list, required: true)
  attr(:testid, :string, default: nil)

  @spec timeline(map()) :: Phoenix.LiveView.Rendered.t()
  def timeline(assigns) do
    ~H"""
    <ol class="m-0 list-none p-0" data-testid={@testid}>
      <li :for={entry <- @entries} class="group">
        <.timeline_row
          title={entry.title}
          icon={entry[:icon] || "dots"}
          tone={entry[:tone] || :mute}
          note={entry[:note]}
          at={entry[:at]}
        />
      </li>
    </ol>
    """
  end

  @doc "One row of a timeline: its mark, what happened, a note, and when."
  attr(:title, :any, required: true)
  attr(:icon, :string, default: "dots")
  attr(:tone, :atom, default: :mute, values: @tones)
  attr(:note, :any, default: nil)
  attr(:at, :string, default: nil)
  slot(:inner_block)

  @spec timeline_row(map()) :: Phoenix.LiveView.Rendered.t()
  def timeline_row(assigns) do
    ~H"""
    <div class="grid grid-cols-[26px_minmax(0,1fr)_auto] gap-2.5">
      <span class="flex flex-col items-center">
        <span class={[
          "flex size-[26px] flex-none items-center justify-center rounded-full",
          Design.tone(@tone).bg,
          Design.tone(@tone).fg
        ]}>
          <.glyph name={@icon} size={13} stroke="2" />
        </span>
        <span aria-hidden="true" class="min-h-3 w-0.5 flex-1 bg-[#ecebe6] group-last:hidden"></span>
      </span>
      <span class="min-w-0 pb-3.5">
        <span class="block text-[12.5px] font-bold [overflow-wrap:anywhere] text-[#17161a]">
          {@title}
        </span>
        <span
          :if={@note}
          class="mt-0.5 block text-[11.5px] font-medium [overflow-wrap:anywhere] text-[#6f6d68]"
        >
          {@note}
        </span>
        {render_slot(@inner_block)}
      </span>
      <span :if={@at} class={["pt-1 text-[10.5px] whitespace-nowrap text-[#5c5a54]", mono_font()]}>
        {@at}
      </span>
    </div>
    """
  end

  ## Charts

  @doc """
  A handful of numbers as small bars, the last one strong: how a product sold the last weeks. `label`
  says it in words, for a screen reader and on hover.
  """
  attr(:values, :list, required: true)
  attr(:label, :string, required: true)
  attr(:class, :any, default: "h-6 w-[74px]")

  @spec spark(map()) :: Phoenix.LiveView.Rendered.t()
  def spark(assigns) do
    assigns = assign(assigns, :top, Enum.max([1 | assigns.values]))

    ~H"""
    <span
      role="img"
      aria-label={@label}
      title={@label}
      class={["inline-flex items-end gap-0.5", @class]}
    >
      <span
        :for={{value, index} <- Enum.with_index(@values)}
        class={[
          "min-h-0.5 flex-1 rounded-t-[2px]",
          (index == length(@values) - 1 && "bg-[#6d69e6]") || "bg-[#b9b6f2]"
        ]}
        style={"height: #{share(value, @top)}%"}
      ></span>
    </span>
    """
  end

  @doc """
  Named amounts as bars under each other, longest first as the page gives them: each of `rows` is
  `%{label: _, value: _, shown: _}`, `shown` the value as text, with `:note` and `:navigate`.
  """
  attr(:rows, :list, required: true)
  attr(:testid, :string, default: nil)

  @spec bars(map()) :: Phoenix.LiveView.Rendered.t()
  def bars(assigns) do
    assigns = assign(assigns, :top, Enum.max([1 | Enum.map(assigns.rows, & &1.value)]))

    ~H"""
    <ul class="m-0 flex list-none flex-col gap-3 p-0" data-testid={@testid}>
      <li :for={row <- @rows}>
        <div class="flex items-baseline justify-between gap-3 text-[12.5px]">
          <.link
            :if={row[:navigate]}
            navigate={row.navigate}
            class="truncate font-bold text-[#17161a] no-underline hover:text-[#4f4bcc]"
          >
            {row.label}
          </.link>
          <span :if={!row[:navigate]} class="truncate font-bold text-[#17161a]">{row.label}</span>
          <span class={["font-semibold whitespace-nowrap text-[#17161a]", space_font()]}>
            {row.shown}
            <span :if={row[:note]} class="ms-1 text-[11px] font-medium text-[#6f6d68]">
              {row.note}
            </span>
          </span>
        </div>
        <div aria-hidden="true" class="mt-1.5 h-2 overflow-hidden rounded-full bg-[#f2f1ec]">
          <div class="h-full rounded-full bg-[#6d69e6]" style={"width: #{share(row.value, @top)}%"}>
          </div>
        </div>
      </li>
    </ul>
    """
  end

  @doc """
  A number over time as a line, with the time before it as a pale dashed one. `points` and `before`
  are `[%{label: _, value: _, shown: _}]`. Every point can be read by hovering it, and by a screen
  reader as a list. `ticks` are the words at its lines, from the top one down, of the same height apart, and `last` stands under the
  last point in the place of its label.
  """
  attr(:points, :list, required: true)
  attr(:before, :list, default: [])
  attr(:label, :string, required: true)
  attr(:ticks, :list, default: [])
  attr(:last, :string, default: nil)
  attr(:height, :integer, default: 180)
  attr(:testid, :string, default: nil)

  @spec line_chart(map()) :: Phoenix.LiveView.Rendered.t()
  def line_chart(assigns) do
    top = Enum.max([1 | Enum.map(assigns.points ++ assigns.before, & &1.value)])

    assigns =
      assign(assigns,
        now: places(assigns.points, top),
        past: places(assigns.before, top),
        lines: lines(length(assigns.ticks)),
        ends: ends(assigns)
      )

    ~H"""
    <figure class="m-0" data-testid={@testid}>
      <figcaption class="sr-only">{@label}</figcaption>
      <ul class="sr-only">
        <li :for={point <- @points}>{point.label}: {point.shown}</li>
      </ul>
      <div
        class={["relative", @ticks != [] && "ms-14"]}
        style={"height: #{@height}px"}
        aria-hidden="true"
      >
        <span
          :for={{tick, y} <- Enum.zip(@ticks, @lines)}
          class={[
            "absolute end-full -translate-y-1/2 pe-2 text-[10px] whitespace-nowrap text-[#6f6d68]",
            mono_font()
          ]}
          style={"top: #{y}%"}
        >
          {tick}
        </span>
        <svg
          viewBox="0 0 100 100"
          preserveAspectRatio="none"
          class="absolute inset-0 size-full rtl:-scale-x-100"
        >
          <polygon
            :if={match?([_one, _two | _more], @now)}
            points={"0,96 " <> polyline(@now) <> " 100,96"}
            fill="#6d69e6"
            fill-opacity="0.09"
          />
          <line
            :for={y <- @lines}
            x1="0"
            x2="100"
            y1={y}
            y2={y}
            stroke="#f0efea"
            stroke-width="1"
            vector-effect="non-scaling-stroke"
          />
          <polyline
            :if={@past != []}
            points={polyline(@past)}
            fill="none"
            stroke="#c9c6f2"
            stroke-width="1.5"
            stroke-dasharray="4 4"
            vector-effect="non-scaling-stroke"
          />
          <polyline
            points={polyline(@now)}
            fill="none"
            stroke="#6d69e6"
            stroke-width="2"
            stroke-linejoin="round"
            vector-effect="non-scaling-stroke"
          />
        </svg>
        <span
          :for={{point, {x, y}} <- Enum.zip(@points, @now)}
          class="group/point absolute top-0 h-full w-3 -translate-x-1/2 rtl:translate-x-1/2"
          style={"inset-inline-start: #{x}%"}
        >
          <span
            class="absolute left-1/2 size-2 -translate-1/2 rounded-full bg-[#6d69e6] opacity-0 group-hover/point:opacity-100"
            style={"top: #{y}%"}
          ></span>
          <span
            class={[
              "pointer-events-none absolute left-1/2 z-[2] hidden -translate-x-1/2 translate-y-2 rounded-lg px-2 py-1 text-[11px] font-bold whitespace-nowrap text-white group-hover/point:block",
              dark_block()
            ]}
            style={"top: #{y}%"}
          >
            {point.label}: {point.shown}
          </span>
        </span>
      </div>
      <div
        aria-hidden="true"
        class={[
          "mt-1.5 flex justify-between text-[10px] text-[#6f6d68]",
          @ticks != [] && "ms-14",
          mono_font()
        ]}
      >
        <span :for={label <- @ends}>{label}</span>
      </div>
    </figure>
    """
  end

  defp lines(ticks) when ticks < 2, do: [4, 50, 96]

  defp lines(ticks),
    do: for(line <- 0..(ticks - 1), do: Float.round(4 + 92 * line / (ticks - 1), 2))

  defp ends(%{points: []}), do: []
  defp ends(%{points: [only], last: last}), do: [last || only.label]

  defp ends(%{points: [first | _more] = points, last: last}),
    do: [first.label, last || List.last(points).label]

  defp places([], _top), do: []

  defp places(points, top) do
    gap = 100 / max(length(points) - 1, 1)

    points
    |> Enum.with_index()
    |> Enum.map(fn {%{value: value}, index} ->
      {Float.round(index * gap, 2), Float.round(96 - value / top * 92, 2)}
    end)
  end

  defp polyline(places), do: Enum.map_join(places, " ", fn {x, y} -> "#{x},#{y}" end)

  defp share(_value, top) when top <= 0, do: 0

  defp share(value, top),
    do: value |> max(0) |> min(top) |> Kernel./(top) |> Kernel.*(100) |> round()

  @doc """
  How full something is: `value` of `max`, in the colour of `tone`. `label` is what it measures and
  `shown` the value in words ("12 of 50 used"), read out as the meter's value.
  """
  attr(:value, :any, required: true)
  attr(:max, :any, required: true)
  attr(:label, :string, required: true)
  attr(:shown, :string, required: true)
  attr(:tone, :atom, default: :info, values: @tones)
  attr(:class, :any, default: "h-2 w-full")

  @spec meter(map()) :: Phoenix.LiveView.Rendered.t()
  def meter(assigns) do
    ~H"""
    <span
      role="meter"
      aria-label={@label}
      aria-valuemin="0"
      aria-valuemax={@max}
      aria-valuenow={@value}
      aria-valuetext={@shown}
      title={@shown}
      class={["block overflow-hidden rounded-full bg-[#f2f1ec]", @class]}
    >
      <span
        class={["block h-full rounded-full", Design.tone(@tone).dot]}
        style={"width: #{share(@value, @max)}%"}
      ></span>
    </span>
    """
  end

  ## Choosing and switching

  @doc "A titled group of a drawer or a long card, with a line of help."
  attr(:title, :string, required: true)
  attr(:help, :string, default: nil)
  attr(:testid, :string, default: nil)
  slot(:inner_block, required: true)

  @spec drawer_section(map()) :: Phoenix.LiveView.Rendered.t()
  def drawer_section(assigns) do
    ~H"""
    <section
      class="border-t border-[#f0efea] py-4 first:border-t-0 first:pt-0"
      data-testid={@testid}
    >
      <h3 class="m-0 text-[13px] font-bold text-[#17161a]">{@title}</h3>
      <p :if={@help} class="mt-0.5 mb-0 text-xs font-medium text-[#6f6d68]">{@help}</p>
      <div class="mt-3">{render_slot(@inner_block)}</div>
    </section>
    """
  end

  @doc """
  A switch: on or off at once, with no form. `label` names it for a screen reader. A `locked` one
  shows its state and a padlock and cannot be pressed; `reason` says why. `rest` carries `phx-click`.
  """
  attr(:on, :boolean, required: true)
  attr(:label, :string, required: true)
  attr(:locked, :boolean, default: false)
  attr(:reason, :string, default: nil)
  attr(:rest, :global)

  @spec toggle(map()) :: Phoenix.LiveView.Rendered.t()
  def toggle(assigns) do
    ~H"""
    <button
      type="button"
      role="switch"
      aria-checked={to_string(@on)}
      aria-label={@label}
      aria-disabled={@locked && "true"}
      title={@reason}
      class={[
        "relative h-[22px] w-[38px] flex-none rounded-[11px] border-0 p-0 transition-colors phx-click-loading:opacity-60 before:absolute before:-inset-[11px] before:content-['']",
        toggle_class(@on, @locked)
      ]}
      {(@locked && Map.drop(@rest, [:"phx-click"])) || @rest}
    >
      <span class={[
        "absolute top-0.5 flex size-[18px] items-center justify-center rounded-full bg-white text-[#6f6d68] shadow-[0_1px_2px_rgba(30,28,24,0.2)] transition-[inset-inline-start]",
        (@on && "start-[18px]") || "start-0.5"
      ]}>
        <.glyph :if={@locked} name="lock" size={10} stroke="2.2" />
      </span>
    </button>
    """
  end

  defp toggle_class(true, true), do: "cursor-not-allowed bg-[#b9b6f2]"
  defp toggle_class(false, true), do: "cursor-not-allowed bg-[#e4e2dc]"
  defp toggle_class(true, false), do: "cursor-pointer bg-[#4f4bcc]"
  defp toggle_class(false, false), do: "cursor-pointer bg-[#a8a5a0]"

  @doc "A line with a title, what it does in plain words, and its switch (`toggle/1`)."
  attr(:on, :boolean, required: true)
  attr(:title, :string, required: true)
  attr(:help, :string, default: nil)
  attr(:locked, :boolean, default: false)
  attr(:reason, :string, default: nil)
  attr(:first, :boolean, default: false, doc: "the switch before its words, as in a narrow card")
  attr(:testid, :string, default: nil)
  attr(:rest, :global)

  @spec toggle_row(map()) :: Phoenix.LiveView.Rendered.t()
  def toggle_row(assigns) do
    ~H"""
    <div class={[
      "flex items-start gap-4 py-3",
      (@first && "flex-row-reverse justify-end gap-3") || "justify-between"
    ]}>
      <div class="min-w-0">
        <div class="text-[13px] font-bold text-[#17161a]">{@title}</div>
        <div :if={@help} class="mt-0.5 text-xs font-medium text-[#6f6d68]">{@help}</div>
        <div :if={@locked && @reason} class="mt-0.5 text-[11.5px] font-semibold text-[#8a5a00]">
          {@reason}
        </div>
      </div>
      <.toggle
        on={@on}
        label={@title}
        locked={@locked}
        reason={@reason}
        data-testid={@testid}
        {@rest}
      />
    </div>
    """
  end

  @doc """
  A few big choices, each with an icon, a name and what it means, the chosen one framed. Each of
  `options` is `%{value: _, title: _, text: _, icon: _}`; a press sends `event` with
  `phx-value-option`. For a choice of a page; inside a form the field type draws its own.
  """
  attr(:options, :list, required: true)
  attr(:value, :any, default: nil)
  attr(:event, :string, required: true)
  attr(:target, :any, default: nil)
  attr(:label, :string, required: true)
  attr(:testid, :string, required: true)

  @spec choice_cards(map()) :: Phoenix.LiveView.Rendered.t()
  def choice_cards(assigns) do
    ~H"""
    <div
      role="group"
      aria-label={@label}
      class="grid grid-cols-[repeat(auto-fit,minmax(200px,1fr))] gap-2.5"
      data-testid={@testid}
    >
      <button
        :for={option <- @options}
        type="button"
        phx-click={@event}
        phx-target={@target}
        phx-value-option={option.value}
        aria-pressed={to_string(chosen?(option, @value))}
        data-testid={"#{@testid}-#{option.value}"}
        class={[
          "flex cursor-pointer items-start gap-3 rounded-[14px] border-[1.5px] p-3.5 text-start transition-colors",
          (chosen?(option, @value) && "border-[#6d69e6] bg-[#faf9ff]") ||
            "border-[#ecebe6] bg-white hover:border-[#dcdad3]"
        ]}
      >
        <.tile
          :if={option[:icon]}
          icon={option.icon}
          tone={(chosen?(option, @value) && :info) || :mute}
        />
        <span class="min-w-0">
          <span class="block text-[13px] font-bold text-[#17161a]">{option.title}</span>
          <span :if={option[:text]} class="mt-0.5 block text-xs font-medium text-[#6f6d68]">
            {option.text}
          </span>
        </span>
      </button>
    </div>
    """
  end

  defp chosen?(option, value), do: to_string(option.value) == to_string(value)
end
