require 'set'


module Hakuban

	class FFIObject

		class PointerAlreadyDropped < Exception; end

		private def initialize_pointer(pointer, drop_fn, clone_fn)
			@pointer, @drop_fn, @clone_fn = pointer.address, drop_fn, clone_fn
			@mutex ||= Mutex.new
			@drop_requested = false
			@drop_locked_by = Set.new
			@drop_locked_by_condvar = nil
			ObjectSpace.define_finalizer(self, FFIObject::generate_finalizer(drop_fn, @pointer))
		end


		def initialize_copy(original)
			raise "#{self.class.name} can't be cloned. Consider making a new one instead."  if @clone_fn.nil?
			@mutex.synchronize {
				raise "#{self.class.name} can't be cloned after 'drop' has been called on it."  if @pointer.nil?
				@pointer = FFI::method(@clone_fn).call(::FFI::Pointer.new(@pointer)).address 
				@mutex = Mutex.new
				@drop_requested = false
				@drop_locked_by = Set.new
				@drop_locked_by_condvar = nil
				ObjectSpace.undefine_finalizer(self)
				ObjectSpace.define_finalizer(self, FFIObject::generate_finalizer(@drop_fn, @pointer))
			}
		end


		def with_pointer
			@mutex.synchronize {
				raise PointerAlreadyDropped  if dropped?
				yield ::FFI::Pointer.new(@pointer)
			}
		end


		def self.with_pointers(objects,&original_block)
			do_locked = proc { |original_block, remaining_objects, pointers|
				if remaining_objects.size == 0
					original_block.call(pointers)
				else
					object, i = remaining_objects.shift
					object.with_pointer { |pointer|
						pointers[i] = pointer
						do_locked.call(original_block, remaining_objects, pointers)
					}
				end
			}
			do_locked.call(original_block, objects.each.with_index.sort_by { |object, i| object.instance_variable_get(:@pointer) || -i }, Array.new(objects.size))
		end


		def drop
			@mutex.synchronize {
				#TODO: wait here till dropped?
				return  if @drop_requested
				@drop_requested = true
				@drop_locked_by.each { |queue| queue << :dropping }
				@drop_locked_by_condvar ||= ConditionVariable.new
				@drop_locked_by_condvar.wait(@mutex)  while @drop_locked_by.size > 0
				return  if dropped?
				ObjectSpace.undefine_finalizer(self)
				FFI::method(@drop_fn).call(::FFI::Pointer.new(@pointer))
				@pointer = @finalizer = nil
			}
		end


		def drop_lock(queue)
			@mutex.synchronize {
				raise FFIObject::PointerAlreadyDropped  if @drop_requested
				@drop_locked_by << queue
			}
			true
		end


		def drop_release(queue)
			@mutex.synchronize {
				@drop_locked_by.delete(queue)
				@drop_locked_by_condvar.broadcast  if @drop_locked_by_condvar
			}
		end


		def dropped?
			@pointer.nil?
		end


		def self.generate_finalizer(symbol, pointer_address)
			proc { |_|
				FFI::method(symbol).call(::FFI::Pointer.new(pointer_address)) 
			}
		end


		def do_and_drop
			Thread.handle_interrupt(Object => :never) {
				begin
					Thread.handle_interrupt(Object => :immediate) {
						yield self
					}
				ensure
					self.drop
				end
			}
		end


		def do_and_drop_or_return(&block)
			if block
				do_and_drop(&block)
			else
				self
			end
		end

		
		def inspect
			"#<#{self.class.name} #{self.dropped? ? "DROPPED" : "%016X"%@pointer}>"
		end

	end

end