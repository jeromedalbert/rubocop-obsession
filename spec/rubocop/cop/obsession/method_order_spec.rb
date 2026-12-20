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

    context 'when Rails callback methods are not ordered from top to bottom' do
      it 'registers an offense' do
        expect_offense(<<~RUBY)
          class Foo
            before_validation :method_a
            after_save -> { method_b }

            def my_public_method
              method_c
            end

            private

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

            def my_public_method
              method_c
            end

            private

            def method_a; end
            def method_b; end
            def method_c; end
          end
        RUBY
      end
    end

    context 'when methods are referenced by Rails macro options' do
      it 'orders those methods from top to bottom, before their callbacks if any' do
        expect_offense(<<~RUBY)
          class Foo
            rescue_from StandardError, with: :method_a
            validates :my_attribute, presence: true, if: -> { method_b? }
            validate :method_d, if: :method_c?
            before_save :method_e
            before_save -> { method_g }, unless: :method_f?

            private

            def method_g; end
            def method_f?; end
            def method_e; end
            def method_d; end
            def method_c?; end
            def method_b?; end
            def method_a; end
            ^^^^^^^^^^^^^^^^^ Method `method_a` should appear below `private`.
          end
        RUBY

        expect_correction(<<~RUBY)
          class Foo
            rescue_from StandardError, with: :method_a
            validates :my_attribute, presence: true, if: -> { method_b? }
            validate :method_d, if: :method_c?
            before_save :method_e
            before_save -> { method_g }, unless: :method_f?

            private

            def method_a; end
            def method_b?; end
            def method_c?; end
            def method_d; end
            def method_e; end
            def method_f?; end
            def method_g; end
          end
        RUBY
      end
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

    context 'when module Rails callback methods are not ordered from top to bottom' do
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
      it 'orders the caller before its callees' do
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
            def method_c; end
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
