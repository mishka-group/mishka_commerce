import pathlib,re,sys
sys.path.insert(0,'.'); import pages as P
out=pathlib.Path('out'); bad=0
HEADS=['## What it is for','## Where it sits','## What it holds','## Tabs and filters','## Forms','## Actions','## States','## Live','## Rules','## Data','## How to build it','## Depends on','## Decisions taken in the design','## Done when']
for f in sorted(out.glob('0*.md')):
    t=f.read_text(); L=t.split('\n'); errs=[]
    if L[1]!='---': errs.append('line2')
    if re.search('[—–]',t): errs.append('dash')
    if re.search(r'/private/|/Users/|scratchpad|kit2|\.page\b|canvas|claude\.ai|Iran|Persian|\bboard\b',t): errs.append('words:'+','.join(sorted(set(re.findall(r'/private/|/Users/|scratchpad|kit2|\.page\b|canvas|claude\.ai|Iran|Persian|\bboard\b',t)))))
    nums=[int(x) for x in re.findall(r'#(\d+)\b',t)]
    if any(n<1 or n>69 for n in nums): errs.append('num>69:'+str(sorted(set(n for n in nums if n>69))))
    if '-page-' in f.name:
        name=f.name.split('-page-')[1][:-3]; no=int(f.name[:3])
        if P.PAGE_NO.get(name)!=no: errs.append('number mismatch')
        row=[p for p in P.PAGES if p[0]==name][0]
        if L[0]!=f"Page: {row[1]}: {row[2]}": errs.append('title: '+L[0][:70])
        st=P.STAGE_NO[row[3]]
        if not L[2].startswith(f"Part of #{st}, in the plan #1."): errs.append('first line: '+L[2][:60])
        miss=[h for h in HEADS if h not in t]
        if miss: errs.append('missing '+';'.join(miss))
        if not t.rstrip().endswith('<!-- design-pictures:start -->\n<!-- design-pictures:end -->'): errs.append('markers')
        if len(L)<100 or len(L)>175: errs.append('lines %d'%len(L))
    if errs: bad+=1; print(f.name, errs)
print('files', len(list(out.glob('0*.md'))), 'with problems', bad)
