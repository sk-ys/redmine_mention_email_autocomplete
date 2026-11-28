require_relative '../../../../test/test_helper'
require_relative '../../lib/mention_email_autocomplete/patch'

class MentionEmailAutocompleteTest < ActiveSupport::TestCase
  class PatchHarness
    attr_accessor :params

    def format_users_json(users)
      users.map do |user|
        {
          'firstname' => user.firstname,
          'lastname' => user.lastname,
          'name' => user.name,
          'login' => user.login
        }
      end
    end

    prepend MentionEmailAutocomplete::Patch
  end

  def setup
    User.current = User.find(2)
    @harness = PatchHarness.new
    @harness.params = {'q' => ''}
  end

  def teardown
    User.current = nil
    Setting.plugin_redmine_mention_email_autocomplete = {
      'show_mail' => '0',
      'search_target' => 'full'
    }
  end

  def test_full_email_address_is_search_target
    set_plugin_settings('search_target' => 'full')

    assert_equal 'jsmith@somenet.foo',
                   @harness.send(:mention_email_search_text, 'jsmith@somenet.foo')
  end

  def test_local_part_is_search_target
    set_plugin_settings('search_target' => 'local')

    assert_equal 'jsmith',
                   @harness.send(:mention_email_search_text, 'jsmith@somenet.foo')
  end

  def test_domain_part_is_search_target
    set_plugin_settings('search_target' => 'domain')

    assert_equal 'somenet.foo',
                   @harness.send(:mention_email_search_text, 'jsmith@somenet.foo')
  end

  def test_email_address_is_appended_to_suggestion_name
    set_plugin_settings('show_mail' => '1')
    user = User.find(2)

    json = @harness.send(:format_users_json, [user])

    assert_equal 'John Smith <jsmith@somenet.foo>', json.first['name']
  end

  def test_search_target_is_appended_to_lastname_when_email_is_hidden
    set_plugin_settings('show_mail' => '0', 'search_target' => 'local')
    user = User.find(2)

    json = @harness.send(:format_users_json, [user])

    assert_equal 'Smith jsmith', json.first['lastname']
  end

  def test_administrator_can_see_hidden_email
    User.current = User.find(1)
    user = User.find(2)
    user.pref.hide_mail = true
    user.pref.save!
    set_plugin_settings('show_mail' => '1')

    json = @harness.send(:format_users_json, [user])

    assert_equal 'John Smith <jsmith@somenet.foo>', json.first['name']
  end

  def test_self_can_see_own_hidden_email
    user = User.find(2)
    user.pref.hide_mail = true
    user.pref.save!
    set_plugin_settings('show_mail' => '1')

    json = @harness.send(:format_users_json, [user])

    assert_equal 'John Smith <jsmith@somenet.foo>', json.first['name']
  end

  def test_hidden_email_only_match_excludes_user
    User.current = User.find(3)
    user = User.find(2)
    user.pref.hide_mail = true
    user.pref.save!
    @harness.params = {:q => 'somenet.foo'}

    json = @harness.send(:format_users_json, [user])

    assert_empty json
  end

  def test_hidden_email_user_can_still_match_name
    User.current = User.find(3)
    user = User.find(2)
    user.pref.hide_mail = true
    user.pref.save!
    @harness.params = {:q => 'john'}

    json = @harness.send(:format_users_json, [user])

    assert_equal 1, json.length
  end

  private

  def set_plugin_settings(overrides)
    settings = {
      'show_mail' => '0',
      'search_target' => 'full'
    }.merge(overrides)
    Setting.plugin_redmine_mention_email_autocomplete = settings
  end
end
