require "application_system_test_case"

class InfiniteScrollTest < ApplicationSystemTestCase
  test "記事一覧を下までスクロールすると、ページ遷移せずに次の記事を読み込むこと" do
    user = users(:test_user)
    25.times do |i|
      Post.create!(user: user, category: categories(:general), post_type: post_types(:tutorial),
                   title: "スクロール記事 #{format('%02d', i)}", content: "本文", purpose: "目的",
                   target_audience: "読者", status: :published, created_at: i.minutes.ago)
    end
    total = Post.published.count

    visit posts_path
    first_count = all("article").size
    assert_operator first_count, :<, total

    # 末尾まで何度かスクロールすると、すべての記事が読み込まれ「もっと見る」が消える
    5.times do
      page.execute_script("window.scrollTo(0, document.body.scrollHeight)")
      break if all("article", minimum: 0).size >= total && has_no_css?("[data-infinite-scroll-target='sentinel']", wait: 0)
      sleep 0.5
    end

    assert_selector "article", count: total
    assert_no_selector "[data-infinite-scroll-target='sentinel']"
    assert_equal posts_path, URI(current_url).path
  end
end
