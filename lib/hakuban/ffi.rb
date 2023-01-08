require 'json'
require 'ffi'
require 'hakuban/ffi-object'


module Hakuban::FFI

	extend FFI::Library
	ffi_lib 'hakuban'


	class FFIError < Exception; end
	class FFIErrorInvalidString < FFIError; end
	class FFIErrorInvalidJSON < FFIError; end
	class FFIErrorInvalidURL < FFIError; end
	class FFIErrorInvalidLogLevel < FFIError; end
	class FFIErrorUnknownError < FFIError; end

	class FFIResultStatus < FFI::Struct
		layout :id, :uint8
		ENUM = [:Ok, :Pending, :NotAvailable, :InvalidString, :InvalidJSON, :InvalidURL, :InvalidLogLevel, :UnknownError]

		def to_sym
			ENUM[self[:id]]
		end

		def to_exception
			Hakuban::FFI::const_get("FFIError"+ENUM[self[:id]].to_s)
		end
	end


	class FFIResult < FFI::Struct
		FFIResultStatus::ENUM.each { |sym|
			define_method(("is_"+sym.to_s+"?").to_sym) {
				FFIResultStatus::ENUM[self[:status][:id]] == sym
			}
		}
	end


	class FFIResultWithNothing < FFIResult
		layout :status, FFIResultStatus

		def unwrap
			return nil  if self[:status].to_sym == :NotAvailable
			raise self[:status].to_exception  if self[:status].to_sym != :Ok
			nil
		end
	end


	class FFIResultWithPointer < FFIResult
		layout :status, FFIResultStatus, :pointer, :pointer

		def unwrap
			return nil  if self[:status].to_sym == :NotAvailable
			raise self[:status].to_exception  if self[:status].to_sym != :Ok
			self[:pointer]
		end
	end
	
	
	class Callbacks

		attr_reader :waker

		def initialize
			@queues = {}
			@queues_sequence = 0
			@queues_mutex = Mutex.new
			@waker = proc { |pointer|
				queue_id = pointer.address
				@queues_mutex.synchronize {
					@queues[queue_id]&.each { |queue|
						queue << :wake
					}
				}
			}
		end
		
		def register_queue(queue)
			@queues_mutex.synchronize {
				@queues_sequence = (@queues_sequence+1) % 2**32
				queue_id = @queues_sequence
				(@queues[queue_id] ||= Set.new) << queue
				queue_id
			}
		end

		def unregister_queue(queue_id)
			@queues_mutex.synchronize {
				@queues[queue_id].delete(queue_id)
				@queues.delete(queue_id)  if @queues[queue_id].empty?
			}
		end
	end

	
	class FFIFutureReturningNothing < FFI::Struct
		layout :pointer, :pointer

		@@callbacks = Callbacks.new

		def self.create_and_await(owner)
			Thread.handle_interrupt(Object => :never) {
				begin
					queue = queue_id = drop_locked = pointer = nil
					Thread.handle_interrupt(Object => :immediate) {
						queue = Queue.new
						queue_id = @@callbacks.register_queue(queue)
						drop_locked = owner.drop_lock(queue)
						return nil  if !pointer = owner.with_pointer { |pointer| yield pointer }
						loop {
							result = owner.with_pointer { Hakuban::FFI::hakuban_future_returning_nothing_poll(pointer[:pointer],@@callbacks.waker,::FFI::Pointer.new(queue_id)) }
							return result  if not result.is_Pending?
							# Currently the only future returning nothing is guaranteed to complete at first poll
							# :unreachable:
							raise Hakuban::FFIObject::PointerAlreadyDropped  if queue.pop == :dropping
							# :unreachable:
						}
					}
				ensure
					Hakuban::FFI::hakuban_future_returning_nothing_drop(pointer[:pointer])  if pointer
					owner.drop_release(queue)  if drop_locked
					@@callbacks.unregister_queue(queue_id)
				end
			}
		end
	end


	class FFIFutureReturningPointer < FFI::Struct
		layout :pointer, :pointer

		@@callbacks = Callbacks.new

		def self.create_and_await(owner)
			Thread.handle_interrupt(Object => :never) {
				begin
					queue = queue_id = drop_locked = pointer = nil
					Thread.handle_interrupt(Object => :immediate) {
						queue = Queue.new
						queue_id = @@callbacks.register_queue(queue)
						drop_locked = owner.drop_lock(queue)
						return nil  if !pointer = owner.with_pointer { |pointer| yield pointer }
						loop {
							result = owner.with_pointer { Hakuban::FFI::hakuban_future_returning_pointer_poll(pointer[:pointer],@@callbacks.waker,::FFI::Pointer.new(queue_id)) }
							return result  if not result.is_Pending?
							raise Hakuban::FFIObject::PointerAlreadyDropped  if queue.pop == :dropping
						}
					}
				ensure
					Hakuban::FFI::hakuban_future_returning_pointer_drop(pointer[:pointer])  if pointer
					owner.drop_release(queue)  if drop_locked
					@@callbacks.unregister_queue(queue_id)
				end
			}
		end
	end


	class FFIArray < FFI::Struct
	 	layout :length, :size_t, :pointer, :pointer
	end
	

	# Every function which can cause a wake() has to be "blocking: true".
	# Otherwise they are very likely to deadlock on GVL and other locks acquired by RemoteExchange on incomming message.
	# FIXME: way too many functions are marked as blocking here

	callback :waker, [ :pointer ], :void	

	attach_function :hakuban_logger_initialize, [ :string ], FFIResultWithNothing.by_value

	attach_function :hakuban_local_exchange_new, [ :string ], FFIResultWithPointer.by_value
	attach_function :hakuban_local_exchange_drop, [ :pointer ], :void
	attach_function :hakuban_local_exchange_clone, [ :pointer ], :pointer

	attach_function :hakuban_tokio_init_multi_thread, [ :size_t ], :pointer
	attach_function :hakuban_tokio_websocket_connector_new, [ :pointer, :pointer, :string ], FFIResultWithPointer.by_value
	attach_function :hakuban_tokio_websocket_connector_drop, [ :pointer ], :void, blocking: true

	attach_function :hakuban_object_observe_contract_new, [ :pointer, :pointer ], :pointer, blocking: true
	attach_function :hakuban_object_observe_contract_drop, [ :pointer ], :void, blocking: true
	attach_function :hakuban_object_observe_contract_terminate, [ :pointer ], :void, blocking: true
	attach_function :hakuban_object_observe_contract_next, [ :pointer ], FFIFutureReturningPointer.by_value, blocking: true
	attach_function :hakuban_object_observe_contract_ready, [ :pointer ], FFIResultWithPointer.by_value, blocking: true

	attach_function :hakuban_object_expose_contract_new, [ :pointer, :pointer ], :pointer, blocking: true
	attach_function :hakuban_object_expose_contract_drop, [ :pointer ], :void, blocking: true
	attach_function :hakuban_object_expose_contract_terminate, [ :pointer ], :void, blocking: true
	attach_function :hakuban_object_expose_contract_next, [ :pointer ], FFIFutureReturningPointer.by_value, blocking: true
	attach_function :hakuban_object_expose_contract_ready, [ :pointer ], FFIResultWithPointer.by_value, blocking: true

	attach_function :hakuban_tag_observe_contract_new, [ :pointer, :pointer ], :pointer, blocking: true
	attach_function :hakuban_tag_observe_contract_drop, [ :pointer ], :void, blocking: true
	attach_function :hakuban_tag_observe_contract_terminate, [ :pointer ], :void, blocking: true
	attach_function :hakuban_tag_observe_contract_next, [ :pointer ], FFIFutureReturningPointer.by_value, blocking: true
	attach_function :hakuban_tag_observe_contract_ready, [ :pointer ], FFIArray.by_value, blocking: true

	attach_function :hakuban_tag_expose_contract_new, [ :pointer, :pointer ], :pointer, blocking: true
	attach_function :hakuban_tag_expose_contract_drop, [ :pointer ], :void, blocking: true
	attach_function :hakuban_tag_expose_contract_terminate, [ :pointer ], :void, blocking: true
	attach_function :hakuban_tag_expose_contract_next, [ :pointer ], FFIFutureReturningPointer.by_value, blocking: true
	attach_function :hakuban_tag_expose_contract_ready, [ :pointer ], FFIArray.by_value, blocking: true

	attach_function :hakuban_object_state_stream_drop, [ :pointer ], :void, blocking: true
	attach_function :hakuban_object_state_stream_next, [ :pointer ], FFIFutureReturningPointer.by_value, blocking: true
	attach_function :hakuban_object_state_stream_current, [ :pointer ], FFIResultWithPointer.by_value
	attach_function :hakuban_object_state_stream_descriptor, [ :pointer ], :pointer

	attach_function :hakuban_object_state_sink_drop, [ :pointer ], :void, blocking: true
	attach_function :hakuban_object_state_sink_next, [ :pointer ], FFIFutureReturningPointer.by_value, blocking: true
	attach_function :hakuban_object_state_sink_send, [ :pointer, :pointer ], FFIFutureReturningNothing.by_value, blocking: true
	attach_function :hakuban_object_state_sink_current, [ :pointer ], FFIResultWithPointer.by_value, blocking: true
	attach_function :hakuban_object_state_sink_descriptor, [ :pointer ], :pointer
	attach_function :hakuban_object_state_sink_desynchronize, [ :pointer ], :void, blocking: true

	attach_function :hakuban_object_state_sink_params_drop, [ :pointer ], :void
	attach_function :hakuban_object_state_sink_params_clone, [ :pointer ], :pointer

	attach_function :hakuban_object_state_new, [ :size_t, :pointer, :size_t, :pointer, :size_t, :pointer, :uint64 ], FFIResultWithPointer.by_value
	attach_function :hakuban_object_state_drop, [ :pointer ], :void
	attach_function :hakuban_object_state_clone, [ :pointer ], :pointer
	attach_function :hakuban_object_state_data, [ :pointer ], FFIArray.by_value
	attach_function :hakuban_object_state_format, [ :pointer ], FFIArray.by_value
	attach_function :hakuban_object_state_version, [ :pointer ], FFIArray.by_value
	attach_function :hakuban_object_state_synchronized_ago, [ :pointer ], :uint64

	attach_function :hakuban_tag_descriptor_new, [ :string ], FFIResultWithPointer.by_value
	attach_function :hakuban_tag_descriptor_drop, [ :pointer ], :void
	attach_function :hakuban_tag_descriptor_clone, [ :pointer ], :pointer
	attach_function :hakuban_tag_descriptor_json, [ :pointer ], :string

	attach_function :hakuban_object_descriptor_new, [ :string, :size_t, :pointer ], FFIResultWithPointer.by_value
	attach_function :hakuban_object_descriptor_drop, [ :pointer ], :void
	attach_function :hakuban_object_descriptor_clone, [ :pointer ], :pointer
	attach_function :hakuban_object_descriptor_json, [ :pointer ], :string
	attach_function :hakuban_object_descriptor_tags, [ :pointer ], FFIArray.by_value

	attach_function :hakuban_future_returning_nothing_drop, [ :pointer ], :void, blocking: true
	attach_function :hakuban_future_returning_pointer_drop, [ :pointer ], :void, blocking: true
	attach_function :hakuban_future_returning_nothing_poll, [ :pointer, :waker, :pointer ], FFIResultWithNothing.by_value, blocking: true
	attach_function :hakuban_future_returning_pointer_poll, [ :pointer, :waker, :pointer ], FFIResultWithPointer.by_value, blocking: true

	attach_function :hakuban_array_drop, [ FFIArray.by_value ], :void

end

