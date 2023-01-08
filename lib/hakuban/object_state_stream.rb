require 'hakuban/ffi-object.rb'
require 'hakuban/stream.rb'


module Hakuban

	class ObjectStateStream < FFIObject

		private_class_method :new
		
		def initialize(pointer)
			initialize_pointer(pointer, :hakuban_object_state_stream_drop, nil)
		end


		include Stream


		def next(&block)
			return nil  if ! pointer = FFI::FFIFutureReturningPointer.create_and_await(self) { |pointer| FFI::hakuban_object_state_stream_next(pointer) }.unwrap
			ObjectState.send(:from_ffi_pointer, pointer).do_and_drop_or_return(&block)
		rescue FFIObject::PointerAlreadyDropped	
		end


		def current(&block)
			return nil  if ! pointer = with_pointer { |pointer| FFI::hakuban_object_state_stream_current(pointer) }.unwrap
			ObjectState.send(:from_ffi_pointer, pointer).do_and_drop_or_return(&block)
		rescue FFIObject::PointerAlreadyDropped	
		end

		
		def descriptor
			Hakuban::ObjectDescriptor.send(:from_ffi_pointer, with_pointer { |pointer| FFI::hakuban_object_state_stream_descriptor(pointer) })
		end
		
	end

end