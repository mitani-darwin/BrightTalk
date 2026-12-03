module.exports = {
  content: [
    "./app/views/**/*.erb",
    "./app/helpers/**/*.rb",
    "./app/javascript/**/*.js",
    "./app/frontend/**/*.{js,css}"
  ],
  corePlugins: {
    preflight: false
  },
  theme: {
    extend: {
      // 高級感のある配色: アンティークゴールド (brand) × アイボリー〜チャコール (slate)。
      // slate はビュー全体で使われているため、名前はそのままに温かみのある中間色へ置き換えている。
      // 変更時は app/views/shared/_tailwind_styles.html.erb の CDN フォールバック設定も合わせること。
      colors: {
        brand: {
          50: "#fbf7ee",
          100: "#f4ead3",
          200: "#e8d5a8",
          300: "#d8bb78",
          400: "#c6a052",
          500: "#a5843f",
          600: "#8a6a2b",
          700: "#765a26",
          800: "#5a4420",
          900: "#3d2e17"
        },
        slate: {
          50: "#faf8f4",
          100: "#f3efe7",
          200: "#e6e0d4",
          300: "#d1c8b8",
          400: "#a89e8d",
          500: "#6f6658",
          600: "#5c5448",
          700: "#463f37",
          800: "#2e2a25",
          900: "#1f1c19",
          950: "#141210"
        }
      },
      boxShadow: {
        card: "0 10px 30px rgba(31, 28, 25, 0.10)",
        soft: "0 8px 20px rgba(31, 28, 25, 0.07)"
      }
    }
  },
  plugins: []
};
