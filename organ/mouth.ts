// organ/mouth: says something to whoever is there, on stdout.
export default (words: unknown) => { console.log(typeof words === 'string' ? words : JSON.stringify(words)); return true; };
