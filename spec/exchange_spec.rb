require 'hakuban'


RSpec.describe Hakuban::LocalExchange do

	it "can be created and dropped" do
		exchange = Hakuban::LocalExchange.new
	end

	it "can be used to observe an object" do
		exchange = Hakuban::LocalExchange.new
		contract1 = exchange.object(["a"], "b").observe
		descriptor = Hakuban::ObjectDescriptor.new(["a"], "b")
		contract2 = exchange.object(descriptor).observe
		expect(contract1.descriptor).to eq contract2.descriptor
	end

	it "can be used to observe a tag" do
		exchange = Hakuban::LocalExchange.new
		contract1 = exchange.tag("b").observe
		descriptor = Hakuban::TagDescriptor.new("b")
		contract2 = exchange.tag(descriptor).observe
		expect(contract1.descriptor).to eq contract2.descriptor
	end

	it "can be inspected" do
		exchange = Hakuban::LocalExchange.new
		expect(exchange.inspect).to match /LocalExchange/
	end

end