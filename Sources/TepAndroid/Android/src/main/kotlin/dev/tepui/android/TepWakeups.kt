package dev.tepui.android

import java.util.concurrent.CopyOnWriteArrayList

/**
 * Wakes every screen when Swift has work for the main thread. Swift keeps one callback for the
 * whole process, so a second activity must not replace the first one's, nor clear it on closing.
 *
 * Add and remove are for the main thread. Their `register` gives Swift the callback, or takes it
 * back with null; it is not kept, since it belongs to a screen. Swift calls back on any thread.
 */
internal class TepWakeups {
    private val wakeups = CopyOnWriteArrayList<Runnable>()

    fun add(wakeup: Runnable, register: (Runnable?) -> Unit) {
        wakeups.add(wakeup)
        if (wakeups.size == 1) register(Runnable { wakeups.forEach(Runnable::run) })
    }

    fun remove(wakeup: Runnable, register: (Runnable?) -> Unit) {
        if (!wakeups.remove(wakeup)) return
        // Swift waits until someone collects its work, which may have been left to this one.
        if (wakeups.isEmpty()) register(null) else wakeups.forEach(Runnable::run)
    }
}
