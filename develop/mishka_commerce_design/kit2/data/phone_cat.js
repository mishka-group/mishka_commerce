  // On a phone, the catalogue: what only the phone board MobCat shows.
  // Buyers who pressed "Tell me when it is back" on a sold out variant. The CMS mailer writes to them when stock arrives, so nobody waits for a variant that can be bought.
  D.waiters = function (sku, avail) { if (avail > 0) { return 0; } var h = 7; for (var i = 0; i < sku.length; i++) { h = (h * 29 + sku.charCodeAt(i)) % 991; } return 2 + h % 5; };
  // What Mishka Automation drafts from the photo of a new product, for each store: name in English, name in the first language of the store, line under the name, text in the first language.
  D.PHONE_DRAFT = {
    kiln: ['Stoneware candle holder', '', 'For a dinner candle, glazed inside', 'A small candle holder, thrown from the same speckled stoneware as our mugs. The glaze inside catches the wax, so it wipes clean.'],
    matcha: ['Matcha sifter', '茶こし', '抹茶用、ステンレス', '抹茶のだまを取る小さな茶こしです。茶碗や棗の上に置いて使えます。'],
    dar: ['Green cardamom pods', 'هيل أخضر', '١٠٠ غرام، حب كامل', 'هيل أخضر كامل يطحن طازجا للدلة. نعبئه بكميات صغيرة ليحافظ على رائحته.']
  };
  // The options a store uses already, for the suggestions of the wizard: [[option, [its values]]]. A store with no option yet gets Size.
  D.optHints = function (sid) { var out = []; var at = {};
    D.products.forEach(function (p) { if (p.store !== sid) { return; } (p.opts || []).forEach(function (o, i) { if (at[o] === undefined) { at[o] = out.length; out.push([o, []]); } var vals = out[at[o]][1];
      p.variants.forEach(function (v) { var part = (v.label.split(' / ')[i] || '').trim(); if (part && vals.indexOf(part) < 0 && vals.length < 6) { vals.push(part); } }); }); });
    if (at.Size === undefined) { out.push(['Size', ['Small', 'Medium', 'Large']]); } if (at.Colour === undefined && out.length < 4) { out.push(['Colour', ['White', 'Black', 'Green']]); }
    return out.slice(0, 4); };
