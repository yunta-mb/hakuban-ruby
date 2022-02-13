#TODO: rebuild to handle event squashing on rust side

require 'ostruct'

require_relative './ffi.rb'


module Hakuban

	class Event < OpenStruct; end

	class ObjectDescriptorCallbackEventQueue

		def initialize(pointer)
			@events_pointer = ::FFI::AutoPointer.new(pointer, proc { |ptr| FFI.hakuban_object_descriptor_events_return(ptr) })
		end


		# WARNING: this callback may be run from a separate, non-ruby, thread
		def callback_register(&callback)
			ffi_callback = proc { |_userdata, ffi_descriptor, ffi_action|
				action = Hakuban::action_int_to_symbol(ffi_action)
				descriptor = ObjectDescriptor.from_ffi(ffi_descriptor)
				callback.call(descriptor, action)
			}
			@callback_pointer = ::FFI::AutoPointer.new(
				FFI::hakuban_object_descriptor_events_callback_register(@events_pointer, ffi_callback, ::FFI::Pointer::NULL),
				proc { |ptr| FFI::hakuban_object_descriptor_events_callback_unregister(ptr) }
			)
		end


		def callback_unregister
			@callback_pointer.free
			@callback_pointer = nil
		end


		def drop
			@events_pointer.free
			@events_pointer = nil
		end

	end


	class ObjectDescriptorEventQueue

		def initialize(contract)
			@contract = contract
			@queue = Queue.new
			@ffi_callback = proc { |descriptor, action|
				@queue << Hakuban::Event.new(action: action, descriptor: descriptor)
			}
			@ffi_events = @contract.new_callback_event_queue
			@ffi_events.callback_register(&@ffi_callback)
		end


		#def push(event)
		#	@queue << event
		#end


		def next_event; next_change; end
		def next_change
			@queue.pop
		end
		

		def close
			@queue.close
		end

	end

end