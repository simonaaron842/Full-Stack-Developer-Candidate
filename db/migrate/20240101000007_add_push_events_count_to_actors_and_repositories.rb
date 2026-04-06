class AddPushEventsCountToActorsAndRepositories < ActiveRecord::Migration[7.1]
  def change
    add_column :actors, :push_events_count, :integer, default: 0, null: false
    add_column :repositories, :push_events_count, :integer, default: 0, null: false

    reversible do |dir|
      dir.up do
        Actor.find_each do |actor|
          Actor.reset_counters(actor.id, :push_events)
        end
        Repository.find_each do |repo|
          Repository.reset_counters(repo.id, :push_events)
        end
      end
    end
  end
end
