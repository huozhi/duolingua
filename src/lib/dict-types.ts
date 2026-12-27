/** Coarse part-of-speech categories, tuned for German. */
export const POS = [
  "noun",
  "verb",
  "auxiliary-verb",
  "modal-verb",
  "adjective",
  "adverb",
  "article",
  "pronoun",
  "preposition",
  "conjunction",
  "numeral",
  "particle",
  "interjection",
  "punctuation",
  "other",
] as const;

export type Pos = (typeof POS)[number];

export const GENDER = ["masculine", "feminine", "neuter"] as const;
export const CASE = ["nominative", "accusative", "dative", "genitive"] as const;
export const NUMBER = ["singular", "plural"] as const;

export type Gender = (typeof GENDER)[number];
export type Case = (typeof CASE)[number];
export type GrammaticalNumber = (typeof NUMBER)[number];
export type Person = "1" | "2" | "3";

export type Target = "en" | "es" | "zh";

/** One dictionary candidate for a word in one target language. */
export type Gloss = {
  /** The translated word or short phrase. */
  text: string;
  /** Mandarin reading, only ever set for Chinese glosses. */
  pinyin?: string;
};

/** Per-target gloss candidates, most likely first. Empty array means "not found". */
export type Glosses = Record<Target, Gloss[]>;

export function emptyGlosses(): Glosses {
  return { en: [], es: [], zh: [] };
}
