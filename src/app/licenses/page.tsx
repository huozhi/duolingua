import type { Metadata } from "next";
import Link from "next/link";
import manifest from "../../../data/dict/manifest.json";
import styles from "./licenses.module.css";

export const metadata: Metadata = {
  title: "Sources and licenses — duolingua",
  description: "Credits and licenses for the offline dictionary.",
};

export default function Licenses() {
  const { coverage, version, generatedAt, sources } = manifest;

  return (
    <main className={styles.credits}>
      <Link href="/">← duolingua</Link>
      <h1>Sources and licenses</h1>
      <p>
        The offline dictionary indexes {coverage.lemmas.toLocaleString("en")} German entries
        from snapshot {version}, built on {generatedAt.slice(0, 10)}.
        The database includes inflected forms, reverse lookups, pinyin and editorial corrections.
      </p>
      {sources.map((source) => (
        <section key={source.id}>
          <h2><a href={source.url}>{source.title}</a></h2>
          <p>{source.use}.</p>
          <p>{source.attribution} · <a href={source.licenseUrl}>{source.license}</a></p>
        </section>
      ))}
      <p>
        The compiled dictionary is distributed under{" "}
        <a href="https://creativecommons.org/licenses/by-sa/4.0/">CC BY-SA 4.0</a>.
      </p>
    </main>
  );
}
