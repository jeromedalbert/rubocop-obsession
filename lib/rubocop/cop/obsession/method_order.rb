# frozen_string_literal: true

module RuboCop
  module Cop
    module Obsession
      # This cop checks for private/protected methods that are not ordered
      # correctly. It supports autocorrect.
      #
      # Note 1: the order of public methods is not enforced. They can be
      # defined in any order the developer wants, like by order of importance.
      # This is because public methods are usually called outside of the class
      # and often not called within the class at all.
      #
      # Note 2: for top to bottom styles, method order cannot be computed for
      # methods called by `send`, metaprogramming, private methods called by
      # superclasses or modules, etc. This cop's suggestions and
      # autocorrections may be slightly off for these cases.
      #
      # Note 3: for simplicity, protected methods do not have to be ordered if
      # there are both a protected section and a private section.
      #
      # @example EnforcedStyle: drill_down (default)
      #   In this style, code should read from top to bottom. More
      #   particularly, methods should be defined in the same order as the
      #   order when they are first mentioned. Put another way, you go to the
      #   bottom of the method call tree before going back up. See examples
      #   below.
      #
      #   This style is similar to the code example provided in the "Reading
      #   Code from Top to Bottom: The Stepdown Rule" chapter from Robert C.
      #   Martin's "Clean Code" book, but diverges from it in that it drills
      #   down to the bottom of the call tree as much as possible.
      #
      #   # bad
      #   class Foo
      #     def perform
      #       return if method_a?
      #       method_b
      #       method_c
      #     end
      #
      #     private
      #
      #     def method_c; ...; end
      #     def method_b; ...; end
      #     def method_a?; ...; end
      #   end
      #
      #   # good
      #   class Foo
      #     def perform
      #       return if method_a?
      #       method_b
      #       method_c
      #     end
      #
      #     private
      #
      #     def method_a?; ...; end
      #     def method_b; ...; end
      #     def method_c; ...; end
      #   end
      #
      #   # bad
      #   class Foo
      #     def perform
      #       method_a
      #       method_b
      #     end
      #
      #     private
      #
      #     def method_a; method_c; end
      #     def method_b; method_c; end
      #     def method_c; ...; end
      #   end
      #
      #   # good
      #   class Foo
      #     def perform
      #       method_a
      #       method_b
      #     end
      #
      #     private
      #
      #     def method_a; method_c; end
      #     def method_c; ...; end
      #     def method_b; method_c; end
      #   end
      #
      # @example EnforcedStyle: step_down
      #   In this style, code should read from top to bottom. More
      #   particularly, common called methods (which tend to have a lower level
      #   of abstraction) are defined after the group of methods that calls
      #   them (these caller methods tend to have a higher level of
      #   abstraction). The idea is to gradually descend one level of
      #   abstraction at a time.
      #
      #   This style adheres more strictly to the code example provided in the
      #   "Reading Code from Top to Bottom: The Stepdown Rule" chapter from
      #   Robert C. Martin's "Clean Code" book.
      #
      #   # bad
      #   class Foo
      #     def perform
      #       method_a
      #       method_b
      #     end
      #
      #     private
      #
      #     def method_a; method_c; end
      #     def method_c; ...; end
      #     def method_b; method_c; end
      #   end
      #
      #   # good
      #   class Foo
      #     def perform
      #       method_a
      #       method_b
      #     end
      #
      #     private
      #
      #     def method_a; method_c; end
      #     def method_b; method_c; end
      #     def method_c; ...; end
      #   end
      #
      # @example EnforcedStyle: alphabetical
      #   In this style, methods are ordered alphabetically. This style is
      #   unambiguous and interpretation-free.
      #
      #   # bad
      #   class Foo
      #     def perform; ...; end
      #
      #     private
      #
      #     def method_c; ...; end
      #     def method_b; ...; end
      #     def method_a; ...; end
      #   end
      #
      #   # good
      #   class Foo
      #     def perform; ...; end
      #
      #     private
      #
      #     def method_a; ...; end
      #     def method_b; ...; end
      #     def method_c; ...; end
      #   end
      class MethodOrder < Base
        include ConfigurableEnforcedStyle
        include Helpers
        include CommentsHelp
        include VisibilityHelp
        extend AutoCorrector

        MSG = 'Method `%<current>s` should appear below `%<previous>s`.'
        IGNORED_MACROS =
          /
          ^(
            alias_.*|
            attr_.*|
            caches_action|
            define_model_callbacks|
            delegate|
            private
          )$
        /x
        IGNORED_MACRO_OPTIONS = %i[only except on].freeze

        def_node_matcher :private_node?, <<~PATTERN
          (send nil? {:private :protected})
        PATTERN

        def_node_matcher :on_macro, <<~PATTERN
          {
            (send _ $_ $...)
            (block (send _ $_ $...) ...)
          }
        PATTERN

        def_node_matcher :on_rails_included, <<~PATTERN
          {
            (block (send nil? :included) _ $_)
            (defs self :included _ $_)
          }
        PATTERN

        def_node_search :method_calls, <<~PATTERN
          (send nil? $_ ...)
        PATTERN

        class Node
          attr_accessor :value, :children

          def initialize(value:, children: [])
            @value = value
            @children = children
          end
        end

        def on_class(class_node)
          @class_node = class_node
          validate_private_section || return
          build_methods || return

          build_ordered_private_methods
          build_private_methods

          verify_private_methods_order
        end

        def on_module(module_node)
          on_class(module_node)
        end

        private

        def validate_private_section
          private_sections =
            class_body_children.select { |node| private_node?(node) }.map(&:method_name)

          @ignore_protected =
            private_sections.include?(:protected) && private_sections.include?(:private)

          private_sections.any?
        end

        def class_body_children
          @class_node.body&.children || []
        end

        def build_methods
          @methods = {}
          return false if @class_node.body&.type != :begin

          class_body_children.each do |child|
            @methods[child.method_name] = child if child.def_type?
          end

          @methods.any?
        end

        def build_ordered_private_methods
          if style == :alphabetical
            @ordered_private_methods = alphabetically_ordered_private_methods
            return
          end

          build_macro_methods
          build_called_methods
          build_method_call_tree
          @ordered_private_methods = top_to_bottom_ordered_private_methods(@method_call_tree)
        end

        def alphabetically_ordered_private_methods
          @methods
            .values
            .uniq
            .reject { |method| unorderable_method?(method) }
            .map(&:method_name)
            .sort
        end

        def unorderable_method?(method)
          section_visibility = find_visibility_start(method)&.method_name || :public

          case section_visibility
          when :public
            true
          when :protected
            @ignore_protected
          when :private
            false
          end
        end

        def build_macro_methods
          @macro_methods = []

          class_body_children.each do |node|
            add_macro_methods(node)

            on_rails_included(node) { |body| body&.each_node { |node| add_macro_methods(node) } }
          end
        end

        def add_macro_methods(node)
          on_macro(node) do |macro_name, macro_args|
            next if IGNORED_MACROS.match?(macro_name)
            next if macro_name == :included

            hash_args, positional_args = macro_args.partition(&:hash_type?)
            macro_args = hash_args + positional_args
            macro_args << node if node.block_type?

            referenced_methods =
              macro_args
                .flat_map { |macro_arg| referenced_method_names(macro_arg) }
                .filter_map { |method_name| @methods[method_name] }
            @macro_methods.concat(referenced_methods)
          end
        end

        def referenced_method_names(node)
          case node.type
          when :sym
            [node.value]
          when :pair
            return [] if node.key.sym_type? && IGNORED_MACRO_OPTIONS.include?(node.key.value)
            referenced_method_names(node.value)
          when :block
            node.body ? method_calls(node.body).to_a : []
          else
            node.child_nodes.flat_map { |child| referenced_method_names(child) }
          end
        end

        def build_called_methods
          @called_methods = {}

          @methods.values.each do |method|
            called_methods = method_calls(method).filter_map { |method_name| @methods[method_name] }
            @called_methods[method] = called_methods
          end
        end

        def build_method_call_tree
          methods = (@macro_methods + root_methods).uniq

          call_trees = methods.map { |method| method_call_tree(method) }
          call_trees = group_entrypoint_trees_first(call_trees) if style == :step_down

          @method_call_tree = Node.new(value: nil, children: call_trees)
        end

        def root_methods
          all_called_methods = @called_methods.values.flatten.uniq

          @methods.values.select do |method|
            unorderable_method = unorderable_method?(method)
            uncalled_caller_method =
              !all_called_methods.include?(method) && @called_methods[method].any?

            unorderable_method || uncalled_caller_method
          end
        end

        def method_call_tree(method_node, seen_method_calls = Set.new)
          method_name = method_node.method_name
          return nil if seen_method_calls.include?(method_name)
          called_methods = @called_methods[method_node]
          return Node.new(value: method_node, children: []) if called_methods.empty?

          children =
            called_methods.filter_map do |called_method|
              method_call_tree(called_method, seen_method_calls + [method_name])
            end

          Node.new(value: method_node, children: children)
        end

        # Fixes an ordering issue with the step_down style and public methods
        # sharing a private method call chain. See ref-1.
        def group_entrypoint_trees_first(call_trees)
          entrypoint_trees, other_trees =
            call_trees.partition do |tree|
              unorderable_method?(tree.value) || @macro_methods.include?(tree.value)
            end

          [Node.new(value: nil, children: entrypoint_trees), *other_trees]
        end

        def top_to_bottom_ordered_private_methods(node)
          ast_node = node.value
          method_name = should_ignore?(ast_node) ? nil : ast_node.method_name
          next_names =
            node.children.flat_map { |child| top_to_bottom_ordered_private_methods(child) }

          if style == :step_down
            common_methods = next_names.tally.select { |_, count| count >= 2 }.keys
            next_names = next_names - common_methods + common_methods
          end

          ([method_name] + next_names).compact.uniq
        end

        def should_ignore?(ast_node)
          ast_node.nil? || unorderable_method?(ast_node)
        end

        def build_private_methods
          @private_methods = @methods.keys.intersection(@ordered_private_methods)
        end

        def verify_private_methods_order
          @ordered_private_methods.each_with_index do |ordered_method, ordered_index|
            actual_method = @private_methods[ordered_index]

            if actual_method != ordered_method
              add_method_offense(ordered_method, actual_method)
              return
            end
          end
        end

        def add_method_offense(method_name_to_move, destination_method_name)
          method_to_move = @methods[method_name_to_move]
          destination_method = @methods[destination_method_name]
          previous_node = method_start_with_signature(destination_method).left_sibling
          previous_name =
            if previous_node.respond_to?(:method_name)
              previous_node.method_name
            else
              previous_node.source
            end

          message = format(MSG, current: method_name_to_move, previous: previous_name)

          add_offense(method_to_move, message: message) do |corrector|
            autocorrect(corrector, method_to_move, previous_node)
          end
        end

        def method_start_with_signature(method)
          previous_node = method.left_sibling
          sorbet_signature?(previous_node) ? previous_node : method
        end

        def sorbet_signature?(node)
          node.block_type? && node.method_name == :sig
        end

        def autocorrect(corrector, method_to_move, previous_node)
          previous_node_range = source_range_with_comment(previous_node)
          if buffer.source[previous_node_range.end_pos + 1] == "\n"
            previous_node_range = previous_node_range.adjust(end_pos: 1)
          end

          method_to_move_range = source_range_with_signature(method_to_move)
          if buffer.source[method_to_move_range.begin_pos - 1] == "\n"
            method_to_move_range = method_to_move_range.adjust(end_pos: 1)
          end

          corrector.insert_after(previous_node_range, method_to_move_range.source)
          corrector.remove(method_to_move_range)
        end

        def source_range_with_signature(method)
          begin_pos = begin_pos_with_comment(method_start_with_signature(method))
          end_pos = end_position_for(method)

          Parser::Source::Range.new(buffer, begin_pos, end_pos)
        end
      end
    end
  end
end
