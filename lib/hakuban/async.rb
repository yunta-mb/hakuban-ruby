require 'hakuban'
require 'hakuban/manager'
require 'async'

module Hakuban

	class AsyncObjectManager < ObjectManager
		def async_run
			Async { yield }
		end

		def async_join(async)
			async.wait
		end
	end


	class ObjectObserve
		def async(&block)
			AsyncObjectManager.new(self, ObservedObject, block)
		end
	end


	class ObjectExpose
		def async(&block)
			AsyncObjectManager.new(self, ExposedObject, block)
		end
	end


	class TagObserve
		def async(&block)
			AsyncObjectManager.new(self, ObservedObject, block)
		end
	end


	class TagExpose
		def async(&block)
			AsyncObjectManager.new(self, ExposedObject, block)
		end
	end

end