  // Import and export, the same on every board, so an ERP connector (SAP, a direct store delivery module) or a
  // spreadsheet can take every kind of record in and out. Formats and targets are a plugin point.
  D.IO_FMT = [['csv', 'CSV'], ['xlsx', 'Excel (.xlsx)'], ['json', 'JSON, as the API gives it'], ['erp', 'ERP connector plugin (SAP and others)']];
  D.io = function (H, o) {
    var sim = H.sim; var one = !!o.one; var noun = o.what; var cols = o.cols || ['Id', 'Name', 'State', 'Created', 'Changed'];
    var rows = [['all', one ? 'Only this ' + o.one : 'Everything, ' + D.many(o.all || 0, 'row')]];
    if (!one && o.shown !== undefined && o.shown !== o.all) { rows.push(['shown', 'What the filters show, ' + D.many(o.shown, 'row')]); }
    if (!one && o.picked) { rows.push(['picked', 'The ticked rows, ' + o.picked]); }
    var exportOnly = one || !!o.noImport; var fields = [];
    if (!one && !o.noImport) { fields.push({ k: 'do', label: 'What to do', kind: 'seg', val: 'export', cols: 2, span: 2, opts: [['export', 'Export', 'Take ' + noun + ' out as a file'], ['import', 'Import', 'Bring ' + noun + ' in from a file']] }); }
    fields.push({ k: 'rows', label: 'Which rows', kind: 'select', val: o.picked ? 'picked' : 'all', opts: rows, when: { k: 'do', is: 'export' } });
    fields.push({ k: 'fmt', label: 'Format', kind: 'select', val: 'csv', opts: D.IO_FMT, when: { k: 'do', is: 'export' }, help: 'A plugin can add a format or a place to send it to.' });
    fields.push({ k: 'cols', label: 'Columns', kind: 'multi', val: cols.slice(), opts: cols.map(function (c) { return [c, c]; }), span: 2, req: true, reqText: 'Pick at least one column.', when: { k: 'do', is: 'export' } });
    fields.push({ k: 'ids', label: 'Keep the ids in the file', kind: 'toggle', val: true, span: 2, note: exportOnly ? 'With them another system finds the same rows again.' : 'With them an import finds the same rows again, also in another system.', when: { k: 'do', is: 'export' } });
    if (!one && !o.noImport) {
      fields.push({ k: 'src', label: 'From', kind: 'select', val: 'file', opts: [['file', 'A file from this computer'], ['url', 'A link to a file'], ['erp', 'ERP connector plugin (SAP and others)']], when: { k: 'do', is: 'import' } });
      fields.push({ k: 'file', label: 'File or link', req: true, len: 120, ph: (o.file || 'rows') + '.csv', when: [{ k: 'do', is: 'import' }, { k: 'src', not: 'erp' }], check: function (v) { return /\.(csv|xlsx|json)(\?.*)?$/i.test(String(v).trim()) ? '' : 'A .csv, .xlsx or .json file.'; } }); // the ERP connector brings the rows itself: no file
      fields.push({ k: 'mode', label: 'Rows that already exist', kind: 'select', val: 'both', opts: [['both', 'Update them, and add the new ones'], ['add', 'Leave them, only add new ones'], ['upd', 'Update them, add nothing']], when: { k: 'do', is: 'import' } });
      fields.push({ k: 'key', label: 'Find a row by', kind: 'select', val: (o.match || ['Id'])[0], opts: (o.match || ['Id']).map(function (m) { return [m, m]; }), when: { k: 'do', is: 'import' } });
      fields.push({ k: 'dry', label: 'Try it first', kind: 'toggle', val: true, span: 2, note: 'Reads the file and says what would change. Nothing is saved.', when: { k: 'do', is: 'import' } });
    }
    fields.push({ k: 'about', kind: 'info', span: 2, label: exportOnly ? 'The file has the same shape as the API. A long export goes on in the background: it is listed in Activity of the CMS and the notification centre tells you when it ends.' : 'Every board of Commerce has this, with the same file shapes as the API. A long run goes on in the background: it is listed in Activity of the CMS and the notification centre tells you when it ends.' });
    H.forms.io = { title: one ? 'Export this ' + o.one : (exportOnly ? 'Export ' + noun : 'Import and export ' + noun), sub: sim.all ? (one ? 'One file with everything of this ' + o.one + '.' : (exportOnly ? 'All stores, in one file with a "store" column.' : 'All stores. An import goes into one store: the file names it in the "store" column.')) : 'In ' + sim.store.name.replace(/\.$/, '') + '.', icon: 'swap', w: 640, submit: 'Go on', busy: 'Working…', fields: fields,
      done: function (v) {
        var day = '2026-12-02'; var name = (o.file || 'rows') + '-' + (sim.all ? 'all' : sim.site) + '-' + day;
        if ((v.do || 'export') === 'export') { var n = one ? 1 : (v.rows === 'shown' ? o.shown : (v.rows === 'picked' ? (o.picked || 0) : (o.all || 0)));
          if (!n) { H.toast('Nothing to export: no row fits. Take a filter away or pick other rows.', { tone: 'warn' }); return; }
          if (v.fmt === 'erp') { H.toast('No ERP connector is installed. It is a plugin: once it is on, ' + noun + ' can go to SAP from here or on a schedule.', { tone: 'warn' }); return; }
          H.toast(name + '.' + v.fmt + ' is ready: ' + D.many(n, 'row') + ', ' + D.many((v.cols || []).length + (v.ids ? 1 : 0), 'column') + '.', { tone: 'ok' }); return; }
        if (v.src === 'erp') { H.toast('No ERP connector is installed. It is a plugin: once it is on, it brings ' + noun + ' in from SAP by itself.', { tone: 'warn' }); return; }
        var k = 0; String(v.file).split('').forEach(function (ch) { k = (k * 31 + ch.charCodeAt(0)) % 9973; }); var read = 12 + k % 60; var bad = k % 3; var upd = v.mode === 'add' ? 0 : Math.round(read * 0.4); var add = v.mode === 'upd' ? 0 : read - Math.round(read * 0.4) - bad;
        var what = D.many(read, 'row') + ' read: ' + add + ' to add, ' + upd + ' to update' + (bad ? ', ' + bad + ' with a problem (such as row ' + (3 + k % 9) + ': an empty ' + String(v.key).toLowerCase() + ')' : '') + '.';
        if (v.dry) { H.toast('A try only, nothing is saved. ' + what, { tone: bad ? 'warn' : 'info', ms: 9000 }); return; }
        H.toast('The import runs in the background. ' + what + ' The run is in Activity, and the notification centre tells you when it ends.', { tone: 'ok', ms: 9000 });
      } };
    return H.form('io', { do: 'export' });
  };
