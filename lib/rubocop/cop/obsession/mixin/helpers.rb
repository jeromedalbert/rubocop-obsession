# frozen_string_literal: true

module RuboCop
  module Cop
    module Obsession
      module Helpers
        def rails_callback?(callback)
          return true if callback == 'validate'

          callback.match?(
            /
              ^(before|after|around)
              _.*
              (
                action|
                validation|
                create|
                update|
                save|
                destroy|
                commit|
                rollback|
                initialize|
                find|
                touch|
                enqueue|
                perform|
                deliver|
                (un)?subscribe|
                processing|
                reset
              )$
            /x
          )
        end

        def rails_macro?(macro)
          macro = macro.to_s
          return true if rails_callback?(macro)

          %w[validates rescue_from].include?(macro)
        end

        def verb?(string)
          short_string = string[2..] if string.start_with?('re')

          verbs.include?(string) || verbs.include?(short_string)
        end

        private

        def verbs
          @@verbs ||= File.read("#{__dir__}/files/verbs.txt").split
        end
      end
    end
  end
end
