require 'hakuban/ffi-object.rb'
require 'hakuban/stream.rb'


module Hakuban

	class ObjectStateSink < FFIObject

		private_class_method :new

		def initialize(pointer)
			initialize_pointer(pointer, :hakuban_object_state_sink_drop, nil)
		end


		include Stream


		def next(&block)
			return nil  if ! pointer = FFI::FFIFutureReturningPointer.create_and_await(self) { |pointer| FFI::hakuban_object_state_sink_next(pointer) }.unwrap
			ObjectStateSinkParams.send(:new, pointer).do_and_drop_or_return(&block)
		rescue FFIObject::PointerAlreadyDropped
		end


		def current(&block)
			return nil  if ! pointer = with_pointer { |pointer| FFI::hakuban_object_state_sink_current(pointer) }.unwrap
			ObjectStateSinkParams.send(:new, pointer).do_and_drop_or_return(&block)
		rescue FFIObject::PointerAlreadyDropped
		end


		def send(object_state)
			FFI::FFIFutureReturningNothing.create_and_await(self)  { |pointer| 
				object_state.with_pointer { |object_state_pointer| FFI::hakuban_object_state_sink_send(pointer, object_state_pointer) }
			}.unwrap
		rescue FFIObject::PointerAlreadyDropped
		end


		def descriptor
			Hakuban::ObjectDescriptor.send(:from_ffi_pointer, with_pointer { |pointer| FFI::hakuban_object_state_sink_descriptor(pointer) }) 
		end
		

		def desynchronize
			with_pointer { |pointer| FFI::hakuban_object_state_sink_desynchronize(pointer) }
		rescue FFIObject::PointerAlreadyDropped
		end

	end

	class ObjectStateSinkParams < FFIObject

		private_class_method :new

		def initialize(pointer)
			initialize_pointer(pointer, :hakuban_object_state_sink_params_drop, :hakuban_object_state_sink_params_clone)
		end

	end


end