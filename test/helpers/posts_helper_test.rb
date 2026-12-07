require "test_helper"

class PostsHelperTest < ActionView::TestCase
  setup do
    @post = posts(:first_post)
  end

  test "本文の h2/h3 に id を付けて目次を返すこと" do
    @post.content = "## はじめに\n\n本文\n\n### 手順\n\n| a | b |\n| - | - |\n| 1 | 2 |\n"

    html, toc = post_body_with_toc(@post)

    assert_equal [
      { level: 2, id: "section-1", text: "はじめに" },
      { level: 3, id: "section-2", text: "手順" }
    ], toc
    assert_includes html, %(<h2 id="section-1">はじめに</h2>)
    assert_match %r{<div class="table-wrap"><table>}, html
  end

  test "本文が空なら目次も空であること" do
    @post.content = ""

    assert_equal [ "", [] ], post_body_with_toc(@post)
  end

  test "読了時間は500文字あたり1分で、最低1分であること" do
    @post.content = "あ" * 1001
    assert_equal 3, post_reading_minutes(@post)

    @post.content = "短い"
    assert_equal 1, post_reading_minutes(@post)
  end

  test "一覧の抜粋から Markdown の記号や画像・動画を取り除くこと" do
    markdown = <<~MD
      ## はじめに

      **Rails** の `solid_queue` を使います。[公式](https://example.com)も参照。

      ![画像](attachment:a.png)
      [clip.mp4](attachment:clip.mp4)

      - 手順1
      > 引用

      ```ruby
      puts "code"
      ```
    MD

    assert_equal "はじめに Rails の solid_queue を使います。公式も参照。 手順1 引用", markdown_to_plain_text(markdown)
  end

  test "要点を行ごとに分け、先頭の番号や記号を取り除くこと" do
    @post.key_points = "1. 環境構築\n- コマンド\n・エラー対処\n\n"

    assert_equal %w[環境構築 コマンド エラー対処], post_key_point_items(@post)
  end

  test "対象読者を改行ごとに分けること" do
    @post.target_audience = "・初心者\r\n・学び直したい人\n\n"

    assert_equal %w[・初心者 ・学び直したい人], post_target_audience_lines(@post)
  end

  test "空白と「・」で区切られた対象読者も項目ごとに分けること" do
    @post.target_audience = "・2-1を学んだ人 ・privateの理由が分からない人 ・getter/setterを作りすぎる人"

    assert_equal %w[・2-1を学んだ人 ・privateの理由が分からない人 ・getter/setterを作りすぎる人], post_target_audience_lines(@post)
  end

  test "語の途中の「・」では区切らないこと" do
    @post.target_audience = "Java・Rubyを学ぶ人"

    assert_equal %w[Java・Rubyを学ぶ人], post_target_audience_lines(@post)
  end
end
