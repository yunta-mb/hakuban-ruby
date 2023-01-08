require 'hakuban/ffi-object.rb'
require 'hakuban/stream.rb'


module Hakuban

	class Contract < FFIObject

		attr_reader :descriptor

		def inspect
			"#<#{self.class.name} #{descriptor} #{self.dropped? ? "DROPPED" : ""}>"
		end

	end


	class ObjectObserveContract < Contract
		
		private_class_method :new

		def initialize(local_exchange, descriptor)
			@local_exchange, @descriptor = local_exchange, descriptor
			@local_exchange.with_pointer { |local_exchange_pointer|
				@descriptor.with_pointer { |descriptor_pointer|
					initialize_pointer(FFI::hakuban_object_observe_contract_new(local_exchange_pointer, descriptor_pointer),:hakuban_object_observe_contract_drop,nil)
				}
			}
		end

	public

		include Stream

		def next(&block)
			return nil if ! pointer = FFI::FFIFutureReturningPointer.create_and_await(self) { |pointer| FFI::hakuban_object_observe_contract_next(pointer) }.unwrap
			ObjectStateStream.send(:new, pointer).do_and_drop_or_return(&block)
		rescue FFIObject::PointerAlreadyDropped
		end

		def ready(&block)
			return nil  if ! pointer = with_pointer { |pointer| FFI::hakuban_object_observe_contract_ready(pointer) }.unwrap
			ObjectStateStream.send(:new, pointer).do_and_drop_or_return(&block)
		rescue FFIObject::PointerAlreadyDropped
		end

		def terminate
			with_pointer { |pointer| FFI::hakuban_object_observe_contract_terminate(pointer) }
		rescue FFIObject::PointerAlreadyDropped
		end

	end


	class ObjectExposeContract < Contract

		private_class_method :new

		def initialize(local_exchange, descriptor)
			@local_exchange, @descriptor = local_exchange, descriptor
			@local_exchange.with_pointer { |local_exchange_pointer|
				@descriptor.with_pointer { |descriptor_pointer|
					initialize_pointer(FFI::hakuban_object_expose_contract_new(local_exchange_pointer, descriptor_pointer),:hakuban_object_expose_contract_drop,nil)
				}
			}
		end

	public 

		include Stream

		def next(&block)
			return nil  if ! pointer = FFI::FFIFutureReturningPointer.create_and_await(self) { |pointer| FFI::hakuban_object_expose_contract_next(pointer) }.unwrap
			ObjectStateSink.send(:new, pointer).do_and_drop_or_return(&block)
		rescue FFIObject::PointerAlreadyDropped
		end

		def ready(&block)
			return nil  if ! pointer = with_pointer { |pointer| FFI::hakuban_object_expose_contract_ready(pointer) }.unwrap
			ObjectStateSink.send(:new, pointer).do_and_drop_or_return(&block)
		rescue FFIObject::PointerAlreadyDropped
		end

		def terminate
			with_pointer { |pointer| FFI::hakuban_object_expose_contract_terminate(pointer) }
		rescue FFIObject::PointerAlreadyDropped
		end

	end


	class TagObserveContract < Contract

		private_class_method :new

		def initialize(local_exchange, descriptor)
			@local_exchange, @descriptor = local_exchange, descriptor
			@local_exchange.with_pointer { |local_exchange_pointer|
				@descriptor.with_pointer { |descriptor_pointer|
					initialize_pointer(FFI::hakuban_tag_observe_contract_new(local_exchange_pointer, descriptor_pointer),:hakuban_tag_observe_contract_drop,nil)
				}
			}
		end

	public
	
		include Stream

		def next(&block)
			return nil  if ! pointer = FFI::FFIFutureReturningPointer.create_and_await(self) { |pointer| FFI::hakuban_tag_observe_contract_next(pointer) }.unwrap
			ObjectStateStream.send(:new, pointer).do_and_drop_or_return(&block)
		rescue FFIObject::PointerAlreadyDropped
		end

		def ready(&block)
			streams_array = with_pointer { |pointer| FFI::hakuban_tag_observe_contract_ready(pointer) }
			object_state_streams = streams_array[:pointer].read_array_of_pointer(streams_array[:length]).map { |object_state_stream_pointer|  
				ObjectStateStream.send(:new, object_state_stream_pointer)
			}
			FFI::hakuban_array_drop(streams_array)
			if block
				Thread.handle_interrupt(Object => :never) {
					begin
						Thread.handle_interrupt(Object => :immediate) {
							block.call(object_state_streams)
						}
					ensure
						object_state_streams.each(&:drop)
					end
				}
			else
				object_state_streams
			end
		rescue FFIObject::PointerAlreadyDropped
		end

		def terminate
			with_pointer { |pointer| FFI::hakuban_tag_observe_contract_terminate(pointer) }
		rescue FFIObject::PointerAlreadyDropped
		end

	end


	class TagExposeContract < Contract

		private_class_method :new

		def initialize(local_exchange, descriptor)
			@local_exchange, @descriptor = local_exchange, descriptor
			@local_exchange.with_pointer { |local_exchange_pointer|
				@descriptor.with_pointer { |descriptor_pointer|
					initialize_pointer(FFI::hakuban_tag_expose_contract_new(local_exchange_pointer, descriptor_pointer),:hakuban_tag_expose_contract_drop,nil)
				}
			}
		end

	public

		include Stream

		def next(&block)
			return nil  if ! pointer = FFI::FFIFutureReturningPointer.create_and_await(self) { |pointer| FFI::hakuban_tag_expose_contract_next(pointer) }.unwrap
			ObjectStateSink.send(:new, pointer).do_and_drop_or_return(&block)
		rescue FFIObject::PointerAlreadyDropped
		end

		def ready(&block)
			object_state_sinks_array = with_pointer { |pointer| FFI::hakuban_tag_expose_contract_ready(pointer) }
			object_state_sinks = object_state_sinks_array[:pointer].read_array_of_pointer(object_state_sinks_array[:length]).map { |object_state_sinks_pointer|  
				ObjectStateSink.send(:new, object_state_sinks_pointer)
			}
			FFI::hakuban_array_drop(object_state_sinks_array)
			if block
				Thread.handle_interrupt(Object => :never) {
					begin
						Thread.handle_interrupt(Object => :immediate) {
							block.call(object_state_sinks)
						}
					ensure
						object_state_sinks.each(&:drop)
					end
				}
			else
				object_state_sinks
			end
		rescue FFIObject::PointerAlreadyDropped
		end
		
		def terminate
			with_pointer { |pointer| FFI::hakuban_tag_expose_contract_terminate(pointer) }
		rescue FFIObject::PointerAlreadyDropped
		end
	end
	
end