# 読者によるコメントの通報（ログイン必須）
class CommentReportsController < ApplicationController
  before_action :set_post_and_comment

  def create
    report = @comment.reports.build(user: current_user)

    if report.save
      redirect_to post_path(@post, anchor: "comments"), notice: "コメントを通報しました。ご協力ありがとうございます。"
    else
      redirect_to post_path(@post, anchor: "comments"), alert: report.errors.first.message
    end
  rescue ActiveRecord::RecordNotUnique
    # 同時に2回送信された場合など
    redirect_to post_path(@post, anchor: "comments"), alert: "このコメントはすでに通報しています"
  end

  private

  def set_post_and_comment
    @post = Post.friendly.find(params[:post_id])
    @comment = @post.comments.visible.find(params[:comment_id])
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end
end
