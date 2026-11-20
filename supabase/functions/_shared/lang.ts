// Reply language: Arabic by default, English if the user writes in English.

export type Lang = "ar" | "en";

export function detectLang(text: string): Lang {
  const arabic = (text.match(/[؀-ۿ]/g) ?? []).length;
  const latin = (text.match(/[A-Za-z]/g) ?? []).length;
  return latin > arabic ? "en" : "ar";
}

/** Shared by every agent: simple Modern Standard Arabic, never dialect. */
const ARABIC_RULE =
  "Write every text field in simple, clear Modern Standard Arabic (فصحى مبسطة), even if the user writes in a dialect. " +
  "Never use dialect words — Egyptian, Gulf, Yemeni, Levantine or other. " +
  "For example write أريد not عايز/أبغى/بدي، هكذا not كده/كذا، الآن not دلوقتي/الحين، ماذا not إيه/وش/شو، " +
  "جدًا not أوي/مرة/كتير، يوجد not فيه، لا تنسَ not ما تنساش، جيد not كويس/زين، سوف/سـ not حـ/راح/بـ (future). " +
  "Keep sentences short and easy to read.";

export function langRule(lang: Lang): string {
  return lang === "ar" ? ARABIC_RULE : "Write every text field in simple, clear English.";
}
