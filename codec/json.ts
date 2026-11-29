// codec/json: JSON as data. An object becomes a list of (key value) pairs.
const from = (j: any): any => Array.isArray(j) ? j.map(from)
  : j !== null && typeof j === 'object' ? Object.entries(j).map(([k, v]) => [k, from(v)]) : j ?? false;
const to = (v: any): any => Array.isArray(v) ? v.map(to) : v?.sym ?? v;
export default {
  decode: (s: string) => from(JSON.parse(s)),
  encode: (v: any) => JSON.stringify(to(v), null, 2) + '\n',
};
