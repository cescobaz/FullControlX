//! A fair (FIFO) mutex: a ticket lock that sleeps on the Io futex.
//!
//! `std.Io.Mutex` is fast but unfair: a thread that just unlocked can grab
//! the lock again before a sleeping waiter wakes up. Here every `lock` takes
//! a ticket and the lock is handed over strictly in ticket order, so
//! concurrent requests run in the order they arrived.
//!
//! Cost: uncontended lock = one fetchAdd + one load, unlock = one fetchAdd
//! + one load (no syscall). Only waiters sleep on the futex, and an unlock
//! wakes them only when someone is actually waiting.
//!
//! Waiting is not cancelable: a canceled waiter would leave its ticket
//! unserved and stall every ticket behind it.
const std = @import("std");
const Io = std.Io;

const FifoMutex = @This();

/// Next ticket to hand out.
next: std.atomic.Value(u32) = .init(0),
/// Ticket now allowed in. Waiters sleep on this word.
serving: std.atomic.Value(u32) = .init(0),
/// Threads sleeping (or about to sleep) on `serving`.
waiters: std.atomic.Value(u32) = .init(0),

/// An unlocked mutex.
pub const init: FifoMutex = .{};

/// Takes a ticket and waits for its turn. Not reentrant.
pub fn lock(m: *FifoMutex, io: Io) void {
    const ticket = m.next.fetchAdd(1, .monotonic); // wraps, fine: only == is used
    if (m.serving.load(.acquire) == ticket) {
        @branchHint(.likely);
        return;
    }
    // seq_cst on waiters/serving pairs with unlock: either unlock sees our
    // waiters increment and wakes us, or we see its new `serving` value.
    _ = m.waiters.fetchAdd(1, .seq_cst);
    defer _ = m.waiters.fetchSub(1, .monotonic);
    while (true) {
        const now = m.serving.load(.seq_cst);
        if (now == ticket) break;
        io.futexWaitUncancelable(u32, &m.serving.raw, now);
    }
}

/// Hands the lock to the next ticket. Only the holder may call it.
pub fn unlock(m: *FifoMutex, io: Io) void {
    _ = m.serving.fetchAdd(1, .seq_cst);
    // Wake all: only the waiter holding the next ticket proceeds, the
    // others see a ticket that is not theirs and sleep again.
    if (m.waiters.load(.seq_cst) != 0) {
        @branchHint(.unlikely);
        io.futexWake(u32, &m.serving.raw, std.math.maxInt(u32));
    }
}

test "lock and unlock" {
    const io = std.testing.io;
    var m: FifoMutex = .init;
    m.lock(io);
    m.unlock(io);
    m.lock(io);
    m.unlock(io);
    try std.testing.expectEqual(@as(u32, 2), m.serving.raw);
}

test "mutual exclusion across threads" {
    const io = std.testing.io;
    const Shared = struct {
        m: FifoMutex = .init,
        counter: u64 = 0,
        fn work(s: *@This()) void {
            for (0..2000) |_| {
                s.m.lock(io);
                // Non-atomic read-modify-write: loses updates without the lock.
                const v = s.counter;
                std.atomic.spinLoopHint();
                s.counter = v + 1;
                s.m.unlock(io);
            }
        }
    };
    var shared: Shared = .{};
    var threads: [8]std.Thread = undefined;
    for (&threads) |*t| t.* = try std.Thread.spawn(.{}, Shared.work, .{&shared});
    for (threads) |t| t.join();
    try std.testing.expectEqual(@as(u64, 8 * 2000), shared.counter);
}

test "waiters are served in arrival order" {
    const io = std.testing.io;
    const n = 6;
    const Shared = struct {
        m: FifoMutex = .init,
        order: [n]u32 = undefined,
        len: usize = 0,
        fn work(s: *@This(), id: u32) void {
            s.m.lock(io);
            s.order[s.len] = id;
            s.len += 1;
            s.m.unlock(io);
        }
    };
    var shared: Shared = .{};
    shared.m.lock(io); // hold it so every thread queues up
    var threads: [n]std.Thread = undefined;
    for (&threads, 0..) |*t, i| {
        t.* = try std.Thread.spawn(.{}, Shared.work, .{ &shared, @as(u32, @intCast(i)) });
        // Wait until thread i holds its ticket before starting thread i+1.
        while (shared.m.next.load(.acquire) != i + 2) std.atomic.spinLoopHint();
    }
    shared.m.unlock(io);
    for (threads) |t| t.join();
    for (shared.order, 0..) |id, i| try std.testing.expectEqual(@as(u32, @intCast(i)), id);
}
