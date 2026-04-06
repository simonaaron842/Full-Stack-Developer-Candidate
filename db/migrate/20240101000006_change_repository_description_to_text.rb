class ChangeRepositoryDescriptionToText < ActiveRecord::Migration[7.1]
  def up
    change_column :repositories, :description, :text
  end

  def down
    change_column :repositories, :description, :string
  end
end
