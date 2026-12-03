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

  test "要点を行ごとに分け、先頭の番号や記号を取り除くこと" do
    @post.key_points = "1. 環境構築\n- コマンド\n・エラー対処\n\n"

    assert_equal %w[環境構築 コマンド エラー対処], post_key_point_items(@post)
  end
end
