"use client";

import { useState } from "react";
import styles from "./home.module.css";

const words = [
  ["Wir", "wir", "pronoun", "we", "nosotros, nosotras", "我们", "wǒmen"],
  ["haben", "haben", "auxiliary verb", "have", "haber", "（完成时助动词）", ""],
  ["die", "die", "definite article · plural", "the", "las, los", "（定冠词）", ""],
  ["Berge", "der Berg", "noun · plural Berge", "mountain", "montaña", "山", "shān"],
  ["gesehen", "sehen", "verb · past participle gesehen", "see", "ver", "看见", "kànjiàn"],
];

export default function WordExample() {
  const [selected, select] = useState(3);
  const [, lemma, grammar, english, spanish, chinese, pinyin] = words[selected];

  return (
    <section className={styles.sample} aria-label="Interactive dictionary example">
      <h2>Choose a word</h2>
      <p className={styles.sentence} lang="de">
        {words.map(([word], index) => (
          <button key={word} aria-pressed={index === selected} onClick={() => select(index)}>
            {word}
          </button>
        ))}.
      </p>
      <div aria-live="polite" aria-atomic="true">
        <h3 lang="de">{lemma}</h3>
        <p className={styles.grammar}>{grammar}</p>
        <dl>
          <div><dt>English</dt><dd>{english}</dd></div>
          <div><dt>Español</dt><dd lang="es">{spanish}</dd></div>
          <div><dt>中文</dt><dd lang="zh-Hans">{chinese} <small>{pinyin}</small></dd></div>
        </dl>
      </div>
    </section>
  );
}
