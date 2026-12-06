// codec/reply: a reply from dev/neural, as a list of (term source, ops it used). JSON in the shape schema.am draws, or false when it is not that.
const ops: string[] = [];
const term = (j: any): string =>
  typeof j === 'number' || typeof j === 'boolean' ? String(j)
  : Array.isArray(j) ? '(' + j.map(term).join(' ') + ')'
  : 's' in j ? JSON.stringify(j.s)
  : 'ref' in j ? j.ref
  : '(' + ['op' in j ? (ops.push(j.op), j.op) : j.name, ...j.args.map(term)].join(' ') + ')';
export default {
  decode: (s: string) => {
    let j: any;
    try { j = JSON.parse(s); } catch { return false; }
    if (!Array.isArray(j?.terms)) return false;
    return j.terms.map((t: any) => { ops.length = 0; const src = term(t); return [src, [...ops]]; });
  },
  encode: (v: unknown) => JSON.stringify(v),
};
