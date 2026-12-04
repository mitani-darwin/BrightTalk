class CreateCommentReports < ActiveRecord::Migration[8.0]
  def change
    create_table :comment_reports do |t|
      t.references :comment, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end
    add_index :comment_reports, [ :comment_id, :user_id ], unique: true

    # 通報が一定数集まったコメントを非表示にした日時
    add_column :comments, :hidden_at, :datetime
    add_index :comments, [ :user_id, :created_at ]
  end
end
