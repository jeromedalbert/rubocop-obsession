describe RuboCop::Cop::Obsession::MethodOrder, :config do
  context 'when enforced style is drill_down' do
    let(:cop_config) { { 'EnforcedStyle' => 'drill_down' } }

    context 'when private methods are not ordered from top to bottom' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          class Foo
            def perform
              return if method_a?
              method_b
              method_c
            end

            private

            def method_c; end
            def method_b; end
            def method_a?; end
            ^^^^^^^^^^^^^^^^^^ Method `method_a?` should appear below `private`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            def perform
              return if method_a?
              method_b
              method_c
            end

            private

            def method_a?; end
            def method_b; end
            def method_c; end
          end
        RUBY
      end
    end

    context 'when private methods are ordered from top to bottom' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          class Foo
            def perform
              return if method_a?
              method_b
              method_c
            end

            private

            def method_a?; end
            def method_b; end
            def method_c; end
          end
        RUBY
      end
    end

    context 'when a shared method is not below the first caller' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          class Foo
            def perform
              method_a
              method_b
            end

            private

            def method_a; method_c; end
            def method_b; method_c; end
            def method_c; end
            ^^^^^^^^^^^^^^^^^ Method `method_c` should appear below `method_a`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            def perform
              method_a
              method_b
            end

            private

            def method_a; method_c; end
            def method_c; end
            def method_b; method_c; end
          end
        RUBY
      end
    end

    context 'when methods are referenced by macros' do
      it 'orders those methods from top to bottom' do
        expect_offense(<<~RUBY)
          class Foo
            before_validation :method_a
            after_save -> { method_b }
            rescue_from StandardError, with: :method_c
            validates :my_attribute, presence: true, if: -> { method_d }
            validate :method_f, if: :method_e
            before_save :method_g
            before_save -> { method_i }, unless: :method_h
            has_many :items, after_add: [:method_j, :method_k]
            accepts_nested_attributes_for :items, reject_if: :method_l, limit: :method_m
            custom_declaration settings: { handler: :method_n }
            belongs_to :owner, default: -> { method_o }
            queue_as { method_p }
            helper_method :method_q
            validates :my_attribute, numericality: { greater_than: :method_r }
            rate_limit to: 10, within: 3.minutes, with: :method_s
            field :method_t

            private

            def method_t; end
            def method_s; end
            def method_r; end
            def method_q; end
            def method_p; end
            def method_o; end
            def method_n; end
            def method_m; end
            def method_l; end
            def method_k; end
            def method_j; end
            def method_i; end
            def method_h; end
            def method_g; end
            def method_f; end
            def method_e; end
            def method_d; end
            def method_c; end
            def method_b; end
            def method_a; end
            ^^^^^^^^^^^^^^^^^ Method `method_a` should appear below `private`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            before_validation :method_a
            after_save -> { method_b }
            rescue_from StandardError, with: :method_c
            validates :my_attribute, presence: true, if: -> { method_d }
            validate :method_f, if: :method_e
            before_save :method_g
            before_save -> { method_i }, unless: :method_h
            has_many :items, after_add: [:method_j, :method_k]
            accepts_nested_attributes_for :items, reject_if: :method_l, limit: :method_m
            custom_declaration settings: { handler: :method_n }
            belongs_to :owner, default: -> { method_o }
            queue_as { method_p }
            helper_method :method_q
            validates :my_attribute, numericality: { greater_than: :method_r }
            rate_limit to: 10, within: 3.minutes, with: :method_s
            field :method_t

            private

            def method_a; end
            def method_b; end
            def method_c; end
            def method_d; end
            def method_e; end
            def method_f; end
            def method_g; end
            def method_h; end
            def method_i; end
            def method_j; end
            def method_k; end
            def method_l; end
            def method_m; end
            def method_n; end
            def method_o; end
            def method_p; end
            def method_q; end
            def method_r; end
            def method_s; end
            def method_t; end
          end
        RUBY
      end
    end

    it 'ignores macros whose options are not considered referenced methods' do
      expect_no_offenses(<<~RUBY)
        class Foo
          define_model_callbacks :save
          alias_method :save_alias, :save
          alias_attribute :save_alias, :save
          alias save_alias save
          attr_reader :save
          attr_writer :save
          attr_accessor :save
          delegate :save, to: :save
          caches_action :save, if: :save
          validate :callback, on: :save
          before_action :callback, only: :save

          private

          def callback; end
          def save; end
        end
      RUBY
    end

    context 'when module private methods are not ordered from top to bottom' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          module Foo
            def my_public_method
              method_a
            end

            private

            def method_b; end
            def method_a; method_b; end
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Method `method_a` should appear below `private`.
          end
        RUBY

        expect_correction(<<~RUBY)
          module Foo
            def my_public_method
              method_a
            end

            private

            def method_a; method_b; end
            def method_b; end
          end
        RUBY
      end
    end

    context 'when module macro methods are not ordered from top to bottom' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          module Foo
            extend ActiveSupport::Concern

            included do
              before_validation :method_a
            end

            def self.included(base)
              base.class_eval { before_validation :method_b }
              base.before_validation :method_c
            end

            def my_public_method
              method_d
            end

            private

            def method_d; end
            def method_c; end
            def method_b; end
            def method_a; end
            ^^^^^^^^^^^^^^^^^ Method `method_a` should appear below `private`.
          end
        RUBY

        expect_correction(<<~RUBY)
          module Foo
            extend ActiveSupport::Concern

            included do
              before_validation :method_a
            end

            def self.included(base)
              base.class_eval { before_validation :method_b }
              base.before_validation :method_c
            end

            def my_public_method
              method_d
            end

            private

            def method_a; end
            def method_b; end
            def method_c; end
            def method_d; end
          end
        RUBY
      end
    end

    context 'when there are multiple classes' do
      it 'checks them independently' do
        expect_offense(<<~RUBY)
          class Foo
            before_validation :method_a

            def perform
              method_b
            end

            private

            def method_b; end
            def method_a; method_b; end
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Method `method_a` should appear below `private`.
          end

          class Bar
            before_validation :method_c

            def perform
              method_d
            end

            private

            def method_d; end
            def method_c; method_d; end
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Method `method_c` should appear below `private`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            before_validation :method_a

            def perform
              method_b
            end

            private

            def method_a; method_b; end
            def method_b; end
          end

          class Bar
            before_validation :method_c

            def perform
              method_d
            end

            private

            def method_c; method_d; end
            def method_d; end
          end
        RUBY
      end
    end

    context 'when there are multiple private sections with different nesting levels' do
      it 'autocorrects below the correct one' do
        expect_offense(<<~RUBY)
          class Foo
            class Bar
              private
            end

            def perform
              method_a
            end

            private

            def method_b; end
            def method_a; method_b; end
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Method `method_a` should appear below `private`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            class Bar
              private
            end

            def perform
              method_a
            end

            private

            def method_a; method_b; end
            def method_b; end
          end
        RUBY
      end
    end

    context 'when class is empty' do
      it 'does not not error out' do
        expect_no_offenses(<<~RUBY)
          class Error < StandardError
          end
        RUBY
      end
    end

    context 'when a private caller method is not called anywhere' do
      it 'orders that caller method before its callees' do
        expect_offense(<<~RUBY)
          class Foo
            def perform
              method_a
            end

            private

            def method_a; end
            def method_c; end
            def method_b; method_c; end
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Method `method_b` should appear below `method_a`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            def perform
              method_a
            end

            private

            def method_a; end
            def method_b; method_c; end
            def method_c; end
          end
        RUBY
      end
    end

    it 'only checks the private section and ignores `private :method` syntax' do
      expect_no_offenses(<<~RUBY)
        class Foo
          def perform
            method_a
          end

          def should_not_be_ordered
            method_b
          end
          private :should_not_be_ordered

          private

          def method_a; end
          def method_b; end
        end
      RUBY
    end

    context 'when private is followed by attr_reader' do
      it 'orders the first private method below attr_reader, not private' do
        expect_offense(<<~RUBY)
          class Foo
            def perform
              method_a
              method_b
            end

            private

            attr_reader :value

            def method_b; end
            def method_a; end
            ^^^^^^^^^^^^^^^^^ Method `method_a` should appear below `attr_reader`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            def perform
              method_a
              method_b
            end

            private

            attr_reader :value

            def method_a; end
            def method_b; end
          end
        RUBY
      end
    end

    it 'orders a caller method directly above its callee' do
      expect_offense(<<~RUBY)
        class Foo
          def perform
            method_a
          end

          private

          def method_a; end
          def unrelated; end
          def method_c; end
          def method_b; method_c; end
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Method `method_b` should appear below `unrelated`.
        end
      RUBY

      expect_correction(<<~RUBY)
        class Foo
          def perform
            method_a
          end

          private

          def method_a; end
          def unrelated; end
          def method_b; method_c; end
          def method_c; end
        end
      RUBY
    end
  end

  context 'when enforced style is step_down' do
    let(:cop_config) { { 'EnforcedStyle' => 'step_down' } }

    context 'when a shared method is not below all callers' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          class Foo
            def perform
              method_a
              method_b
            end

            private

            def method_a; method_c; end
            def method_c; end
            def method_b; method_c; end
            ^^^^^^^^^^^^^^^^^^^^^^^^^^^ Method `method_b` should appear below `method_a`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            def perform
              method_a
              method_b
            end

            private

            def method_a; method_c; end
            def method_b; method_c; end
            def method_c; end
          end
        RUBY
      end
    end

    context 'when a shared method is below all callers' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          class Foo
            def perform
              method_a
              method_b
            end

            private

            def method_a; method_c; end
            def method_b; method_c; end
            def method_c; method_d; end
            def method_d; end
          end
        RUBY
      end
    end

    # ref-1
    context 'when public methods share a private method' do
      it 'keeps the private method call chain before unrelated private callers' do
        expect_no_offenses(<<~RUBY)
          class Foo
            def one
              method_a
            end

            def two
              method_a
            end

            private

            def method_a; method_b; end
            def method_b; end
            def unrelated; other; end
            def other; end
          end
        RUBY
      end
    end
  end

  context 'when enforced style is alphabetical' do
    let(:cop_config) { { 'EnforcedStyle' => 'alphabetical' } }

    context 'when private methods are not ordered alphabetically' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          class Foo
            def perform; end

            private

            def method_c; end
            def method_b; end
            def method_b_a; end
            def method_a; end
            ^^^^^^^^^^^^^^^^^ Method `method_a` should appear below `private`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            def perform; end

            private

            def method_a; end
            def method_b; end
            def method_b_a; end
            def method_c; end
          end
        RUBY
      end
    end

    context 'when private methods are ordered alphabetically' do
      it 'does not register an offense' do
        expect_no_offenses(<<~RUBY)
          class Foo
            def perform; end

            private

            def method_a; end
            def method_b; end
            def method_b_a; end
            def method_c; end
          end
        RUBY
      end
    end

    context 'when module methods are not ordered alphabetically' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          module Foo
            def my_public_method; end

            private

            def method_b; end
            def method_a; end
            ^^^^^^^^^^^^^^^^^ Method `method_a` should appear below `private`.
          end
        RUBY

        expect_correction(<<~RUBY)
          module Foo
            def my_public_method; end

            private

            def method_a; end
            def method_b; end
          end
        RUBY
      end
    end
  end

  it 'autocorrects methods with Sorbet signatures' do
    expect_offense(<<~RUBY)
      class Foo
        def perform
          method_a
          method_b
        end

        private

        sig { void }
        def method_b; end

        sig { returns(Integer) }
        def method_a; 1; end
        ^^^^^^^^^^^^^^^^^^^^ Method `method_a` should appear below `private`.
      end
    RUBY

    expect_correction(<<~RUBY)
      class Foo
        def perform
          method_a
          method_b
        end

        private

        sig { returns(Integer) }
        def method_a; 1; end

        sig { void }
        def method_b; end
      end
    RUBY
  end
end
