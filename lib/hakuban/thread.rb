require 'hakuban'
require 'hakuban/manager'

module Hakuban

	class ThreadObjectManager < ObjectManager
		def async_run
			Thread.new { yield }
		end

		def async_join(thread)
			thread.join
		end
	end


	class ObjectObserve
		def thread(&block)
			ThreadObjectManager.new(self, ObservedObject, block)
		end
	end


	class ObjectExpose
		def thread(&block)
			ThreadObjectManager.new(self, ExposedObject, block)
		end
	end


	class TagObserve
		def thread(&block)
			ThreadObjectManager.new(self, ObservedObject, block)
		end
	end


	class TagExpose
		def thread(&block)
			ThreadObjectManager.new(self, ExposedObject, block)
		end
	end

end