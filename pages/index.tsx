import Head from "../src/site/head";
import WordExample from "../src/site/word-example";
import "../src/site/home.css";

const repository = "https://github.com/huozhi/duolingua";

export default function Home() {
  return (
    <div className="page" lang="en">
      <Head
        title="duolingua — Offline dictionary for Mac"
        description="Look up German words and inflections with English, Spanish and Chinese meanings on your Mac."
      />
      <main>
        <section className="intro">
          <img src="/icon.svg" alt="" width={84} height={71} />
          <h1>duolingua</h1>
          <p>An offline dictionary for Mac. Look up German words and their meanings in English, Spanish and Chinese.</p>
          <a className="download" href={repository + "/releases/latest"}>
            <svg width="17" height="20" viewBox="0 0 17 20" fill="currentColor" aria-hidden="true">
              <path d="M12.6 0c.1 2.4-1.8 4.5-4.1 4.6C8.3 2.5 10.3.2 12.6 0ZM16.7 14.6c-.5 1.6-2.3 5.3-4.3 5.3-1.1 0-2-1-3.6-1s-2.5 1-3.6 1C3 19.9.1 14.8.1 10.6.1 7.3 2.2 5 5 5c1.4 0 2.7 1 3.6 1 1 0 2.4-1.1 4-1.1 1.6 0 2.9.7 3.8 2-3.4 2-3.1 6.3.3 7.7Z" />
            </svg>
            Download for Mac
          </a>
          <p className="note">Apple silicon · macOS 26+ · <a href={repository + "#install"}>Install via curl</a></p>
        </section>
        <WordExample />
      </main>
      <footer>
        <span>duolingua for macOS</span>
        <nav>
          <a href="/licenses">Sources</a>
          <a href={repository + "/releases"}>Releases</a>
          <a href={repository}>GitHub</a>
        </nav>
      </footer>
    </div>
  );
}
