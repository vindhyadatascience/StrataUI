package dev.tepui.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class TepWakeupsTest {
    @Test
    fun everyScreenIsWokenAndClosingOneLeavesTheOthers() {
        var callback: Runnable? = null
        val register = { it: Runnable? -> callback = it }
        val woken = mutableListOf<String>()
        val first = Runnable { woken += "first" }
        val second = Runnable { woken += "second" }
        val wakeups = TepWakeups()

        wakeups.add(first, register)
        wakeups.add(second, register)
        callback!!.run()
        assertEquals(listOf("first", "second"), woken)

        woken.clear()
        wakeups.remove(second, register)
        assertEquals("work the closed screen had been woken for", listOf("first"), woken)
        callback!!.run()
        assertEquals(listOf("first", "first"), woken)

        wakeups.remove(first, register)
        assertNull(callback)
        wakeups.remove(first, register)
        wakeups.add(second, register)
        woken.clear()
        callback!!.run()
        assertEquals(listOf("second"), woken)
    }
}
