class_name Ahead
## Unpacks pictures before they are needed, away from the frame being drawn: a big effect takes a third of a second to unpack.
## Ask with want(); each step() starts one job and hands one finished job over. Whoever needs a thing early just waits for it in take().

const AT_ONCE := 3

class Job:
	var work: Callable        # runs on another thread: files and Images only
	var hand: Callable        # runs on the main thread with what the work gave
	var out: Variant
	var task := -1
	func run() -> void:
		out = work.call()

static var _jobs := {}        # key -> Job, in the order they were asked for

static func want(key: String, work: Callable, hand: Callable) -> void:
	if not _jobs.has(key):
		var j := Job.new()
		j.work = work
		j.hand = hand
		_jobs[key] = j

## Finishes a job now. False when nobody asked for it.
static func take(key: String) -> bool:
	if not _jobs.has(key):
		return false
	var j: Job = _jobs[key]
	_jobs.erase(key)
	if j.task < 0:
		j.run()
	else:
		WorkerThreadPool.wait_for_task_completion(j.task)
	j.hand.call(j.out)
	return true

static func step() -> void:
	var busy := 0
	for k: String in _jobs:
		var j: Job = _jobs[k]
		if j.task >= 0 and WorkerThreadPool.is_task_completed(j.task):
			take(k)
			return
		if j.task >= 0:
			busy += 1
		elif busy < AT_ONCE:
			j.task = WorkerThreadPool.add_task(j.run)
			return

static func left() -> int:
	return _jobs.size()
