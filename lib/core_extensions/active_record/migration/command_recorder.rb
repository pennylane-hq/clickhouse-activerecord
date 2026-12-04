module CoreExtensions
  module ActiveRecord
    module Migration
      module CommandRecorder
        # Rails 8.2 records keyword arguments apart from the positional ones:
        # `record(command, args, kwargs, &block)` and `invert_<command>(args, kwargs)`
        def create_view(*args, **kwargs, &block)
          if method(:record).arity == 3
            record(:create_view, args, kwargs, &block)
          else
            record(:create_view, kwargs.empty? ? args : [*args, kwargs], &block)
          end
        end

        private

        def invert_create_view(args, kwargs = nil)
          return [:drop_table, [args.first], kwargs] if kwargs

          view_name, options = args
          [:drop_table, view_name, options]
        end
      end
    end
  end
end
