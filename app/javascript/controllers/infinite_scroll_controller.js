import { Controller } from "@hotwired/stimulus";

// 一覧の末尾（sentinel）が画面に近づいたら次のページを読み込み、カードを追加する。
// 次のページは通常の HTML（?page=N）をそのまま取得し、同じ構造の中から
// entries と次のページの URL を取り出す。JS が動かない環境では sentinel 内の
// 「もっと見る」リンクで次のページへ移動できる。
export default class extends Controller {
  static targets = ["entries", "sentinel", "status"];
  static values = { nextUrl: String };

  connect() {
    this.loading = false;
    if (!this.hasNextUrlValue || !this.nextUrlValue) {
      this.finish();
      return;
    }
    if (!("IntersectionObserver" in window)) return;

    this.observer = new IntersectionObserver(
      (entries) => {
        if (entries.some((entry) => entry.isIntersecting)) this.loadMore();
      },
      { rootMargin: "600px 0px" }
    );
    this.observer.observe(this.sentinelTarget);
  }

  disconnect() {
    this.observer?.disconnect();
  }

  // 「もっと見る」リンクのクリックでも読み込む（ページ遷移はしない）
  load(event) {
    event?.preventDefault();
    this.loadMore();
  }

  async loadMore() {
    if (this.loading || !this.nextUrlValue) return;
    this.loading = true;
    this.showStatus("読み込み中…");

    try {
      const response = await fetch(this.nextUrlValue, {
        headers: { Accept: "text/html" },
        credentials: "same-origin",
      });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);

      const html = await response.text();
      const doc = new DOMParser().parseFromString(html, "text/html");
      const next = doc.querySelector('[data-controller~="infinite-scroll"]');
      const nextEntries = next?.querySelector('[data-infinite-scroll-target="entries"]');

      if (nextEntries) {
        this.entriesTarget.append(...Array.from(nextEntries.children));
      }

      // Turbo のキャッシュ（戻るボタン）でも続きから読み込めるよう、属性として更新する
      this.nextUrlValue = next?.getAttribute("data-infinite-scroll-next-url-value") || "";
      this.updateFallbackLink();

      if (!this.nextUrlValue) {
        this.finish();
      } else {
        this.hideStatus();
      }
    } catch (error) {
      console.error("[infinite-scroll] failed to load next page", error);
      this.showStatus("読み込めませんでした。「もっと見る」を押して再度お試しください。");
    } finally {
      this.loading = false;
    }
  }

  updateFallbackLink() {
    const link = this.sentinelTarget.querySelector("a");
    if (link && this.nextUrlValue) link.href = this.nextUrlValue;
  }

  finish() {
    this.observer?.disconnect();
    if (this.hasSentinelTarget) this.sentinelTarget.remove();
  }

  showStatus(message) {
    if (!this.hasStatusTarget) return;
    this.statusTarget.textContent = message;
    this.statusTarget.classList.remove("hidden");
  }

  hideStatus() {
    if (!this.hasStatusTarget) return;
    this.statusTarget.textContent = "";
    this.statusTarget.classList.add("hidden");
  }
}
