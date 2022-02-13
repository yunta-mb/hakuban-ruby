require 'hakuban/hakuban'
require 'ostruct'

#TODO: prevent usage of old object?
#TODO: destructors

module Hakuban

	class ObjectManager

		attr_reader :contract

		class Event < OpenStruct; end

		def initialize(contract, object_class, block)
			@contract = contract
			@objects_mutex = Mutex.new
			@objects = {}
			@running_handlers = {}
			@event_queue = Queue.new

			# This callback gets called from a separate thread, with no async reactor running.
			# So, we only use it to forward actions to the main thread.
			@ffi_callback = proc { |descriptor, action|
				@event_queue << Event.new(action: action, descriptor: descriptor)
			}
			@ffi_events = @contract.new_callback_event_queue
			@ffi_events.callback_register(&@ffi_callback)

			@async = async_run {
				while @event_queue and event = @event_queue.shift
					@objects_mutex.synchronize {
						case event.action
						when :insert
							raise  if @objects[event.descriptor]
							@objects[event.descriptor] = object_class.new(@contract, event.descriptor)
							@event_queue << Event.new(action: :handler_start, descriptor: event.descriptor)  if block
						when :change
							raise  if not @objects[event.descriptor]
							@objects[event.descriptor].do_change(:change)
						when :remove
							raise  if not @objects[event.descriptor]
							@objects[event.descriptor].do_change(:remove)
							@objects.delete(event.descriptor)
						when :handler_start
							if (object = @objects[event.descriptor]) and !object.handler_already_run and !@running_handlers[event.descriptor]
								descriptor_for_lambda = event.descriptor	
								@running_handlers[event.descriptor] = async_run {
									object.run(block)
									@event_queue << Event.new(action: :handler_finished, descriptor: descriptor_for_lambda)  if @event_queue
								}
							end
						when :handler_finished
							raise  if not @running_handlers[event.descriptor]
							@running_handlers.delete(event.descriptor)
							@event_queue << Event.new(action: :handler_start, descriptor: event.descriptor)  if @objects[event.descriptor]
						when :drop
							@ffi_events.callback_unregister
							@objects.values.each { |object| object.do_change(:remove) }
							while @running_handlers.size > 0
								event = @event_queue.shift
								@running_handlers.delete(event.descriptor)  if event.action == :handler_finished
							end
							@event_queue.clear
							@objects.clear
							@contract.drop
							@contract, @event_queue = nil, nil
							break
						end
					}
				end
			}
		end


		def objects
			@objects_mutex.synchronize {
				@objects.dup
			}
		end

		
		def object
			@objects_mutex.synchronize {
				@objects.values.first
			}
		end	


		def drop
			drop_nonblock
			async_join(@async)
		end


		def drop_nonblock
			if @contract
				@event_queue << Event.new(action: :drop)
			end
		end
	end



	class ManagedObject

		attr_reader :descriptor, :async, :handler_already_run


		def initialize(contract, descriptor)
			@contract,@descriptor = contract, descriptor
			@changes = Queue.new
			@handler_already_run = false
		end		


		def run(handler)
			@handler_already_run = true
			handler.call(self)
		end


		def next_event; next_change; end
		def next_change
			loop {
				case @changes.shift
				when :change then return true
				when :remove then return false
				end
			}
		end


		def do_change(change)
			@changes.push(change)
		end		

	end



	class ObjectObserve

		class ObservedObject < 	ManagedObject

			def state
				@contract.object_state
			end
			
			def data
				@contract.object_state&.data
			end

		end

	end


	class ObjectExpose

		class ExposedObject < ManagedObject

			def initialize(contract, descriptor)
				super(contract, descriptor)
				@assignment = contract.assignment
			end

			def run(handler)
				super
				@contract.desynchronize(@assignment)
			end

			def do_change(change)
				@assignment = @contract.assignment
				super(change)
			end

			def assignement
				@assignment = @contract.assignment()
			end

			def assigned?
				@contract.assigned?()
			end

			def set_state(*state, **kwargs)
				kwargs[:assignment] ||= @assignment
				@contract.set_object_state(*state, **kwargs)
			end

			def state=(state)
				set_state(*state)
			end

			def set_data(value)
				timestamp = Time.new.to_f
				set_state([1, timestamp.floor, ((timestamp - timestamp.floor)*1000000000).floor, 0],value)
			end

			def data=(value)
				set_data(value)
			end

		end

	end


	class TagObserve

		class ObservedObject < 	ManagedObject

			def state
				@contract.object_state(@descriptor)
			end

			def data
				@contract.object_state(@descriptor)&.data
			end

		end

	end


	class TagExpose

		class ExposedObject < 	ManagedObject

			def initialize(contract, descriptor)
				super(contract, descriptor)
				@assignment = contract.assignment(@descriptor)
			end

			def run(handler)
				super
				@contract.desynchronize(@descriptor, @assignment)
			end

			def do_change(change)
				@assignment = @contract.assignment(@descriptor)
				super(change)
			end

			def assignement
				@assignment = @contract.assignment(@descriptor)
			end

			def assigned?
				@contract.assigned?(@descriptor)
			end
			
			def set_state(*args, **kwargs)
				kwargs[:assignment] ||= @assignment
				@contract.set_object_state(@descriptor, *args, **kwargs)
			end

			def state=(state)
				set_state(*state)
			end

			def set_data(value)
				timestamp = Time.new.to_f
				set_state([1, timestamp.floor, ((timestamp - timestamp.floor)*1000000000).floor, 0],value)
			end

			def data=(value)
				set_data(value)
			end

		end

	end

end