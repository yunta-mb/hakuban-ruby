require 'hakuban/ffi-object.rb'
require 'socket'

module Hakuban

	class LocalExchange < FFIObject

		def initialize(name: false, &block)
			Hakuban::hakuban_initialize
			Hakuban::logger_initialize("hakuban=warn", skip_if_already_initialized: true)
			name = LocalExchange.default_name  if name == false
			pointer = FFI::hakuban_local_exchange_new(name).unwrap
			initialize_pointer(pointer, :hakuban_local_exchange_drop, :hakuban_local_exchange_clone)
			self.do_and_drop_or_return(&block)
		end

		def self.default_name
			"#{Socket.gethostname}:#{File.basename(caller_locations(0..1)[1].path)}:#{$$}"
		end

	public

		def object(tags, descriptor=nil)
			if tags.kind_of? ObjectDescriptor
				ObjectBuilder.new(self, tags)
			else 
				ObjectBuilder.new(self, ObjectDescriptor.new(tags, descriptor))
			end
		end

		def tag(descriptor)
			if descriptor.kind_of? TagDescriptor
				TagBuilder.new(self, descriptor)
			else
				TagBuilder.new(self, TagDescriptor.new(descriptor))
			end
		end

	end


	class ObjectBuilder

		def initialize(store, descriptor)
			@store, @descriptor = store, descriptor
		end

		def observe(&block)
			ObjectObserveContract.send(:new, @store, @descriptor).do_and_drop_or_return(&block)
		end

		def expose(&block)
			ObjectExposeContract.send(:new, @store, @descriptor).do_and_drop_or_return(&block)
		end

	end


	class TagBuilder

		def initialize(store, descriptor)
			@store, @descriptor = store, descriptor
		end

		def observe(&block)
			TagObserveContract.send(:new, @store, @descriptor).do_and_drop_or_return(&block)
		end

		def expose(&block)
			TagExposeContract.send(:new, @store, @descriptor).do_and_drop_or_return(&block)
		end

	end
	
end