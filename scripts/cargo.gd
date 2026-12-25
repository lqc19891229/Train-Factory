extends RefCounted
## Physical inventory uses one cargo slot per item. Electricity is independent.
const BASE_CAPACITY = 120
static func used(stock: Dictionary) -> int:
	var total = 0
	for id in stock:
		if id != "power":
			total += maxi(0, int(stock[id]))
	return total

static func delta(inputs: Dictionary, outputs: Dictionary) -> int:
	return used(outputs) - used(inputs)
