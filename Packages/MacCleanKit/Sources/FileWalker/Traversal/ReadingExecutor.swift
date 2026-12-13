import Dispatch

final class ReadingExecutor: TaskExecutor {
    static let shared = ReadingExecutor()

    private let queue = DispatchQueue(label: "local.macclean.filewalker.reading", attributes: .concurrent)

    func enqueue(_ job: consuming ExecutorJob) {
        let job = UnownedJob(job)
        let executor = asUnownedTaskExecutor()
        queue.async {
            job.runSynchronously(on: executor)
        }
    }
}
