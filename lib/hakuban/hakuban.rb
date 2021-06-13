require 'set'

require_relative './ffi.rb'

#TODO: explicit drops?
#TODO: privative methods

module Hakuban

	def self.raise_if_error(result)
		case result[:error] 
		when 0 then true
		when 1 then raise "Invalid string"
		when 2 then raise "Invalid JSON"
		when 3 then raise "Invalid URL"
		when 4 then raise "Object Not Found"
		else raise "Unknown error, sorry :("
		end
	end


	def self.action_int_to_symbol(number)
		case number
		when 0 then :insert
		when 1 then :change
		when 2 then :remove
		end
	end


	class LocalNode

		#TODO: explicit drop

		attr_reader :local_node_pointer  #todo: hide

		def initialize(name=nil)
			result = FFI::hakuban_local_node_new(name || "local")
			Hakuban::raise_if_error(result)
			@local_node_pointer = ::FFI::AutoPointer.new(result[:local_node_pointer], FFI::method(:hakuban_local_node_drop))
		end

		def object(tags, descriptor)
			#TODO: accept real descriptor too
			ObjectBuilder.new(self, ObjectDescriptor.new(tags,descriptor))
		end

		def tag(descriptor)
			#TODO: accept real descriptor too
			TagBuilder.new(self, TagDescriptor.new(descriptor))
		end

	end


	class ObjectBuilder

		def initialize(store, descriptor)
			@store, @descriptor = store, descriptor
		end

		def observe
			ObjectObserve.new(@store, @descriptor)
		end

		def expose
			ObjectExpose.new(@store, @descriptor)
		end

	end


	class TagBuilder

		def initialize(store, descriptor)
			@store, @descriptor = store, descriptor
		end

		def observe
			TagObserve.new(@store, @descriptor)
		end

		def expose
			TagExpose.new(@store, @descriptor)
		end

	end


	class ObjectDescriptor
		attr_reader :tags, :json

		def initialize(tags,json)
			@tags, @json = Set.new(tags), json
		end

		def to_ffi
			FFI::FFIObjectDescriptor.construct(@tags, @json)
		end

		def self.from_ffi(ffi)
			ObjectDescriptor.new(ffi.tags, ffi.json)
		end

		def ==(other)
			@tags == other.tags and @json == other.json
		end

		alias eql? ==
		
		def hash
			[@tags.hash, @json.hash].hash
		end
	end
	

	class TagDescriptor
		attr_reader :json

		def initialize(json)
			@json = json
		end

		def to_ffi
			FFI::FFITagDescriptor.construct(@json)
		end

		def self.from_ffi(ffi)
			TagDescriptor.new(ffi.json)
		end

		def ==(other)
			@json == other.json
		end

		alias eql? ==

		def hash
			@json.hash
		end

	end


	class EventQueue

		def initialize(queue, prefix, register_method, pointer, unregister_method)
			@queue = queue
			@callback = EventQueue.generate_callback(@queue, prefix)
			@registered_callback_pointer = ::FFI::AutoPointer.new(
				register_method.call(pointer, @callback, ::FFI::Pointer::NULL), 
				EventQueue.generate_unregister(unregister_method, @callback)
			)
			#puts "Allocated callback pointer: #{@registered_callback_pointer}"
			#puts "Allocated callback queue: #{@events}"
		end	

		def self.generate_callback(queue, prefix)
			proc { |_userdata, ffi_descriptor, ffi_action|
				#puts "Callback for queue: #{queue}"
				action = Hakuban::action_int_to_symbol(ffi_action)
				descriptor = ObjectDescriptor.from_ffi(ffi_descriptor)
				queue << prefix + [action, descriptor]
			}
		end

		def self.generate_unregister(unregister_method, callback)
			proc { |pointer|
				#puts "Dropping callback pointer: #{pointer}"
				callback # probably not needed, but I want to be sure this is captured
				unregister_method.call(pointer)
			}
		end

	end


	class ObjectObserve

		attr_reader :descriptor

		def initialize(local_node, descriptor)
			@local_node, @descriptor = local_node, descriptor
			result = FFI::hakuban_object_observe_new(@local_node.local_node_pointer, descriptor.to_ffi)
			Hakuban::raise_if_error(result)
			@object_observe_pointer = ::FFI::AutoPointer.new(result[:object_observe_pointer], FFI::method(:hakuban_object_observe_drop))
			@queues = {}
		end

		def object_state
			raise "Attempt to use after 'drop'"  if not @object_observe_pointer
			ObjectObserveState.new(FFI::hakuban_object_observe_state_borrow(@object_observe_pointer))
		end

		def send_events_to(queue, *prefix)
			@queues[queue] = EventQueue.new(
				queue,
				prefix,
				FFI::method(:hakuban_object_observe_changes_callback_register), 
				@object_observe_pointer, 
				FFI::method(:hakuban_object_callback_unregister)
			)
		end

		def stop_sending_objects_events_to(queue)
			@queues.delete(queue)
		end

		def inspect
			"#<ObjectObserve #{@descriptor}>"
		end

		def drop
			@object_observe_pointer.free
			@object_observe_pointer = nil
			@queues.values.each { |pointer| pointer.free }
			@queues.clear
		end

		def manage(object_class, *object_constructor_params)
			object_class::new(self, @descriptor, *object_constructor_params)
		end

	end


	class ObjectExpose

		attr_reader :descriptor

		def initialize(local_node, descriptor)
			@local_node, @descriptor = local_node, descriptor
			result = FFI::hakuban_object_expose_new(@local_node.local_node_pointer, descriptor.to_ffi)
			Hakuban::raise_if_error(result)
			@object_expose_pointer = ::FFI::AutoPointer.new(result[:object_expose_pointer], FFI::method(:hakuban_object_expose_drop))
			@queues = {}
		end

		def set_object_state(version, data_type, data)
			raise "Attempt to use after 'drop'"  if not @object_expose_pointer
			data_type = ["MessagePack"] + data_type
			serialized = MessagePack.pack(data)
			result = FFI::hakuban_object_expose_state(@object_expose_pointer, FFI::FFIObjectExposeState.construct(version, data_type, serialized))
			Hakuban::raise_if_error(result)
			result[:changed] == 1
		end

		def assigned
			raise "Attempt to use after 'drop'"  if not @object_expose_pointer
			FFI::hakuban_object_expose_assigned(@object_expose_pointer) == 1
		end

		def send_events_to(queue, *prefix)
			@queues[queue] = EventQueue.new(
				queue,
				prefix,
				FFI::method(:hakuban_object_expose_changes_callback_register), 
				@object_expose_pointer,
				FFI::method(:hakuban_object_callback_unregister)
			)
		end

		def stop_sending_objects_events_to(queue)
			@queues.delete(queue)
		end

		def drop
			@object_expose_pointer.free
			@object_expose_pointer = nil
			@queues.values.each { |pointer| pointer.free }
			@queues.clear
		end

		def manage(object_class, *object_constructor_params)
			object_class::new(self, @descriptor, *object_constructor_params)
		end

	end


	class ObjectObserveState

		attr_reader :data, :data_type, :data_version

		def initialize(raw_state)
			@raw_state = raw_state
			@synchronized = (raw_state[:synchronized] == 1)
			@data_type = raw_state[:data_type].read_array_of_pointer(raw_state[:data_type_length]).map { |string| string.read_string() }
			@data_version = raw_state[:version].read_array_of_type(::FFI::TYPE_INT64, :read_int64, raw_state[:version_length])  if not raw_state[:version].null?
			@data = MessagePack.unpack(raw_state[:raw].read_string_length(raw_state[:raw_length]))  if not raw_state[:raw].null?
			ObjectSpace.define_finalizer(self, ObjectObserveState.finalize(@raw_state))
		end

		def ObjectObserveState.finalize(raw_state)
			proc { |_|
				FFI::hakuban_object_observe_state_return(raw_state)
			}
		end

		def version
			@data_version
		end

		def inspect
			"#<ObjectObserveState version=#{@data_version}>"
		end

	end


	class TagObserve

		attr_reader :descriptor

		def initialize(local_node, descriptor)
			@local_node, @descriptor = local_node, descriptor
			result = FFI::hakuban_tag_observe_new(@local_node.local_node_pointer, @descriptor.to_ffi)
			Hakuban::raise_if_error(result)
			@tag_observe_pointer = ::FFI::AutoPointer.new(result[:tag_observe_pointer], FFI::method(:hakuban_tag_observe_drop))
			@queues = {}
		end

		def object_descriptors
			raise "Attempt to use after 'drop'"  if not @tag_observe_pointer
			result = FFI::hakuban_tag_observe_object_descriptors_borrow(@tag_observe_pointer)
			ret = result.descriptors.map { |raw_descriptor| ObjectDescriptor::from_ffi(raw_descriptor) }
			FFI::hakuban_object_descriptors_return(result)
			ret
		end
		
		def object_state(object_descriptor)
			raise "Attempt to use after 'drop'"  if not @tag_observe_pointer
			result = FFI::hakuban_tag_observe_object_state_borrow(@tag_observe_pointer, object_descriptor.to_ffi)
			return nil  if result[:error] == 4
			Hakuban::raise_if_error(result)
			ObjectObserveState.new(result[:state])
		end

		def send_events_to(*params)
			self.send_objects_events_to(*params)
		end

		def send_objects_events_to(queue, *prefix)
			@queues[queue] = EventQueue.new(
				queue,
				prefix,
				FFI::method(:hakuban_tag_observe_objects_changes_callback_register), 
				@tag_observe_pointer, 
				FFI::method(:hakuban_object_callback_unregister)
			)
		end

		def stop_sending_objects_events_to(queue)
			@queues.delete(queue)
		end

		def drop
			@tag_observe_pointer.free
			@tag_observe_pointer = nil
			@queues.values.each { |pointer| pointer.free }
			@queues.clear
		end

		def manage(object_class, *object_constructor_params)
			ObjectManager::new(self, object_class, *object_constructor_params)
		end

	end


	class TagExpose

		attr_reader :descriptor
		
		def initialize(local_node, descriptor)
			@local_node, @descriptor = local_node, descriptor
			result = FFI::hakuban_tag_expose_new(@local_node.local_node_pointer, descriptor.to_ffi)
			Hakuban::raise_if_error(result)
			@tag_expose_pointer = ::FFI::AutoPointer.new(result[:tag_expose_pointer], FFI::method(:hakuban_tag_expose_drop))
			@queues = {}
		end

		def object_descriptors
			raise "Attempt to use after 'drop'"  if not @tag_expose_pointer
			result = FFI::hakuban_tag_expose_object_descriptors_borrow(@tag_expose_pointer)
			ret = result.descriptors.map { |raw_descriptor| ObjectDescriptor::from_ffi(raw_descriptor) }
			FFI::hakuban_object_descriptors_return(result)
			ret
		end
		
		def set_object_state(object_descriptor, version, data_type, data)
			raise "Attempt to use after 'drop'"  if not @tag_expose_pointer
			data_type = ["MessagePack"] + data_type
			serialized = MessagePack.pack(data)
			result = FFI::hakuban_tag_expose_object_state(@tag_expose_pointer, object_descriptor.to_ffi, FFI::FFIObjectExposeState.construct(version, data_type, serialized))
			Hakuban::raise_if_error(result)
			result[:changed] == 1
		end

		def send_events_to(*params)
			self.send_objects_events_to(*params)
		end

		def send_objects_events_to(queue, *prefix)
			@queues[queue] = EventQueue.new(
				queue,
				prefix,
				FFI::method(:hakuban_tag_expose_objects_changes_callback_register), 
				@tag_expose_pointer, 
				FFI::method(:hakuban_object_callback_unregister)
			)
		end

		def stop_sending_objects_events_to(queue)
			@queues.delete(queue)
		end

		def drop
			@tag_expose_pointer.free
			@tag_expose_pointer = nil
			@queues.values.each { |pointer| pointer.free }
			@queues.clear
		end

		def manage(object_class, *object_constructor_params)
			ObjectManager::new(self, object_class, *object_constructor_params)
		end

	end



	class Tokio

		@@tokio_pointer = nil

		def Tokio.init(workers_count=0)
			@@tokio_pointer ||= FFI::hakuban_tokio_init_multi_thread(0)
		end

		def Tokio.pointer
			Tokio.init  if not @@tokio_pointer
			@@tokio_pointer
		end

		#TODO: drop?	

	end


	class WebsocketConnector

		#TODO: drop	

		def initialize(url)
			result = FFI::hakuban_tokio_websocket_connector_new(Tokio.pointer, url)
			Hakuban::raise_if_error(result)
			@websocket_connector_pointer = result[:websocket_connector_pointer]
		end

		def start(local_node)
			@local_node = local_node
			FFI::hakuban_tokio_websocket_connector_start(Tokio.pointer, @websocket_connector_pointer, @local_node.local_node_pointer)
			self
		end

	end


	# convenience utils

	class ObjectManager
		
		attr_reader :objects, :contract

		def initialize(contract, object_class, *object_constructor_params)
			@contract = contract
			@objects = {}
			@queue = Queue.new
			contract.send_events_to(@queue, :object)
			@thread = Thread.new {
				loop {
					event = @queue.shift
					case event[0..1]
					when [:control, :quit]
						break
					when [:object, :insert]
						@objects[event[2]] = object_class.new(@contract, event[2], *object_constructor_params)
					when [:object, :change]
						@objects[event[2]].change  if @objects[event[2]].respond_to?(:change)
					when [:object, :remove]
						raise if not deleted = @objects.delete(event[2])
						deleted.drop  if deleted.respond_to?(:drop)
					end
				}
			}
		end

		def drop
			@contract.stop_sending_objects_events_to(@queue)
			@queue.push [:control, :quit]
			@thread.join
			@queue, @contract, @thread, @objects = nil, nil, nil, {}
		end


		class ManagedObject
			attr_reader :contract, :descriptor
			def initialize(contract, descriptor)
				@contract, @descriptor = contract, descriptor
			end
		end
	

		#TODO: fix the arity thing...
		module ObservedObject
			def state
				if @contract.method(:object_state).arity == 1
					@contract.object_state(@descriptor)
				else
					@contract.object_state
				end
			end
			def data
				if @contract.method(:object_state).arity == 1
					@contract.object_state(@descriptor)&.data
				else
					@contract.object_state&.data
				end
			end
		end

		module ExposedObject
			def state=(state)
				if @contract.method(:set_object_state).arity == 4
					@contract.set_object_state(@descriptor, *state)
				else
					@contract.set_object_state(*state)
				end
			end
			def data=(value)
				timestamp = Time.new.to_f.floor
				if @contract.method(:set_object_state).arity == 4
					@contract.set_object_state(@descriptor,[1, timestamp.floor, ((timestamp - timestamp.floor)*1000000000).floor, 0],[],value)
				else 
					@contract.set_object_state([1, timestamp.floor, ((timestamp - timestamp.floor)*1000000000).floor, 0],[],value)
				end
			end
		end
	end




end