import "./globals.css";

export default function Head({ title, description }: { title: string; description: string }) {
  return (
    <>
      <title>{title}</title>
      <meta name="description" content={description} />
      <meta name="theme-color" media="(prefers-color-scheme: light)" content="#fcfbf7" />
      <meta name="theme-color" media="(prefers-color-scheme: dark)" content="#1c1b19" />
    </>
  );
}
